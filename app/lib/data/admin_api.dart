import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/utils/json.dart';
import '../models/admin.dart';
import '../models/course.dart';
import '../models/quiz.dart';
import '../models/user.dart';

final adminApiProvider = Provider<AdminApi>((ref) => AdminApi(ref.watch(apiClientProvider)));

/// One option row of a question being created or edited.
class OptionDraft {
  const OptionDraft({required this.content, this.isCorrect = false, this.matchTarget});

  final String content;
  final bool isCorrect;
  final String? matchTarget;

  Json toJson() => {
        'content': content,
        'is_correct': isCorrect,
        if (matchTarget != null) 'match_target': matchTarget,
      };
}

/// A manual grade for one answer.
class GradeDraft {
  const GradeDraft({required this.answerId, required this.points, this.feedback});

  final int answerId;
  final int points;
  final String? feedback;

  Json toJson() => {
        'answer_id': answerId,
        'points_earned': points,
        // Always sent: an empty note is how a teacher removes earlier feedback.
        'feedback': (feedback ?? '').trim().isEmpty ? null : feedback!.trim(),
      };
}

/// Administration endpoints. Every call requires an admin session.
class AdminApi {
  AdminApi(this._client);

  final ApiClient _client;

  Future<AdminStats> stats() async => AdminStats.fromJson(await _client.getMap('/admin/stats'));

  // ── Users ─────────────────────────────────────────────────────────────
  Future<Paged<AppUser>> users({int page = 1, String? search, String? role}) async => Paged.fromJson(
        await _client.get('/admin/users', query: {'page': page, 'search': search, 'role': role}),
        AppUser.fromJson,
      );

  Future<AdminUserDetail> user(int id) async => AdminUserDetail.fromJson(await _client.getMap('/admin/users/$id'));

  Future<String> setUserRole(int id, {required bool isAdmin}) async =>
      _message(await _client.put('/admin/users/$id/role', body: {'is_admin': isAdmin}));

  Future<String> deleteUser(int id) async => _message(await _client.delete('/admin/users/$id'));

  // ── Courses ───────────────────────────────────────────────────────────
  Future<List<Course>> courses() async => mapList(await _client.get('/admin/courses'), Course.fromJson);

  Future<Course> course(int id) async => Course.fromJson(await _client.getMap('/admin/courses/$id'));

  /// Creates ([id] == null) or updates a course. Files are optional.
  Future<String> saveCourse({
    int? id,
    required String title,
    String? description,
    String? teacher,
    String? level,
    required String section,
    required bool isActive,
    UploadFile? cover,
    UploadFile? plan,
    bool deleteCover = false,
    bool deletePlan = false,
  }) async =>
      _message(await _client.upload(id == null ? '/admin/courses' : '/admin/courses/$id', {
        'title': title,
        'description': description ?? '',
        'teacher': teacher ?? '',
        'level': level ?? '',
        'section': section,
        'is_active': isActive,
        'cover_image': cover,
        'plan_file': plan,
        if (deleteCover) 'delete_cover_image': true,
        if (deletePlan) 'delete_plan_file': true,
      }));

  Future<String> deleteCourse(int id) async => _message(await _client.delete('/admin/courses/$id'));

  Future<String> saveGroup({
    int? id,
    required int courseId,
    required String title,
    UploadFile? pdf,
    bool deletePdf = false,
  }) async =>
      _message(await _client.upload(id == null ? '/admin/lesson-groups' : '/admin/lesson-groups/$id', {
        if (id == null) 'course_id': courseId,
        'title': title,
        'pdf_file': pdf,
        if (deletePdf) 'delete_pdf_file': true,
      }));

  Future<String> deleteGroup(int id) async => _message(await _client.delete('/admin/lesson-groups/$id'));

  Future<String> saveLesson({
    int? id,
    required int courseId,
    required String title,
    required String youtube,
    required int durationSeconds,
    int? groupId,
  }) async {
    final body = {
      'course_id': courseId,
      'title': title,
      'youtube_video_id': youtube,
      'duration_in_seconds': durationSeconds,
      'lesson_group_id': groupId,
    };
    return _message(id == null
        ? await _client.post('/admin/lessons', body: body)
        : await _client.put('/admin/lessons/$id', body: body));
  }

  Future<String> deleteLesson(int id) async => _message(await _client.delete('/admin/lessons/$id'));

