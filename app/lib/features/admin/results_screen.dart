import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../models/quiz.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

/// Pass / fail / pending pill of a result, as staff see it.
Widget resultOutcomePill(QuizResult result) {
  if (result.needsReview) {
    return const StatusPill('بانتظار التصحيح', tone: Tone.warning, icon: Icons.hourglass_top_rounded);
  }
  return result.passed == true
      ? const StatusPill('ناجح', tone: Tone.success, icon: Icons.check_rounded)
      : const StatusPill('لم ينجح', tone: Tone.danger, icon: Icons.close_rounded);
}

/// Every submitted attempt, newest first. The filters live in the URL so
/// links such as "pending reviews" open the list already filtered.
class AdminResultsScreen extends ConsumerStatefulWidget {
  const AdminResultsScreen({super.key, this.needsReview = false, this.quizId, this.userId});

  final bool needsReview;
  final int? quizId;
  final int? userId;

  @override
  ConsumerState<AdminResultsScreen> createState() => _AdminResultsScreenState();
}

class _AdminResultsScreenState extends ConsumerState<AdminResultsScreen> {
  int _page = 1;

  @override
  void didUpdateWidget(AdminResultsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.needsReview != widget.needsReview ||
        oldWidget.quizId != widget.quizId ||
        oldWidget.userId != widget.userId) {
      _page = 1;
    }
  }

  ResultsQuery get _query =>
      (page: _page, needsReview: widget.needsReview, quizId: widget.quizId, userId: widget.userId);

  void _go({bool? needsReview, bool clearQuiz = false, bool clearUser = false}) {
    final review = needsReview ?? widget.needsReview;
    final quizId = clearQuiz ? null : widget.quizId;
    final userId = clearUser ? null : widget.userId;
    context.go(Uri(
      path: '/admin/results',
      queryParameters: {
        if (review) 'needs_review': '1',
        if (quizId != null) 'quiz_id': '$quizId',
        if (userId != null) 'user_id': '$userId',
      },
    ).toString());
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(adminResultsProvider(_query));
    final filtered = widget.needsReview || widget.quizId != null || widget.userId != null;

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminResultsProvider);
        try {
          await ref.read(adminResultsProvider(_query).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        const PageHeader(
          title: 'النتائج والتصحيح',
          subtitle: 'كل تسليمات الطلاب، وتصحيح الإجابات المقالية يدوياً.',
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('كل النتائج'),
                selected: !widget.needsReview,
                onSelected: (_) => _go(needsReview: false),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.hourglass_top_rounded, size: 16),
                label: const Text('بانتظار التصحيح'),
                selected: widget.needsReview,
                onSelected: (_) => _go(needsReview: true),
              ),
              if (widget.quizId != null)
                InputChip(
                  label: Text(
                    results.value?.items.firstOrNull?.quizTitle ?? 'اختبار محدّد',
                    overflow: TextOverflow.ellipsis,
                  ),
                  avatar: const Icon(Icons.fact_check_outlined, size: 16),
                  onDeleted: () => _go(clearQuiz: true),
                  deleteButtonTooltipMessage: 'إلغاء تصفية الاختبار',
                ),
              if (widget.userId != null)
                InputChip(
                  label: Text(
                    results.value?.items.firstOrNull?.userName ?? 'طالب محدّد',
                    overflow: TextOverflow.ellipsis,
                  ),
                  avatar: const Icon(Icons.person_outline_rounded, size: 16),
                  onDeleted: () => _go(clearUser: true),
                  deleteButtonTooltipMessage: 'إلغاء تصفية الطالب',
                ),
            ],
          ),
        ),
        AsyncView<Paged<QuizResult>>(
          value: results,
          onRetry: () => ref.invalidate(adminResultsProvider(_query)),
          data: (page) {
            if (page.items.isEmpty) {
              return EmptyState(
                icon: widget.needsReview ? Icons.task_alt_rounded : Icons.grading_outlined,
                title: widget.needsReview ? 'لا شيء بانتظار التصحيح' : 'لا توجد نتائج',
                message: widget.needsReview
                    ? 'صُحّحت كل الإجابات المقالية.'
                    : (filtered ? 'لا نتائج تطابق هذه التصفية.' : 'تظهر النتائج هنا بعد أول تسليم لاختبار.'),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final result in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ResultRow(result: result),
                  ),
                PagerBar(
                  page: page.page,
                  lastPage: page.lastPage,
                  total: page.total,
                  onPage: (value) => setState(() => _page = value),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One result in a list; opens its review page. [showStudent] is turned off
/// where the student is already known from the page (user detail).
class ResultRow extends StatelessWidget {
  const ResultRow({super.key, required this.result, this.showStudent = true});

  final QuizResult result;
  final bool showStudent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final quizTitle = result.quizTitle ?? 'اختبار محذوف';
    return Panel(
      onTap: () => context.go('/admin/results/${result.id}'),
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showStudent ? (result.userName ?? 'مستخدم محذوف') : quizTitle,
                  style: context.text.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (showStudent)
                  Text(quizTitle, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    resultOutcomePill(result),
                    MetaItem(Icons.repeat_rounded, 'المحاولة ${result.attemptNumber}'),
                    MetaItem(Icons.event_outlined, Fmt.dateTime(result.createdAt)),
                    if ((result.durationSeconds ?? 0) > 0)
                      MetaItem(Icons.timer_outlined, Fmt.clock(result.durationSeconds!)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.percent(result.percentage),
                style: context.text.titleLarge?.copyWith(
                  color: result.needsReview
                      ? colors.onSurfaceVariant
                      : (result.passed == true ? context.palette.success : colors.error),
                ),
              ),
              if (result.rawScore != null && result.maxScore != null)
                Text('${result.rawScore} / ${result.maxScore}', style: context.text.bodySmall),
            ],
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_left_rounded, color: colors.onSurfaceVariant),
        ],
      ),
    );
  }
}
