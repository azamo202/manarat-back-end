import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../data/providers.dart';
import '../../models/quiz.dart';
import '../quizzes/review_card.dart';
import 'admin_providers.dart';
import 'results_screen.dart';
import 'widgets/admin_widgets.dart';

/// Inputs for grading one answer by hand.
class _GradeInputs {
  _GradeInputs({required this.max, required String points, required String feedback})
      : points = TextEditingController(text: points),
        feedback = TextEditingController(text: feedback),
        _initialPoints = points,
        _initialFeedback = feedback;

  final int max;
  final TextEditingController points;
  final TextEditingController feedback;
  final String _initialPoints;
  final String _initialFeedback;

  bool get changed => points.text.trim() != _initialPoints || feedback.text.trim() != _initialFeedback;

  /// `null` when the field is empty or out of range.
  int? get value {
    final parsed = int.tryParse(points.text.trim());
    return parsed == null || parsed < 0 || parsed > max ? null : parsed;
  }

  bool get invalid => points.text.trim().isNotEmpty && value == null;

  void dispose() {
    points.dispose();
    feedback.dispose();
  }
}

/// A submitted attempt, question by question, with manual grading for
/// text answers.
class ResultReviewScreen extends ConsumerStatefulWidget {
  const ResultReviewScreen({super.key, required this.resultId});

  final int resultId;

  @override
  ConsumerState<ResultReviewScreen> createState() => _ResultReviewScreenState();
}

