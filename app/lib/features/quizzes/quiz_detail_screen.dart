import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/providers.dart';
import '../../data/student_api.dart';
import '../../models/quiz.dart';
import 'quizzes_screen.dart';
import 'result_tile.dart';

class QuizDetailScreen extends ConsumerStatefulWidget {
  const QuizDetailScreen({super.key, required this.quizId});

  final int quizId;

  @override
  ConsumerState<QuizDetailScreen> createState() => _QuizDetailScreenState();
}

class _QuizDetailScreenState extends ConsumerState<QuizDetailScreen> {
  bool _starting = false;

  Future<void> _start(Quiz quiz) async {
    if (_starting) return;

    // Resuming needs no confirmation; starting spends an attempt.
    if (!quiz.my.hasActiveAttempt) {
      final timed = quiz.timeLimitMinutes != null;
      final sure = await confirm(
        context,
        title: 'بدء الاختبار',
        message: [
          if (timed) 'مدة الاختبار ${Fmt.minutes(quiz.timeLimitMinutes!)}، ويبدأ العدّ فور الضغط على «ابدأ» ولا يتوقف.',
          if (quiz.my.attemptsLeft != null) 'ستُحتسب هذه محاولة من محاولاتك (المتبقي: ${Fmt.attempts(quiz.my.attemptsLeft!)}).',
          'تُحفظ إجاباتك تلقائياً أثناء الحل.',
        ].join('\n'),
        confirmLabel: 'ابدأ',
      );
      if (!sure || !mounted) return;
    }

    setState(() => _starting = true);
    try {
      if (!quiz.my.hasActiveAttempt) {
        await ref.read(studentApiProvider).startAttempt(quiz.id);
        ref.invalidate(quizzesProvider);
      }
      if (mounted) context.go('/quizzes/${quiz.id}/attempt');
    } catch (error) {
      if (mounted) {
        showError(context, error);
        ref.invalidate(quizProvider(quiz.id));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.quizId;
    final quiz = ref.watch(quizProvider(id));

    return AsyncView<Quiz>(
      value: quiz,
      onRetry: () => ref.invalidate(quizProvider(id)),
      data: (quiz) {
        final my = quiz.my;
        final (label, tone, icon) = quizStanding(quiz);
        final backPath = quiz.lessonId != null && quiz.lessonCourseId != null
            ? '/courses/${quiz.lessonCourseId}/lessons/${quiz.lessonId}'
            : '/quizzes';

        final String cta;
        if (my.hasActiveAttempt) {
          cta = 'متابعة المحاولة الجارية';
        } else if (my.attempted) {
          cta = 'إعادة الاختبار';
        } else {
          cta = 'ابدأ الاختبار';
        }

        return PageScroll(
          maxWidth: 860,
          onRefresh: () async {
            ref.invalidate(quizProvider(id));
            await ref.read(quizProvider(id).future).catchError((_) => quiz);
          },
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => context.go(backPath),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(backPath == '/quizzes' ? 'كل الاختبارات' : 'العودة إلى الدرس'),
              ),
            ),
            const SizedBox(height: 8),
            if (quiz.contextLabel != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(quiz.contextLabel!, style: context.text.labelLarge?.copyWith(color: context.colors.secondary)),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(quiz.title, style: context.text.headlineLarge),
                StatusPill(label, tone: tone, icon: icon),
              ],
            ),
            if (quiz.description != null) ...[
              const SizedBox(height: 10),
              Text(quiz.description!, style: context.text.bodyLarge),
            ],
            const SizedBox(height: 24),
            ResponsiveGrid(
              minItemWidth: 150,
              spacing: 12,
              children: [
                _Fact(icon: Icons.help_outline_rounded, label: 'عدد الأسئلة', value: '${quiz.questionsCount}'),
                _Fact(
                  icon: Icons.timer_outlined,
                  label: 'المدة',
                  value: quiz.timeLimitMinutes == null ? 'مفتوحة' : Fmt.minutes(quiz.timeLimitMinutes!),
                ),
                _Fact(icon: Icons.flag_outlined, label: 'درجة النجاح', value: '${quiz.passingScore}%'),
                _Fact(
                  icon: Icons.replay_rounded,
                  label: 'المحاولات',
                  value: quiz.maxAttempts == 0 ? 'غير محدودة' : '${my.attemptsUsed} من ${quiz.maxAttempts}',
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (my.blockReason != null) ...[
              NoticeBanner(message: my.blockReason!, tone: Tone.warning, icon: Icons.lock_outline_rounded),
              const SizedBox(height: 16),
            ],
            if (my.hasActiveAttempt) ...[
              const NoticeBanner(
                message: 'لديك محاولة جارية لم تُسلَّم بعد. إجاباتك محفوظة ويمكنك إكمالها.',
                tone: Tone.warning,
                icon: Icons.timelapse_rounded,
              ),
              const SizedBox(height: 16),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: BusyButton(
                label: cta,
                icon: Icons.play_arrow_rounded,
                busy: _starting,
                onPressed: my.canStart ? () => _start(quiz) : null,
              ),
            ),
            const SizedBox(height: 32),
            const SectionTitle('قبل أن تبدأ'),
            Panel(
              child: Column(
                children: [
                  _Rule(
                    quiz.timeLimitMinutes == null
                        ? 'لا يوجد وقت محدد؛ خذ وقتك في الإجابة.'
                        : 'يبدأ العدّ التنازلي فور البدء ولا يتوقف حتى لو أغلقت التطبيق، وعند انتهائه تُسلَّم إجاباتك تلقائياً.',
                  ),
                  const _Rule('تُحفظ إجاباتك تلقائياً، ويمكنك التنقل بين الأسئلة وتعديل إجاباتك قبل التسليم.'),
                  _Rule(
                    quiz.showCorrectAnswers
                        ? 'بعد التسليم تظهر نتيجتك مع الإجابات الصحيحة وشرحها.'
                        : (quiz.showScoreAfterSubmit
                            ? 'بعد التسليم تظهر نتيجتك مباشرة.'
                            : 'تُعلن النتيجة لاحقاً بعد اعتمادها من المعلّم.'),
                  ),
                  const _Rule('الأسئلة المقالية يصحّحها المعلّم، وقد تتأخر نتيجتها النهائية قليلاً.', last: true),
                ],
              ),
            ),
            if (quiz.history.isNotEmpty) ...[
              const SizedBox(height: 32),
              const SectionTitle('محاولاتي السابقة'),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < quiz.history.length; i++) ...[
                      if (i > 0) const Divider(),
                      ResultTile(result: quiz.history[i], showQuizTitle: false),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.colors.secondary),
          const SizedBox(height: 10),
          Text(value, style: context.text.titleLarge),
          Text(label, style: context.text.bodySmall),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.text, {this.last = false});

  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: context.colors.secondary, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: context.text.bodyMedium)),
        ],
      ),
    );
  }
}