  /// Saves the order of every lesson of a course (and the group each sits in).
  Future<String> reorderLessons(int courseId, List<({int id, int? groupId})> lessons) async =>
      _message(await _client.post('/admin/courses/$courseId/reorder', body: {
        'lessons': [
          for (final lesson in lessons) {'id': lesson.id, 'lesson_group_id': lesson.groupId},
        ],
      }));

  // ── Question bank ─────────────────────────────────────────────────────
  Future<Paged<Question>> questions({int page = 1, int perPage = 20, String? search, String? type}) async =>
      Paged.fromJson(
        await _client.get('/admin/questions', query: {
          'page': page,
          'per_page': perPage,
          'search': search,
          'type': type,
        }),
        Question.fromJson,
      );

  Future<Question> saveQuestion({
    int? id,
    required QuestionType type,
    required String content,
    required int points,
    String? explanation,
    String? hint,
    String difficulty = 'medium',
    List<OptionDraft> options = const [],
    List<UploadFile> media = const [],
  }) async {
    final response = asMap(await _client.upload(id == null ? '/admin/questions' : '/admin/questions/$id', {
      'type': type.value,
      'content': content,
      'points': points,
      'explanation': explanation ?? '',
      'hint': hint ?? '',
      'difficulty': difficulty,
      // Multipart bodies cannot carry nested booleans reliably, so the
      // options travel as one JSON string (the server decodes it).
      'options': jsonEncode(options.map((o) => o.toJson()).toList()),
      if (media.isNotEmpty) 'media': media,
    }));
    return Question.fromJson(asMap(response['question']));
  }

  Future<String> deleteQuestion(int id) async => _message(await _client.delete('/admin/questions/$id'));

  Future<String> deleteQuestionMedia(int questionId, int mediaId) async =>
      _message(await _client.delete('/admin/questions/$questionId/media/$mediaId'));

  // ── Quizzes ───────────────────────────────────────────────────────────
  Future<Paged<Quiz>> quizzes({int page = 1, String? search, String? status}) async => Paged.fromJson(
        await _client.get('/admin/quizzes', query: {'page': page, 'search': search, 'status': status}),
        Quiz.fromJson,
      );

  Future<Quiz> quiz(int id) async => Quiz.fromJson(await _client.getMap('/admin/quizzes/$id'));

  Future<Quiz> saveQuiz({int? id, required Json fields}) async {
    final response = asMap(id == null
        ? await _client.post('/admin/quizzes', body: fields)
        : await _client.put('/admin/quizzes/$id', body: fields));
    return Quiz.fromJson(asMap(response['quiz']));
  }

  Future<String> deleteQuiz(int id) async => _message(await _client.delete('/admin/quizzes/$id'));

  Future<String> setQuizStatus(int id, QuizStatus status) async =>
      _message(await _client.post('/admin/quizzes/$id/status', body: {'status': status.value}));

  Future<Quiz> duplicateQuiz(int id) async =>
      Quiz.fromJson(asMap(asMap(await _client.post('/admin/quizzes/$id/duplicate'))['quiz']));

  /// Replaces the quiz's question list, in the given order.
  Future<String> syncQuizQuestions(int id, List<({int questionId, int? pointsOverride})> questions) async =>
      _message(await _client.put('/admin/quizzes/$id/questions', body: {
        'questions': [
          for (final q in questions) {'question_id': q.questionId, 'points_override': q.pointsOverride},
        ],
      }));

  Future<QuizAnalytics> quizAnalytics(int id) async =>
      QuizAnalytics.fromJson(await _client.getMap('/admin/quizzes/$id/analytics'));

  // ── Results & manual grading ──────────────────────────────────────────
  Future<Paged<QuizResult>> results({int page = 1, int? quizId, int? userId, bool needsReview = false}) async =>
      Paged.fromJson(
        await _client.get('/admin/results', query: {
          'page': page,
          'quiz_id': quizId,
          'user_id': userId,
          if (needsReview) 'needs_review': 1,
        }),
        QuizResult.fromJson,
      );

  Future<ResultDetail> result(int id) async => ResultDetail.fromJson(await _client.getMap('/admin/results/$id'));

  Future<(String message, ResultDetail detail)> grade(int resultId, List<GradeDraft> grades) async {
    final response = asMap(await _client.post(
      '/admin/results/$resultId/grade',
      body: {'grades': grades.map((g) => g.toJson()).toList()},
    ));
    return (asString(response['message']), ResultDetail.fromJson(response));
  }

  String _message(Object? response) => asString(asMap(response)['message'], 'تم.');
}