class _ResultReviewScreenState extends ConsumerState<ResultReviewScreen> {
  /// What is on screen: the loaded detail, replaced by the server's answer
  /// after each grading.
  ResultDetail? _detail;
  final Map<int, _GradeInputs> _inputs = {};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final inputs in _inputs.values) {
      inputs.dispose();
    }
    super.dispose();
  }

  static bool _gradable(Question question) {
    final review = question.review;
    return review != null && review.answerId != null && (review.pending || question.type.isText);
  }

  /// Shows [detail] and rebuilds the grading inputs from it.
  void _show(ResultDetail detail) {
    final old = _inputs.values.toList();
    _inputs.clear();
    for (final question in detail.review) {
      if (!_gradable(question)) continue;
      final review = question.review!;
      _inputs[review.answerId!] = _GradeInputs(
        max: question.points,
        points: review.pending ? '' : '${review.pointsEarned}',
        feedback: review.feedback ?? '',
      );
    }
    _detail = detail;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final inputs in old) {
        inputs.dispose();
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_inputs.values.any((inputs) => inputs.invalid)) {
      setState(() => _error = 'بعض الدرجات خارج المدى المسموح. صحّح الحقول المعلَّمة بالأحمر.');
      return;
    }
    final grades = [
      for (final MapEntry(key: answerId, value: inputs) in _inputs.entries)
        if (inputs.value != null && inputs.changed)
          GradeDraft(answerId: answerId, points: inputs.value!, feedback: inputs.feedback.text),
    ];
    if (grades.isEmpty) {
      setState(() => _error = 'أدخل درجة لإجابة واحدة على الأقل قبل الحفظ.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final (message, detail) = await ref.read(adminApiProvider).grade(widget.resultId, grades);
      if (!mounted) return;
      setState(() => _show(detail));
      showMessage(context, message);
      ref
        ..invalidate(adminResultProvider(widget.resultId))
        ..invalidate(adminResultsProvider)
        ..invalidate(adminStatsProvider)
        ..invalidate(adminQuizAnalyticsProvider)
        ..invalidate(adminUserProvider)
        ..invalidate(myResultsProvider)
        ..invalidate(notificationsProvider);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(adminResultProvider(widget.resultId));
    // Adopt freshly loaded data (first load, pull-to-refresh).
    ref.listen(adminResultProvider(widget.resultId), (previous, next) {
      if (next.hasValue && !next.isLoading && !_saving) setState(() => _show(next.value!));
    });
    if (_detail == null && loaded.hasValue) _show(loaded.value!);

    final detail = _detail;
    return PageScroll(
      topPadding: 12,
      maxWidth: 900,
      onRefresh: () async {
        ref.invalidate(adminResultProvider(widget.resultId));
        try {
          await ref.read(adminResultProvider(widget.resultId).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        BackLink(label: 'كل النتائج', onTap: () => context.go('/admin/results')),
        if (detail != null)
          _body(detail)
        else if (loaded.hasError)
          ErrorState(error: loaded.error!, onRetry: () => ref.invalidate(adminResultProvider(widget.resultId)))
        else
          const LoadingState(),
      ],
    );
  }

  Widget _body(ResultDetail detail) {
    final result = detail.result;
    final colors = context.colors;
    final pending = detail.review.where((q) => q.review?.pending ?? false).length;
    final hasGradable = _inputs.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: result.quizTitle ?? 'نتيجة اختبار',
          subtitle: 'المحاولة ${result.attemptNumber} · ${Fmt.dateTime(result.createdAt)}',
        ),
        Panel(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: result.userId == null ? null : () => context.go('/admin/users/${result.userId}'),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            result.userName ?? 'مستخدم محذوف',
                            style: context.text.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (result.userEmail != null)
                            Text(
                              result.userEmail!,
                              style: context.text.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        resultOutcomePill(result),
                        if (result.passingScore != null)
                          MetaItem(Icons.flag_outlined, 'النجاح من ${result.passingScore}%'),
                        if ((result.durationSeconds ?? 0) > 0)
                          MetaItem(Icons.timer_outlined, Fmt.duration(result.durationSeconds!)),
                        if (result.reviewedAt != null)
                          MetaItem(Icons.rate_review_outlined, 'صُحّح ${Fmt.dateTime(result.reviewedAt)}'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.percent(result.percentage),
                    style: context.text.headlineMedium?.copyWith(
                      fontFamily: AppTheme.bodyFont,
                      color: result.needsReview
                          ? colors.onSurface
                          : (result.passed == true ? context.palette.success : colors.error),
                    ),
                  ),
                  if (result.rawScore != null && result.maxScore != null)
                    Text('${result.rawScore} من ${result.maxScore}', style: context.text.bodySmall),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (pending > 0) ...[
          NoticeBanner(
            tone: Tone.warning,
            icon: Icons.grading_rounded,
            message:
                '$pending إجابة بانتظار تصحيحك. الدرجة الحالية مؤقتة، ويُبلَّغ الطالب بالنتيجة النهائية عند اكتمال التصحيح.',
          ),
          const SizedBox(height: 16),
        ],
        if (_error != null) ...[
          NoticeBanner(message: _error!, tone: Tone.danger),
          const SizedBox(height: 16),
        ],
        if (detail.review.isEmpty)
          const Panel(
            child: EmptyState(
              icon: Icons.quiz_outlined,
              title: 'لا تفاصيل لهذه المحاولة',
              message: 'ربما حُذفت أسئلة الاختبار بعد التسليم.',
            ),
          )
        else
          for (var i = 0; i < detail.review.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: QuestionReviewCard(
                question: detail.review[i],
                index: i,
                footer: _footerFor(detail.review[i]),
              ),
            ),
        if (hasGradable) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BusyButton(
              label: 'حفظ الدرجات',
              icon: Icons.save_outlined,
              busy: _saving,
              onPressed: _save,
            ),
          ),
        ],
      ],
    );
  }

  Widget? _footerFor(Question question) {
    final answerId = question.review?.answerId;
    final inputs = answerId == null ? null : _inputs[answerId];
    if (inputs == null) return null;
    final pending = question.review!.pending;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pending ? 'تصحيح هذه الإجابة' : 'تعديل الدرجة',
          style: context.text.labelLarge?.copyWith(color: context.colors.secondary),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 132,
              child: TextField(
                controller: inputs.points,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                maxLength: 4,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  labelText: 'الدرجة من ${inputs.max}',
                  counterText: '',
                  errorText: inputs.invalid ? '0 – ${inputs.max}' : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => setState(() => inputs.points.text = '${inputs.max}'),
                    child: const Text('كاملة'),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => setState(() => inputs.points.text = '0'),
                    child: const Text('صفر'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: inputs.feedback,
          enabled: !_saving,
          maxLines: 3,
          minLines: 1,
          maxLength: 2000,
          decoration: const InputDecoration(
            labelText: 'ملاحظة للطالب (اختيارية)',
            counterText: '',
          ),
        ),
      ],
    );
  }
}
