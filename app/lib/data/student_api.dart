import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/utils/json.dart';
import '../models/course.dart';
import '../models/quiz.dart';
import '../models/user.dart';

final studentApiProvider = Provider<StudentApi>((ref) => StudentApi(ref.watch(apiClientProvider)));

/// One answer as sent to the server.
class AnswerPayload {
  const AnswerPayload({required this.questionId, required this.value, this.timeSpentSeconds = 0});

  final int questionId;
  final Json? value;
  final int timeSpentSeconds;

  Json toJson() => {
        'question_id': questionId,
        'answer_value': value,
        'time_spent_seconds': timeSpentSeconds,
      };
}

/// Result of submitting an attempt.
class SubmitOutcome {
  const SubmitOutcome({required this.quizId, this.resultId, this.result});

  final int quizId;
  final int? resultId;
  final QuizResult? result;
}

/// Everything a student (or a visitor) can ask the server for.
class StudentApi {
  StudentApi(this._client);

  final ApiClient _client;

  // ── Catalogue ─────────────────────────────────────────────────────────
  Future<List<Course>> courses({String? section}) async =>
      mapList(await _client.get('/courses', query: {'section': section}), Course.fromJson);

  Future<Course> course(int id) async => Course.fromJson(await _client.getMap('/courses/$id'));

  Future<Lesson> lesson(int id) async => Lesson.fromJson(await _client.getMap('/lessons/$id'));

  // ── Learning ──────────────────────────────────────────────────────────
  Future<List<Course>> myCourses() async => mapList(await _client.get('/my-courses'), Course.fromJson);

  Future<LearningState> learningState() async =>
      LearningState.fromJson(await _client.getMap('/my/learning-state'));

  Future<LessonProgress> lessonProgress(int lessonId) async =>
      LessonProgress.fromJson(await _client.getMap('/lessons/$lessonId/progress'));

  Future<LessonProgress> syncProgress(int lessonId, {required int seconds, bool completed = false}) async =>
      LessonProgress.fromJson(asMap(await _client.post(
        '/lessons/$lessonId/progress',
        body: {'seconds': seconds, if (completed) 'completed': true},
      )));

  Future<void> saveNotes(int lessonId, String notes) =>
      _client.post('/lessons/$lessonId/notes', body: {'notes': notes});

  // ── Quizzes ───────────────────────────────────────────────────────────
  Future<List<Quiz>> quizzes({int? lessonId, int? courseId}) async => mapList(
        await _client.get('/quizzes', query: {'lesson_id': lessonId, 'course_id': courseId}),
        Quiz.fromJson,
      );

  Future<Quiz> quiz(int id) async => Quiz.fromJson(await _client.getMap('/quizzes/$id'));

  Future<Paged<QuizResult>> myResults({int page = 1}) async =>
      Paged.fromJson(await _client.get('/my/quiz-results', query: {'page': page}), QuizResult.fromJson);

  Future<ResultDetail> result(int quizId, int resultId) async =>
      ResultDetail.fromJson(await _client.getMap('/quizzes/$quizId/results/$resultId'));

  /// Starts a new attempt, or resumes the one already running.
  Future<AttemptSession> startAttempt(int quizId) async =>
      AttemptSession.fromJson(asMap(await _client.post('/quizzes/$quizId/attempts')));

  Future<AttemptSession> attempt(int quizId, int attemptId) async =>
      AttemptSession.fromJson(await _client.getMap('/quizzes/$quizId/attempts/$attemptId'));

  /// Autosave. Returns the server's view of the remaining time (if timed).
  Future<int?> saveAnswers(int quizId, int attemptId, List<AnswerPayload> answers) async {
    final response = asMap(await _client.put(
      '/quizzes/$quizId/attempts/$attemptId/answers',
      body: {'answers': answers.map((a) => a.toJson()).toList()},
    ));
    return asIntOrNull(response['remaining_seconds']);
  }

  /// Final submission. Safe to call again if the response was lost.
  Future<SubmitOutcome> submitAttempt(int quizId, int attemptId, List<AnswerPayload> answers) async {
    final response = asMap(await _client.post(
      '/quizzes/$quizId/attempts/$attemptId/submit',
      body: {'answers': answers.map((a) => a.toJson()).toList()},
    ));
    final result = asMapOrNull(response['result']);
    return SubmitOutcome(
      quizId: quizId,
      resultId: asIntOrNull(response['result_id']),
      result: result == null ? null : QuizResult.fromJson(result),
    );
  }

  // ── Notifications ─────────────────────────────────────────────────────
  Future<NotificationFeed> notifications() async =>
      NotificationFeed.fromJson(await _client.getMap('/notifications'));

  Future<void> markNotificationsRead() => _client.post('/notifications/read');
}
