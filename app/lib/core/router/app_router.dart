import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/admin/admin_routes.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/courses/catalog_screen.dart';
import '../../features/courses/course_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/student_shell.dart';
import '../../features/learning/learning_screen.dart';
import '../../features/lesson/lesson_screen.dart';
import '../../features/profile/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/quizzes/attempt_screen.dart';
import '../../features/quizzes/quiz_detail_screen.dart';
import '../../features/quizzes/quizzes_screen.dart';
import '../../features/quizzes/result_screen.dart';
import '../widgets/states.dart';

/// Paths a visitor may open without signing in.
bool isPublicPath(String path) =>
    path == '/' || path == '/courses' || RegExp(r'^/courses/\d+$').hasMatch(path);

bool isAuthPath(String path) => path == '/login' || path == '/register';

/// Where to send the user for [path] given the session, or `null` to stay.
/// Kept free of framework types so it can be unit-tested.
String? guardRedirect({
  required String path,
  required String fullLocation,
  required bool signedIn,
  required bool isAdmin,
  String? from,
}) {
  if (!signedIn) {
    if (isPublicPath(path) || isAuthPath(path)) return null;
    return Uri(path: '/login', queryParameters: {'from': fullLocation}).toString();
  }
  if (isAuthPath(path)) {
    if (from != null && from.startsWith('/') && !isAuthPath(Uri.parse(from).path)) return from;
    return isAdmin ? '/admin' : '/learning';
  }
  if (path.startsWith('/admin') && !isAdmin) return '/';
  return null;
}

int _id(GoRouterState state, String name) => int.tryParse(state.pathParameters[name] ?? '') ?? 0;

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever the session changes.
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(authProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      return guardRedirect(
        path: state.uri.path,
        fullLocation: state.uri.toString(),
        signedIn: auth.isSignedIn,
        isAdmin: auth.isAdmin,
        from: state.uri.queryParameters['from'],
      );
    },
    errorBuilder: (context, state) => Scaffold(
      body: MessageState(
        icon: Icons.explore_off_outlined,
        title: 'الصفحة غير موجودة',
        message: 'ربما نُقل الرابط أو كُتب بشكل غير صحيح.',
        actionLabel: 'العودة إلى الرئيسية',
        onAction: () => context.go('/'),
      ),
    ),
    routes: [
      ShellRoute(
        builder: (context, state, child) => StudentShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(path: '/courses', builder: (context, state) => const CatalogScreen()),
          GoRoute(path: '/courses/:id', builder: (context, state) => CourseScreen(courseId: _id(state, 'id'))),
          GoRoute(path: '/learning', builder: (context, state) => const LearningScreen()),
          GoRoute(path: '/quizzes', builder: (context, state) => const QuizzesScreen()),
          GoRoute(path: '/quizzes/:id', builder: (context, state) => QuizDetailScreen(quizId: _id(state, 'id'))),
          GoRoute(
            path: '/quizzes/:quizId/results/:resultId',
            builder: (context, state) =>
                ResultScreen(quizId: _id(state, 'quizId'), resultId: _id(state, 'resultId')),
          ),
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
        ],
      ),
      // Focused screens: no navigation chrome around them.
      GoRoute(
        path: '/courses/:courseId/lessons/:lessonId',
        builder: (context, state) =>
            LessonScreen(courseId: _id(state, 'courseId'), lessonId: _id(state, 'lessonId')),
      ),
      GoRoute(
        path: '/quizzes/:id/attempt',
        builder: (context, state) => AttemptScreen(quizId: _id(state, 'id')),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => RegisterScreen(from: state.uri.queryParameters['from']),
      ),
      ...adminRoutes(),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
