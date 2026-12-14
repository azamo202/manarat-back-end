import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/layout.dart';
import '../../data/admin_api.dart';
import '../../models/course.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'question_editor.dart';
import 'widgets/admin_widgets.dart';

enum _Scope { general, course, lesson }

/// Settings of a quiz (everything except its questions). With [quiz] `null`
/// it creates a new draft. [onSaved] receives the stored quiz.
class QuizSettingsForm extends ConsumerStatefulWidget {
  const QuizSettingsForm({super.key, this.quiz, required this.onSaved});

  final Quiz? quiz;
  final ValueChanged<Quiz> onSaved;

  @override
  ConsumerState<QuizSettingsForm> createState() => _QuizSettingsFormState();
}

class _QuizSettingsFormState extends ConsumerState<QuizSettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final Quiz? _quiz = widget.quiz;

  late final _title = TextEditingController(text: _quiz?.title ?? '');
  late final _description = TextEditingController(text: _quiz?.description ?? '');
  late final _category = TextEditingController(text: _quiz?.category ?? '');
  late final _passing = TextEditingController(text: '${_quiz?.passingScore ?? 60}');
  late final _timeLimit = TextEditingController(text: _quiz?.timeLimitMinutes?.toString() ?? '');
  late final _maxAttempts = TextEditingController(text: '${_quiz?.maxAttempts ?? 0}');

  late String _difficulty =
      difficultyChoices.any((d) => d.$1 == _quiz?.difficulty) ? _quiz!.difficulty! : 'medium';
  late bool _shuffleQuestions = _quiz?.shuffleQuestions ?? false;
  late bool _shuffleAnswers = _quiz?.shuffleAnswers ?? false;
  late bool _showCorrect = _quiz?.showCorrectAnswers ?? true;
  late bool _showScore = _quiz?.showScoreAfterSubmit ?? true;
  late DateTime? _from = _quiz?.activeFrom;
  late DateTime? _until = _quiz?.activeUntil;

  late _Scope _scope = _quiz?.lessonId != null
      ? _Scope.lesson
      : (_quiz?.courseId != null ? _Scope.course : _Scope.general);
  late int? _courseId = _quiz?.lessonId != null ? (_quiz?.lessonCourseId ?? _quiz?.courseId) : _quiz?.courseId;
  late int? _lessonId = _quiz?.lessonId;

  bool _busy = false;
  String? _error;
  String? _scopeError;
  String? _windowError;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    _passing.dispose();
    _timeLimit.dispose();
    _maxAttempts.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final formOk = _formKey.currentState!.validate();
    final scopeError = switch (_scope) {
      _Scope.course when _courseId == null => 'اختر المقرر الذي يتبعه الاختبار.',
      _Scope.lesson when _lessonId == null => 'اختر الدرس الذي يتبعه الاختبار.',
      _ => null,
    };
    final windowError = _from != null && _until != null && !_until!.isAfter(_from!)
        ? 'موعد الإغلاق يجب أن يكون بعد موعد الفتح.'
        : null;
    setState(() {
      _scopeError = scopeError;
      _windowError = windowError;
      _error = null;
      _fieldErrors = const {};
    });
    if (!formOk || scopeError != null || windowError != null) {
      setState(() => _error = 'راجع الحقول المشار إليها ثم أعد الحفظ.');
      return;
    }

    setState(() => _busy = true);
    try {
      final description = _description.text.trim();
      final category = _category.text.trim();
      final saved = await ref.read(adminApiProvider).saveQuiz(
        id: _quiz?.id,
        fields: {
          'title': _title.text.trim(),
          'description': description.isEmpty ? null : description,
          'category': category.isEmpty ? null : category,
          'difficulty': _difficulty,
          'passing_score': int.parse(_passing.text),
          'time_limit_minutes': _timeLimit.text.isEmpty ? null : int.parse(_timeLimit.text),
          'max_attempts': int.parse(_maxAttempts.text),
          'shuffle_questions': _shuffleQuestions,
          'shuffle_answers': _shuffleAnswers,
          'show_correct_answers': _showCorrect,
          'show_score_after_submit': _showScore,
          'active_from': _from?.toUtc().toIso8601String(),
          'active_until': _until?.toUtc().toIso8601String(),
          'course_id': _scope == _Scope.course ? _courseId : null,
          'lesson_id': _scope == _Scope.lesson ? _lessonId : null,
        },
      );
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onSaved(saved);
    } catch (error) {
      final failure = ApiException.from(error);
      if (!mounted) return;
      setState(() {
        _fieldErrors = failure.fieldErrors;
        _scopeError = failure.fieldErrors['lesson_id'] ?? failure.fieldErrors['course_id'];
        _windowError = failure.fieldErrors['active_until'] ?? failure.fieldErrors['active_from'];
        _error = failure.display;
        _busy = false;
      });
    }
  }

  String? _intIn(String? value, int min, int max, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return optional ? null : 'هذا الحقل مطلوب.';
    final number = int.tryParse(text);
    if (number == null || number < min || number > max) return 'من $min إلى $max.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final compact = Breakpoints.isCompact(context);

    Widget pair(Widget first, Widget second) => compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 16), second],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: first), const SizedBox(width: 16), Expanded(child: second)],
          );

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            NoticeBanner(message: _error!, tone: Tone.danger),
            const SizedBox(height: 16),
          ],
          AppTextField(
            label: 'عنوان الاختبار',
            controller: _title,
            maxLength: 255,
            serverError: _fieldErrors['title'],
            validator: Validators.required('أدخل عنوان الاختبار.'),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'الوصف والتعليمات (اختياري)',
            controller: _description,
            maxLines: 5,
            minLines: 2,
            maxLength: 5000,
            helper: 'يظهر للطالب قبل بدء الاختبار.',
            serverError: _fieldErrors['description'],
          ),
          const SizedBox(height: 16),
          _scopeSection(context),
          const SizedBox(height: 16),
          pair(
            AppTextField(
              label: 'التصنيف (اختياري)',
              controller: _category,
              maxLength: 100,
              hint: 'مثال: عقيدة',
              serverError: _fieldErrors['category'],
            ),
            AppDropdown<String>(
              label: 'الصعوبة',
              value: _difficulty,
              items: difficultyChoices,
              onChanged: (value) => setState(() => _difficulty = value),
            ),
          ),
          const SizedBox(height: 24),
          const _Heading('النجاح والوقت والمحاولات'),
          pair(
            AppTextField(
              label: 'درجة النجاح (%)',
              controller: _passing,
              ltr: true,
              maxLength: 3,
              keyboardType: TextInputType.number,
              inputFormatters: digitsOnly,
              serverError: _fieldErrors['passing_score'],
              validator: (value) => _intIn(value, 1, 100),
            ),
            AppTextField(
              label: 'المدة بالدقائق',
              controller: _timeLimit,
              ltr: true,
              maxLength: 3,
              hint: 'بلا حد',
              helper: 'اتركه فارغاً لاختبار بلا وقت محدد.',
              keyboardType: TextInputType.number,
              inputFormatters: digitsOnly,
              serverError: _fieldErrors['time_limit_minutes'],
              validator: (value) => _intIn(value, 1, 600, optional: true),
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'عدد المحاولات المسموحة',
            controller: _maxAttempts,
            ltr: true,
            maxLength: 3,
            helper: '0 يعني محاولات غير محدودة.',
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
            serverError: _fieldErrors['max_attempts'],
            validator: (value) => _intIn(value, 0, 255),
          ),
          const SizedBox(height: 24),
          const _Heading('سلوك الاختبار'),
          _Toggle(
            title: 'ترتيب عشوائي للأسئلة',
            subtitle: 'يرى كل طالب الأسئلة بترتيب مختلف.',
            value: _shuffleQuestions,
            onChanged: (value) => setState(() => _shuffleQuestions = value),
          ),
          _Toggle(
            title: 'ترتيب عشوائي للخيارات',
            subtitle: 'تُبعثر خيارات أسئلة الاختيار (عدا صح/خطأ).',
            value: _shuffleAnswers,
            onChanged: (value) => setState(() => _shuffleAnswers = value),
          ),
          _Toggle(
            title: 'إظهار الدرجة بعد التسليم',
            subtitle: 'إن عُطّل لا يرى الطالب درجته ولا نتيجة النجاح.',
            value: _showScore,
            onChanged: (value) => setState(() => _showScore = value),
          ),
          _Toggle(
            title: 'إظهار الإجابات الصحيحة بعد التسليم',
            subtitle: 'يعرض مراجعة لكل سؤال مع الإجابة الصحيحة والشرح.',
            value: _showCorrect,
            onChanged: (value) => setState(() => _showCorrect = value),
          ),
          const SizedBox(height: 24),
          const _Heading('فترة الإتاحة (اختيارية)'),
          pair(
            _DateTimeField(
              label: 'يُفتح في',
              emptyLabel: 'متاح فور النشر',
              value: _from,
              onChanged: (value) => setState(() {
                _from = value;
                _windowError = null;
              }),
            ),
            _DateTimeField(
              label: 'يُغلق في',
              emptyLabel: 'بلا موعد إغلاق',
              value: _until,
              onChanged: (value) => setState(() {
                _until = value;
                _windowError = null;
              }),
            ),
          ),
          if (_windowError != null) _InlineError(_windowError!),
          const SizedBox(height: 24),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BusyButton(
              label: _quiz == null ? 'إنشاء الاختبار' : 'حفظ الإعدادات',
              icon: Icons.save_outlined,
              busy: _busy,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }

  Widget _scopeSection(BuildContext context) {
    final courses = ref.watch(adminCoursesProvider);
    final course = _scope == _Scope.lesson && _courseId != null ? ref.watch(adminCourseProvider(_courseId!)) : null;

    Widget? coursePicker;
    if (_scope != _Scope.general) {
      if (courses.hasValue) {
        final all = courses.value!;
        coursePicker = all.isEmpty
            ? const _InlineError('لا توجد مقررات. أنشئ مقرراً أولاً.')
            : AppDropdown<int>(
                label: 'المقرر',
                hint: 'اختر المقرر',
                value: _courseId,
                items: [for (final Course c in all) (c.id, c.title)],
                onChanged: (value) => setState(() {
                  if (_courseId != value) _lessonId = null;
                  _courseId = value;
                  _scopeError = null;
                }),
              );
      } else if (courses.hasError) {
        coursePicker = _LoadFailure(
          message: 'تعذّر تحميل المقررات.',
          onRetry: () => ref.invalidate(adminCoursesProvider),
        );
      } else {
        coursePicker = const LinearProgressIndicator(minHeight: 3);
      }
    }

    Widget? lessonPicker;
    if (course != null) {
      if (course.hasValue) {
        final lessons = course.value!.orderedLessons;
        lessonPicker = lessons.isEmpty
            ? const _InlineError('لا دروس في هذا المقرر بعد.')
            : AppDropdown<int>(
                label: 'الدرس',
                hint: 'اختر الدرس',
                value: _lessonId,
                items: [for (final Lesson l in lessons) (l.id, l.title)],
                onChanged: (value) => setState(() {
                  _lessonId = value;
                  _scopeError = null;
                }),
              );
      } else if (course.hasError) {
        lessonPicker = _LoadFailure(
          message: 'تعذّر تحميل دروس المقرر.',
          onRetry: () => ref.invalidate(adminCourseProvider(_courseId!)),
        );
      } else {
        lessonPicker = const LinearProgressIndicator(minHeight: 3);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<_Scope>(
          label: 'ارتباط الاختبار',
          value: _scope,
          items: const [
            (_Scope.general, 'اختبار عام — غير مرتبط بمقرر'),
            (_Scope.course, 'اختبار مقرر — يظهر ضمن المقرر'),
            (_Scope.lesson, 'اختبار درس — يُشترط إتمام الدرس، واجتيازه يفتح الدرس التالي'),
          ],
          onChanged: (value) => setState(() {
            _scope = value;
            _scopeError = null;
          }),
        ),
        if (coursePicker != null) ...[const SizedBox(height: 16), coursePicker],
        if (lessonPicker != null) ...[const SizedBox(height: 16), lessonPicker],
        if (_scopeError != null) _InlineError(_scopeError!),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: context.text.titleMedium?.copyWith(color: context.colors.secondary)),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(message, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
    );
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return NoticeBanner(
      tone: Tone.danger,
      message: message,
      action: TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(title),
      subtitle: Text(subtitle),
    );
  }
}

/// Optional date + time, picked with the platform dialogs.
class _DateTimeField extends StatelessWidget {
  const _DateTimeField({required this.label, required this.emptyLabel, required this.value, required this.onChanged});

  final String label;
  final String emptyLabel;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final initial = value ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return;
    onChanged(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: context.text.labelLarge),
        ),
        Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _pick(context),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
              child: Row(
                children: [
                  Icon(Icons.event_outlined, size: 20, color: colors.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        value == null ? emptyLabel : Fmt.dateTime(value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium?.copyWith(
                          color: value == null ? colors.onSurfaceVariant : colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  if (value != null)
                    IconButton(
                      tooltip: 'إزالة الموعد',
                      onPressed: () => onChanged(null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  else
                    const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
