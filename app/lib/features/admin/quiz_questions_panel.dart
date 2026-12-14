import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'question_editor.dart';
import 'question_picker.dart';
import 'quizzes_screen.dart';
import 'widgets/admin_widgets.dart';
import 'widgets/question_tile.dart';

class _Entry {
  _Entry(this.question, {int? override}) : points = TextEditingController(text: override?.toString() ?? '');

  Question question;

  /// Points override for this quiz; empty means "use the question's own".
  final TextEditingController points;

  int? get override => int.tryParse(points.text.trim());

  int get effectivePoints => override ?? question.points;

  bool get overrideValid {
    final text = points.text.trim();
    if (text.isEmpty) return true;
    final value = int.tryParse(text);
    return value != null && value >= 1 && value <= 1000;
  }
}

/// The ordered question list of a quiz: add, create, reorder, re-weight and
/// remove questions. Nothing reaches the server until "save" is pressed;
/// [onDirtyChanged] tells the page whether unsaved changes exist.
class QuizQuestionsPanel extends ConsumerStatefulWidget {
  const QuizQuestionsPanel({super.key, required this.quiz, required this.onDirtyChanged});

  final Quiz quiz;
  final ValueChanged<bool> onDirtyChanged;

  @override
  ConsumerState<QuizQuestionsPanel> createState() => _QuizQuestionsPanelState();
}

