import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import '../../data/admin_api.dart';
import '../../models/quiz.dart';
import '../quizzes/question_media.dart';
import 'widgets/admin_widgets.dart';

/// Whether a teacher has to grade answers to [question] by hand.
bool needsManualGrading(Question question) =>
    question.type == QuestionType.longText ||
    (question.type == QuestionType.shortText && question.options.isEmpty);

const difficultyChoices = [('easy', 'سهل'), ('medium', 'متوسط'), ('hard', 'صعب')];

/// Opens the question editor. Returns the saved question, or `null` when the
/// editor was closed without saving.
Future<Question?> showQuestionEditor(BuildContext context, {Question? question}) => showAdminDialog<Question>(
      context,
      maxWidth: 760,
      builder: (_) => _QuestionEditor(question: question),
    );

/// One editable option row.
class _Row {
  _Row({String content = '', String target = '', this.correct = false})
      : content = TextEditingController(text: content),
        target = TextEditingController(text: target);

  final TextEditingController content;
  final TextEditingController target;
  bool correct;

  void dispose() {
    content.dispose();
    target.dispose();
  }
}

class _QuestionEditor extends ConsumerStatefulWidget {
  const _QuestionEditor({this.question});

  final Question? question;

  @override
  ConsumerState<_QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends ConsumerState<_QuestionEditor> {
  final _formKey = GlobalKey<FormState>();
  late QuestionType _type = widget.question?.type ?? QuestionType.multipleChoice;
  late final _content = TextEditingController(text: widget.question?.content ?? '');
  late final _points = TextEditingController(text: '${widget.question?.points ?? 1}');
  late final _hint = TextEditingController(text: widget.question?.hint ?? '');
  late final _explanation = TextEditingController(text: widget.question?.explanation ?? '');
  late String _difficulty = difficultyChoices.any((d) => d.$1 == widget.question?.difficulty)
      ? widget.question!.difficulty!
      : 'medium';

  final List<_Row> _rows = [];
  late List<QuestionMedia> _existingMedia = [...?widget.question?.media];
  final List<UploadFile> _newMedia = [];
  int? _deletingMedia;

  bool _busy = false;
  String? _error;
  String? _optionsError;
  String? _mediaError;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    for (final option in widget.question?.options ?? const <QuestionOption>[]) {
      _rows.add(_Row(content: option.content, target: option.matchTarget ?? '', correct: option.isCorrect));
    }
    _shapeRows();
  }

  @override
  void dispose() {
    _content.dispose();
    _points.dispose();
    _hint.dispose();
    _explanation.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  int get _minRows => switch (_type) {
        QuestionType.shortText || QuestionType.longText => 0,
        QuestionType.fillInBlank => 1,
        _ => 2,
      };

  bool get _fixedRows => _type == QuestionType.trueFalse;

  /// Makes the option rows fit the current type without throwing away what
  /// the author already typed.
  void _shapeRows() {
    if (_type == QuestionType.trueFalse) {
      final correctIndex = _rows.indexWhere((row) => row.correct);
      while (_rows.length > 2) {
        _rows.removeLast().dispose();
      }
      while (_rows.length < 2) {
        _rows.add(_Row());
      }
      _rows[0].content.text = 'صح';
      _rows[1].content.text = 'خطأ';
      _rows[0].correct = correctIndex != 1;
      _rows[1].correct = correctIndex == 1;
      return;
    }
    while (_rows.length < _minRows) {
      _rows.add(_Row());
    }
    if (_type.isSingleChoice) {
      // At most one correct answer.
      var seen = false;
      for (final row in _rows) {
        if (row.correct && seen) row.correct = false;
        seen = seen || row.correct;
      }
    }
  }

  void _setType(QuestionType type) {
    if (type == _type) return;
    setState(() {
      final wasTrueFalse = _type == QuestionType.trueFalse;
      _type = type;
      if (wasTrueFalse) {
        // «صح / خطأ» are not useful starting points for another type.
        for (final row in _rows) {
          row.content.clear();
          row.correct = false;
        }
      }
      _shapeRows();
      _optionsError = null;
      _mediaError = null;
    });
  }

  void _markCorrect(int index, {bool? value}) {
    setState(() {
      if (_type == QuestionType.multipleSelect) {
        _rows[index].correct = value ?? !_rows[index].correct;
      } else {
        for (var i = 0; i < _rows.length; i++) {
          _rows[i].correct = i == index;
        }
      }
      _optionsError = null;
    });
  }

  void _addRow() {
    if (_rows.length >= 20) return;
    setState(() => _rows.add(_Row()));
  }

  void _removeRow(int index) {
    setState(() => _rows.removeAt(index).dispose());
  }

  void _moveRow(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _rows.length) return;
    setState(() => _rows.insert(target, _rows.removeAt(index)));
  }

