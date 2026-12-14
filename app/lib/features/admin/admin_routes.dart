import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_shell.dart';
import 'course_curriculum_screen.dart';
import 'courses_screen.dart';
import 'dashboard_screen.dart';
import 'questions_screen.dart';
import 'quiz_analytics_screen.dart';
import 'quiz_editor_screen.dart';
import 'quizzes_screen.dart';
import 'result_review_screen.dart';
import 'results_screen.dart';
import 'user_detail_screen.dart';
import 'users_screen.dart';

int _id(GoRouterState state) => int.tryParse(state.pathParameters['id'] ?? '') ?? 0;

/// Administration area routes (all under `/admin`). Access control lives in
/// the main router's redirect: only administrators ever reach these.
List<RouteBase> adminRoutes() => [
      ShellRoute(
        builder: (context, state, child) => AdminShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/admin', builder: (context, state) => const DashboardScreen()),
          GoRoute(path: '/admin/courses', builder: (context, state) => const AdminCoursesScreen()),
          GoRoute(
            path: '/admin/courses/:id',
            builder: (context, state) => CourseCurriculumScreen(courseId: _id(state)),
          ),
          GoRoute(path: '/admin/quizzes', builder: (context, state) => const AdminQuizzesScreen()),
          // `/admin/quizzes/new` parses to id 0, which the editor treats as
          // "create a quiz".
          GoRoute(
            path: '/admin/quizzes/:id',
            builder: (context, state) => QuizEditorScreen(key: ValueKey(_id(state)), quizId: _id(state)),
          ),
          GoRoute(
            path: '/admin/quizzes/:id/analytics',
            builder: (context, state) => QuizAnalyticsScreen(quizId: _id(state)),
          ),
          GoRoute(path: '/admin/questions', builder: (context, state) => const QuestionBankScreen()),
          GoRoute(
            path: '/admin/results',
            builder: (context, state) {
              final query = state.uri.queryParameters;
              return AdminResultsScreen(
                needsReview: query['needs_review'] == '1',
                quizId: int.tryParse(query['quiz_id'] ?? ''),
                userId: int.tryParse(query['user_id'] ?? ''),
              );
            },
          ),
          GoRoute(
            path: '/admin/results/:id',
            builder: (context, state) => ResultReviewScreen(key: ValueKey(_id(state)), resultId: _id(state)),
          ),
          GoRoute(path: '/admin/users', builder: (context, state) => const AdminUsersScreen()),
          GoRoute(
            path: '/admin/users/:id',
            builder: (context, state) => AdminUserDetailScreen(userId: _id(state)),
          ),
        ],
      ),
    ];