class _QuizQuestionsPanelState extends ConsumerState<QuizQuestionsPanel> {
  List<_Entry> _entries = [];
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _entries = _fromQuiz(widget.quiz);
  }

  @override
  void didUpdateWidget(QuizQuestionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Fresh data from the server replaces the list, unless the author has
    // unsaved work in it.
    if (!_dirty && !identical(oldWidget.quiz, widget.quiz)) {
      final old = _entries;
      _entries = _fromQuiz(widget.quiz);
      _disposeLater(old);
    }
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.points.dispose();
    }
    super.dispose();
  }

  List<_Entry> _fromQuiz(Quiz quiz) =>
      [for (final question in quiz.questions) _Entry(question, override: question.pointsOverride)];

  /// Controllers are released after the frame that stops using them.
  void _disposeLater(List<_Entry> entries) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final entry in entries) {
        entry.points.dispose();
      }
    });
  }

  void _markDirty() {
    if (_dirty) return;
    _dirty = true;
    widget.onDirtyChanged(true);
  }

  void _change(VoidCallback update) {
    setState(() {
      update();
      _markDirty();
    });
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _entries.length) return;
    _change(() => _entries.insert(target, _entries.removeAt(index)));
  }

  void _remove(int index) {
    final removed = _entries[index];
    _change(() => _entries.removeAt(index));
    _disposeLater([removed]);
  }

  Future<void> _addFromBank() async {
    final picked = await showQuestionPicker(context, exclude: {for (final e in _entries) e.question.id});
    if (picked == null || picked.isEmpty || !mounted) return;
    final existing = {for (final e in _entries) e.question.id};
    _change(() => _entries.addAll([
          for (final question in picked)
            if (existing.add(question.id)) _Entry(question),
        ]));
  }

  Future<void> _createQuestion() async {
    final created = await showQuestionEditor(context);
    if (created == null || !mounted) return;
    ref.invalidate(adminQuestionsProvider);
    _change(() => _entries.add(_Entry(created)));
  }

  Future<void> _editQuestion(_Entry entry) async {
    final saved = await showQuestionEditor(context, question: entry.question);
    if (saved == null || !mounted) return;
    ref.invalidate(adminQuestionsProvider);
    setState(() => entry.question = saved);
    showMessage(context, 'تم تحديث السؤال.');
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_entries.any((entry) => !entry.overrideValid)) {
      showMessage(context, 'الدرجة المخصّصة يجب أن تكون رقماً من 1 إلى 1000، أو تُترك فارغة.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final message = await ref.read(adminApiProvider).syncQuizQuestions(widget.quiz.id, [
        for (final entry in _entries) (questionId: entry.question.id, pointsOverride: entry.override),
      ]);
      if (!mounted) return;
      _dirty = false;
      widget.onDirtyChanged(false);
      showMessage(context, message);
      invalidateQuizData(ref, quizId: widget.quiz.id);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _discard() {
    final old = _entries;
    setState(() {
      _entries = _fromQuiz(widget.quiz);
      _dirty = false;
    });
    widget.onDirtyChanged(false);
    _disposeLater(old);
  }

  @override
  Widget build(BuildContext context) {
    final total = _entries.fold<int>(0, (sum, entry) => sum + entry.effectivePoints);
    final manual = _entries.where((entry) => needsManualGrading(entry.question)).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: _saving ? null : _addFromBank,
              icon: const Icon(Icons.playlist_add_rounded, size: 20),
              label: const Text('إضافة من بنك الأسئلة'),
            ),
            OutlinedButton.icon(
              onPressed: _saving ? null : _createQuestion,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('سؤال جديد'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            MetaItem(
              Icons.help_outline_rounded,
              _entries.isEmpty ? 'لا أسئلة' : Fmt.questions(_entries.length),
            ),
            MetaItem(Icons.star_outline_rounded, 'مجموع الدرجات: $total'),
            if (manual > 0) MetaItem(Icons.rate_review_outlined, '$manual تحتاج تصحيحاً يدوياً'),
          ],
        ),
        const SizedBox(height: 12),
        if (_dirty) ...[
          NoticeBanner(
            tone: Tone.warning,
            icon: Icons.save_outlined,
            message: 'لديك تغييرات غير محفوظة على أسئلة الاختبار.',
            action: TextButton(onPressed: _saving ? null : _discard, child: const Text('تراجع')),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.quiz.attemptsCount > 0) ...[
          const NoticeBanner(
            tone: Tone.neutral,
            message:
                'لهذا الاختبار محاولات مسجّلة: درجاتها المحفوظة لا تتغيّر، لكن مراجعتها ستعرض الأسئلة بصيغتها الحالية.',
          ),
          const SizedBox(height: 12),
        ],
        if (_entries.isEmpty)
          const Panel(
            child: EmptyState(
              icon: Icons.quiz_outlined,
              title: 'لا توجد أسئلة في هذا الاختبار',
              message: 'أضف أسئلة من البنك أو أنشئ سؤالاً جديداً، ثم احفظ. لا يمكن نشر اختبار بلا أسئلة.',
            ),
          )
        else
          for (var i = 0; i < _entries.length; i++)
            Padding(
              key: ObjectKey(_entries[i]),
              padding: const EdgeInsets.only(bottom: 10),
              child: _EntryCard(
                number: i + 1,
                entry: _entries[i],
                enabled: !_saving,
                canMoveUp: i > 0,
                canMoveDown: i < _entries.length - 1,
                onMoveUp: () => _move(i, -1),
                onMoveDown: () => _move(i, 1),
                onEdit: () => _editQuestion(_entries[i]),
                onRemove: () => _remove(i),
                onPointsChanged: () => _change(() {}),
              ),
            ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BusyButton(
            label: 'حفظ أسئلة الاختبار',
            icon: Icons.save_outlined,
            busy: _saving,
            onPressed: _dirty ? _save : null,
          ),
        ),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.number,
    required this.entry,
    required this.enabled,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onRemove,
    required this.onPointsChanged,
  });

  final int number;
  final _Entry entry;
  final bool enabled;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onPointsChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: colors.secondaryContainer, shape: BoxShape.circle),
                  child: Text(
                    '$number',
                    style: context.text.labelMedium?.copyWith(color: colors.onSecondaryContainer),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: QuestionSummary(question: entry.question)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 42),
                SizedBox(
                  width: 128,
                  child: TextField(
                    controller: entry.points,
                    enabled: enabled,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    maxLength: 4,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    onChanged: (_) => onPointsChanged(),
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      labelText: 'درجة مخصّصة',
                      hintText: '${entry.question.points}',
                      errorText: entry.overrideValid ? null : '1–1000',
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'تحريك لأعلى',
                  visualDensity: VisualDensity.compact,
                  onPressed: enabled && canMoveUp ? onMoveUp : null,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'تحريك لأسفل',
                  visualDensity: VisualDensity.compact,
                  onPressed: enabled && canMoveDown ? onMoveDown : null,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'تعديل السؤال',
                  visualDensity: VisualDensity.compact,
                  onPressed: enabled ? onEdit : null,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'إزالة من الاختبار',
                  visualDensity: VisualDensity.compact,
                  onPressed: enabled ? onRemove : null,
                  icon: Icon(Icons.remove_circle_outline_rounded, size: 20, color: enabled ? colors.error : null),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