  Future<void> _pickMedia() async {
    final room = 5 - _existingMedia.length - _newMedia.length;
    if (room <= 0) {
      setState(() => _mediaError = 'الحد الأقصى 5 مرفقات للسؤال الواحد.');
      return;
    }
    try {
      final files = await pickUploads(extensions: questionMediaExtensions, maxMegabytes: 50);
      if (files.isEmpty || !mounted) return;
      setState(() {
        _newMedia.addAll(files.take(room));
        _mediaError = files.length > room ? 'أُضيف $room فقط: الحد الأقصى 5 مرفقات للسؤال الواحد.' : null;
      });
    } catch (error) {
      if (mounted) setState(() => _mediaError = fileProblemText(error));
    }
  }

  Future<void> _deleteExistingMedia(QuestionMedia media) async {
    final sure = await confirm(
      context,
      title: 'حذف المرفق',
      message: 'سيُحذف هذا المرفق من السؤال فوراً. هل تريد المتابعة؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _deletingMedia = media.id);
    try {
      await ref.read(adminApiProvider).deleteQuestionMedia(widget.question!.id, media.id);
      if (!mounted) return;
      setState(() => _existingMedia = _existingMedia.where((m) => m.id != media.id).toList());
    } catch (error) {
      if (mounted) setState(() => _mediaError = ApiException.from(error).display);
    } finally {
      if (mounted) setState(() => _deletingMedia = null);
    }
  }

  /// Mirrors the server's structural rules so the author gets the message
  /// before anything is sent.
  String? _validateOptions() {
    if (_type == QuestionType.longText) return null;

    final rows = _type == QuestionType.shortText
        ? _rows.where((row) => row.content.text.trim().isNotEmpty).toList()
        : _rows;
    if (rows.any((row) => row.content.text.trim().isEmpty)) {
      return switch (_type) {
        QuestionType.fillInBlank => 'اكتب الإجابة الصحيحة لكل فراغ، أو احذف الفراغ الزائد.',
        QuestionType.ordering || QuestionType.matching => 'لا تترك عنصراً فارغاً؛ احذف الصف الزائد.',
        _ => 'لا تترك خياراً فارغاً؛ احذف الخيار الزائد.',
      };
    }
    final correct = rows.where((row) => row.correct).length;

    if (_type.isSingleChoice) {
      if (rows.length < 2 || correct != 1) return 'أضف خيارين على الأقل وحدّد إجابة صحيحة واحدة فقط.';
    } else if (_type == QuestionType.multipleSelect) {
      if (rows.length < 2 || correct < 1) return 'أضف خيارين على الأقل وحدّد إجابة صحيحة واحدة أو أكثر.';
    } else if (_type == QuestionType.ordering) {
      if (rows.length < 2) return 'سؤال الترتيب يحتاج عنصرين على الأقل (بالترتيب الصحيح).';
    } else if (_type == QuestionType.matching) {
      if (rows.length < 2 || rows.any((row) => row.target.text.trim().isEmpty)) {
        return 'سؤال المطابقة يحتاج زوجين على الأقل، ولكل عنصر ما يقابله.';
      }
    } else if (_type == QuestionType.fillInBlank) {
      if (rows.isEmpty) return 'أضف الإجابة الصحيحة لكل فراغ.';
    }
    return null;
  }

  List<OptionDraft> _drafts() {
    if (_type == QuestionType.longText) return const [];
    return [
      for (final row in _rows)
        if (row.content.text.trim().isNotEmpty)
          OptionDraft(
            content: row.content.text.trim(),
            isCorrect: _type.isChoice ? row.correct : true,
            matchTarget: _type == QuestionType.matching ? row.target.text.trim() : null,
          ),
    ];
  }

  Future<void> _save() async {
    if (_busy) return;
    final formOk = _formKey.currentState!.validate();
    final optionsError = _validateOptions();
    final mediaError = _type.requiresMedia && _existingMedia.isEmpty && _newMedia.isEmpty
        ? 'هذا النوع من الأسئلة يحتاج مرفقاً واحداً على الأقل (صورة أو مقطعاً).'
        : null;
    setState(() {
      _optionsError = optionsError;
      _mediaError = mediaError;
      _error = null;
      _fieldErrors = const {};
    });
    if (!formOk || optionsError != null || mediaError != null) {
      setState(() => _error = 'راجع الحقول المشار إليها ثم أعد الحفظ.');
      return;
    }

    setState(() => _busy = true);
    try {
      final saved = await ref.read(adminApiProvider).saveQuestion(
            id: widget.question?.id,
            type: _type,
            content: _content.text.trim(),
            points: int.parse(_points.text),
            explanation: _explanation.text.trim(),
            hint: _hint.text.trim(),
            difficulty: _difficulty,
            options: _drafts(),
            media: [..._newMedia],
          );
      if (mounted) Navigator.of(context).pop(saved);
    } catch (error) {
      final failure = ApiException.from(error);
      if (!mounted) return;
      final errors = failure.fieldErrors;
      final optionKey = errors.keys.where((key) => key.startsWith('options')).firstOrNull;
      final mediaKey = errors.keys.where((key) => key.startsWith('media')).firstOrNull;
      setState(() {
        _fieldErrors = errors;
        _optionsError = optionKey == null ? null : errors[optionKey];
        _mediaError = mediaKey == null ? null : errors[mediaKey];
        _error = failure.display;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.question != null;
    return DialogFrame(
      title: editing ? 'تعديل السؤال' : 'سؤال جديد',
      busy: _busy,
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        BusyButton(label: editing ? 'حفظ التعديلات' : 'إضافة السؤال', busy: _busy, onPressed: _save),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, tone: Tone.danger),
              const SizedBox(height: 16),
            ],
            if (editing && widget.question!.quizzesCount > 0) ...[
              NoticeBanner(
                tone: Tone.warning,
                icon: Icons.info_outline_rounded,
                message:
                    'هذا السؤال مستخدم في ${widget.question!.quizzesCount} اختبار. أي تعديل يسري عليها جميعاً، ولا يُعاد تصحيح المحاولات السابقة.',
              ),
              const SizedBox(height: 16),
            ],
            AppDropdown<QuestionType>(
              label: 'نوع السؤال',
              value: _type,
              errorText: _fieldErrors['type'],
              items: [for (final type in QuestionType.values) (type, type.label)],
              onChanged: _busy ? null : _setType,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'نص السؤال',
              controller: _content,
              maxLines: 6,
              minLines: 3,
              maxLength: 5000,
              helper: _type == QuestionType.fillInBlank
                  ? 'ضع ____ (أربع شرطات سفلية) مكان كل فراغ، بنفس ترتيب الإجابات أدناه.'
                  : null,
              serverError: _fieldErrors['content'],
              validator: Validators.required('اكتب نص السؤال.'),
            ),
            const SizedBox(height: 20),
            _optionsSection(context),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'الدرجة',
                    controller: _points,
                    ltr: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    serverError: _fieldErrors['points'],
                    validator: (value) {
                      final points = int.tryParse(value ?? '');
                      if (points == null || points < 1 || points > 1000) return 'من 1 إلى 1000.';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppDropdown<String>(
                    label: 'الصعوبة',
                    value: _difficulty,
                    items: difficultyChoices,
                    onChanged: (value) => setState(() => _difficulty = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'تلميح (اختياري)',
              controller: _hint,
              maxLength: 1000,
              helper: 'يظهر للطالب أثناء الاختبار.',
              serverError: _fieldErrors['hint'],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'شرح الإجابة (اختياري)',
              controller: _explanation,
              maxLines: 4,
              minLines: 2,
              maxLength: 5000,
              helper: 'يظهر بعد التسليم إذا كان الاختبار يعرض الإجابات الصحيحة.',
              serverError: _fieldErrors['explanation'],
            ),
            const SizedBox(height: 20),
            _mediaSection(context),
          ],
        ),
      ),
    );
  }

  Widget _optionsSection(BuildContext context) {
    final colors = context.colors;

    if (_type == QuestionType.longText) {
      return const NoticeBanner(
        tone: Tone.info,
        icon: Icons.rate_review_outlined,
        message: 'السؤال المقالي يُصحَّح يدوياً: تظهر إجابات الطلاب في «النتائج والتصحيح» لتمنحها الدرجة.',
      );
    }

    final (String title, String help, String addLabel) = switch (_type) {
      QuestionType.trueFalse => ('الإجابة الصحيحة', 'اختر العبارة الصحيحة.', ''),
      QuestionType.multipleSelect => (
          'الخيارات',
          'علّم كل الإجابات الصحيحة. ينال الطالب الدرجة إذا اختارها كلها دون زيادة.',
          'إضافة خيار',
        ),
      QuestionType.ordering => (
          'العناصر بالترتيب الصحيح',
          'أدخل العناصر بترتيبها الصحيح من الأول إلى الأخير؛ ستظهر للطالب مبعثرة.',
          'إضافة عنصر',
        ),
      QuestionType.matching => (
          'أزواج المطابقة',
          'اكتب كل عنصر وما يقابله. تظهر المقابلات للطالب مبعثرة، والدرجة بحسب عدد الأزواج الصحيحة.',
          'إضافة زوج',
        ),
      QuestionType.fillInBlank => (
          'إجابات الفراغات',
          'صف لكل فراغ بالترتيب. للإجابات البديلة افصل بينها بالرمز | مثل: مكة | مكة المكرمة.',
          'إضافة فراغ',
        ),
      QuestionType.shortText => (
          'الإجابات المقبولة (اختياري)',
          'إن كتبت إجابة أو أكثر صُحّح السؤال آلياً (مع تجاهل التشكيل والهمزات). وإن تركتها فارغة احتاج تصحيحاً يدوياً. للبدائل استخدم | داخل الصف.',
          'إضافة إجابة مقبولة',
        ),
      _ => ('الخيارات', 'حدّد الإجابة الصحيحة الوحيدة بالضغط على الدائرة.', 'إضافة خيار'),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: context.text.labelLarge),
        const SizedBox(height: 2),
        Text(help, style: context.text.bodySmall),
        const SizedBox(height: 10),
        for (var i = 0; i < _rows.length; i++) _optionRow(context, i),
        if (_optionsError != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Text(_optionsError!, style: context.text.bodySmall?.copyWith(color: colors.error)),
          ),
        if (!_fixedRows)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _rows.length >= 20 ? null : _addRow,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(addLabel),
            ),
          ),
      ],
    );
  }

  Widget _optionRow(BuildContext context, int index) {
    final colors = context.colors;
    final row = _rows[index];
    final canRemove = !_fixedRows && _rows.length > _minRows;

    Widget? leading;
    if (_type == QuestionType.multipleSelect) {
      leading = Checkbox(value: row.correct, onChanged: (value) => _markCorrect(index, value: value));
    } else if (_type.isSingleChoice) {
      leading = IconButton(
        tooltip: row.correct ? 'الإجابة الصحيحة' : 'اجعلها الإجابة الصحيحة',
        onPressed: () => _markCorrect(index),
        icon: Icon(
          row.correct ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
          color: row.correct ? context.palette.success : colors.outline,
        ),
      );
    } else {
      leading = SizedBox(
        width: 32,
        child: Text(
          '${index + 1}',
          textAlign: TextAlign.center,
          style: context.text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
      );
    }

    final hint = switch (_type) {
      QuestionType.ordering => 'العنصر ${index + 1}',
      QuestionType.matching => 'العنصر',
      QuestionType.fillInBlank => 'إجابة الفراغ ${index + 1}',
      QuestionType.shortText => 'إجابة مقبولة',
      _ => 'نص الخيار ${index + 1}',
    };

    final contentField = TextField(
      controller: row.content,
      readOnly: _fixedRows,
      maxLength: 1000,
      onChanged: (_) {
        if (_optionsError != null) setState(() => _optionsError = null);
      },
      decoration: InputDecoration(hintText: hint, counterText: '', isDense: true),
    );

    final Widget fields = _type == QuestionType.matching
        ? Column(
            children: [
              contentField,
              const SizedBox(height: 6),
              TextField(
                controller: row.target,
                maxLength: 1000,
                onChanged: (_) {
                  if (_optionsError != null) setState(() => _optionsError = null);
                },
                decoration: const InputDecoration(
                  hintText: 'ما يقابله',
                  counterText: '',
                  isDense: true,
                  prefixIcon: Icon(Icons.subdirectory_arrow_left_rounded, size: 18),
                ),
              ),
            ],
          )
        : contentField;

    return Padding(
      key: ObjectKey(row),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: _type == QuestionType.matching ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: 4),
          Expanded(child: fields),
          if (_type == QuestionType.ordering) ...[
            IconButton(
              tooltip: 'تحريك لأعلى',
              visualDensity: VisualDensity.compact,
              onPressed: index > 0 ? () => _moveRow(index, -1) : null,
              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
            ),
            IconButton(
              tooltip: 'تحريك لأسفل',
              visualDensity: VisualDensity.compact,
              onPressed: index < _rows.length - 1 ? () => _moveRow(index, 1) : null,
              icon: const Icon(Icons.arrow_downward_rounded, size: 18),
            ),
          ],
          if (!_fixedRows)
            IconButton(
              tooltip: 'حذف',
              visualDensity: VisualDensity.compact,
              onPressed: canRemove ? () => _removeRow(index) : null,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _mediaSection(BuildContext context) {
    final colors = context.colors;
    final required = _type.requiresMedia;
    final count = _existingMedia.length + _newMedia.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(required ? 'المرفقات (مطلوبة لهذا النوع)' : 'المرفقات (اختيارية)', style: context.text.labelLarge),
        const SizedBox(height: 2),
        Text(
          'صور (JPG, PNG, GIF, WebP) أو صوت (MP3, WAV, OGG, M4A) أو فيديو (MP4, WebM, MOV) — حتى 5 ملفات، 50 ميغابايت لكل ملف.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final media in _existingMedia)
          _MediaRow(
            icon: _iconFor(media.type),
            label: switch (media.type) { 'audio' => 'مقطع صوتي محفوظ', 'video' => 'مقطع مرئي محفوظ', _ => 'صورة محفوظة' },
            previewUrl: media.isImage ? media.url : null,
            busy: _deletingMedia == media.id,
            onOpen: () => openExternal(media.url),
            onRemove: _busy || _deletingMedia != null ? null : () => _deleteExistingMedia(media),
          ),
        for (final file in _newMedia)
          _MediaRow(
            icon: Icons.upload_file_rounded,
            label: '${file.name} — يُرفع عند الحفظ',
            onRemove: _busy ? null : () => setState(() => _newMedia.remove(file)),
          ),
        if (_mediaError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(_mediaError!, style: context.text.bodySmall?.copyWith(color: colors.error)),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: _busy || count >= 5 ? null : _pickMedia,
            icon: const Icon(Icons.attach_file_rounded, size: 18),
            label: const Text('إرفاق ملفات'),
          ),
        ),
      ],
    );
  }

  IconData _iconFor(String type) => switch (type) {
        'audio' => Icons.headphones_rounded,
        'video' => Icons.smart_display_outlined,
        _ => Icons.image_outlined,
      };
}

class _MediaRow extends StatelessWidget {
  const _MediaRow({
    required this.icon,
    required this.label,
    this.previewUrl,
    this.busy = false,
    this.onOpen,
    this.onRemove,
  });

  final IconData icon;
  final String label;
  final String? previewUrl;
  final bool busy;
  final VoidCallback? onOpen;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (previewUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                previewUrl!,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (context, _, _) => Icon(icon, color: colors.onSurfaceVariant),
              ),
            )
          else
            Icon(icon, color: colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: context.text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (onOpen != null)
            IconButton(tooltip: 'فتح', onPressed: onOpen, icon: const Icon(Icons.open_in_new_rounded, size: 18)),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
            )
          else
            IconButton(
              tooltip: 'حذف المرفق',
              onPressed: onRemove,
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: onRemove == null ? null : colors.error),
            ),
        ],
      ),
    );
  }
}
