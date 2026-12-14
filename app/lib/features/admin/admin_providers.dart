import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../data/admin_api.dart';
import '../../models/admin.dart';
import '../../models/course.dart';
import '../../models/quiz.dart';
import '../../models/user.dart';

typedef UsersQuery = ({int page, String search, String role});
typedef QuizzesQuery = ({int page, String search, String status});
typedef QuestionsQuery = ({int page, String search, String type});
typedef ResultsQuery = ({int page, bool needsReview, int? quizId, int? userId});

final adminStatsProvider =
    FutureProvider.autoDispose<AdminStats>((ref) => ref.watch(adminApiProvider).stats());

final adminCoursesProvider =
    FutureProvider.autoDispose<List<Course>>((ref) => ref.watch(adminApiProvider).courses());

final adminCourseProvider =
    FutureProvider.autoDispose.family<Course, int>((ref, id) => ref.watch(adminApiProvider).course(id));

final adminUsersProvider = FutureProvider.autoDispose.family<Paged<AppUser>, UsersQuery>(
  (ref, query) => ref.watch(adminApiProvider).users(page: query.page, search: query.search, role: query.role),
);

final adminUserProvider =
    FutureProvider.autoDispose.family<AdminUserDetail, int>((ref, id) => ref.watch(adminApiProvider).user(id));

final adminQuizzesProvider = FutureProvider.autoDispose.family<Paged<Quiz>, QuizzesQuery>(
  (ref, query) =>
      ref.watch(adminApiProvider).quizzes(page: query.page, search: query.search, status: query.status),
);

final adminQuizProvider =
    FutureProvider.autoDispose.family<Quiz, int>((ref, id) => ref.watch(adminApiProvider).quiz(id));

final adminQuizAnalyticsProvider = FutureProvider.autoDispose
    .family<QuizAnalytics, int>((ref, id) => ref.watch(adminApiProvider).quizAnalytics(id));

final adminQuestionsProvider = FutureProvider.autoDispose.family<Paged<Question>, QuestionsQuery>(
  (ref, query) =>
      ref.watch(adminApiProvider).questions(page: query.page, search: query.search, type: query.type),
);

final adminResultsProvider = FutureProvider.autoDispose.family<Paged<QuizResult>, ResultsQuery>(
  (ref, query) => ref.watch(adminApiProvider).results(
        page: query.page,
        needsReview: query.needsReview,
        quizId: query.quizId,
        userId: query.userId,
      ),
);

final adminResultProvider =
    FutureProvider.autoDispose.family<ResultDetail, int>((ref, id) => ref.watch(adminApiProvider).result(id));
