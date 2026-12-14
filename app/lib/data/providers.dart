import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../features/auth/auth_controller.dart';
import '../models/course.dart';
import '../models/quiz.dart';
import '../models/user.dart';
import 'student_api.dart';

/// Id of the signed-in user. Providers holding personal data watch it so
/// they reload when the account changes.
final _userIdProvider = Provider<int?>((ref) => ref.watch(authProvider.select((auth) => auth.user?.id)));

final coursesProvider =
    FutureProvider.autoDispose<List<Course>>((ref) => ref.watch(studentApiProvider).courses());

final courseProvider =
    FutureProvider.autoDispose.family<Course, int>((ref, id) => ref.watch(studentApiProvider).course(id));

final lessonProvider =
    FutureProvider.autoDispose.family<Lesson, int>((ref, id) => ref.watch(studentApiProvider).lesson(id));

final learningStateProvider = FutureProvider.autoDispose<LearningState>((ref) async {
  if (ref.watch(_userIdProvider) == null) return LearningState.empty;
  return ref.watch(studentApiProvider).learningState();
});

final myCoursesProvider = FutureProvider.autoDispose<List<Course>>((ref) async {
  if (ref.watch(_userIdProvider) == null) return const [];
  return ref.watch(studentApiProvider).myCourses();
});

final quizzesProvider = FutureProvider.autoDispose<List<Quiz>>((ref) async {
  if (ref.watch(_userIdProvider) == null) return const [];
  return ref.watch(studentApiProvider).quizzes();
});

final lessonQuizzesProvider = FutureProvider.autoDispose.family<List<Quiz>, int>((ref, lessonId) async {
  if (ref.watch(_userIdProvider) == null) return const [];
  return ref.watch(studentApiProvider).quizzes(lessonId: lessonId);
});

final quizProvider = FutureProvider.autoDispose.family<Quiz, int>((ref, id) {
  ref.watch(_userIdProvider);
  return ref.watch(studentApiProvider).quiz(id);
});

final myResultsProvider = FutureProvider.autoDispose<Paged<QuizResult>>((ref) {
  ref.watch(_userIdProvider);
  return ref.watch(studentApiProvider).myResults();
});

final resultProvider = FutureProvider.autoDispose.family<ResultDetail, ({int quizId, int resultId})>((ref, key) {
  ref.watch(_userIdProvider);
  return ref.watch(studentApiProvider).result(key.quizId, key.resultId);
});

final notificationsProvider = FutureProvider.autoDispose<NotificationFeed>((ref) async {
  if (ref.watch(_userIdProvider) == null) return const NotificationFeed(unreadCount: 0, items: []);
  return ref.watch(studentApiProvider).notifications();
});

/// Call after anything that changes the student's standing (lesson finished,
/// quiz submitted) so every screen shows fresh data.
void refreshLearning(WidgetRef ref) {
  ref
    ..invalidate(learningStateProvider)
    ..invalidate(myCoursesProvider)
    ..invalidate(quizzesProvider)
    ..invalidate(myResultsProvider)
    ..invalidate(notificationsProvider);
}

final lessonProgressProvider = FutureProvider.autoDispose.family<LessonProgress, int>((ref, lessonId) async {
  if (ref.watch(_userIdProvider) == null) return const LessonProgress(currentSecond: 0, isCompleted: false);
  return ref.watch(studentApiProvider).lessonProgress(lessonId);
});
