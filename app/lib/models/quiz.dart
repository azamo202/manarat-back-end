import '../core/utils/json.dart';

enum QuestionType {
  multipleChoice('multiple_choice', 'اختيار من متعدد'),
  multipleSelect('multiple_select', 'اختيار متعدد الإجابات'),
  trueFalse('true_false', 'صح أو خطأ'),
  shortText('short_text', 'إجابة قصيرة'),
  longText('long_text', 'إجابة مقالية'),
  matching('matching', 'مطابقة'),
  ordering('ordering', 'ترتيب'),
  fillInBlank('fill_in_blank', 'ملء الفراغات'),
  imageBased('image_based', 'سؤال على صورة'),
  audioBased('audio_based', 'سؤال على مقطع صوتي'),
  videoBased('video_based', 'سؤال على مقطع مرئي');

  const QuestionType(this.value, this.label);

  final String value;
  final String label;

  /// Exactly one option is picked.
  bool get isSingleChoice =>
      this == multipleChoice || this == trueFalse || this == imageBased || this == audioBased || this == videoBased;

  bool get isChoice => isSingleChoice || this == multipleSelect;

  bool get isText => this == shortText || this == longText;

  bool get requiresMedia => this == imageBased || this == audioBased || this == videoBased;

  /// Unknown values fall back to multiple choice so an older app version
  /// never crashes on a question type added later.
  static QuestionType parse(Object? value) =>
      values.firstWhere((type) => type.value == value, orElse: () => multipleChoice);
}

enum QuizStatus {
  draft('draft', 'مسودة'),
  published('published', 'منشور'),
  archived('archived', 'مؤرشف');

  const QuizStatus(this.value, this.label);

  final String value;
  final String label;

  static QuizStatus parse(Object? value) => values.firstWhere((s) => s.value == value, orElse: () => draft);
}

const difficultyLabels = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};

/// The signed-in student's standing on one quiz.
class QuizMyState {
  const QuizMyState({
    this.attemptsUsed = 0,
    this.attemptsLeft,
    this.activeAttemptId,
    this.passed = false,
    this.attempted = false,
    this.bestPercentage,
    this.lastResultId,
    this.canStart = false,
    this.blockReason,
  });

  final int attemptsUsed;

  /// `null` means unlimited.
  final int? attemptsLeft;
  final int? activeAttemptId;
  final bool passed;
  final bool attempted;
  final double? bestPercentage;
  final int? lastResultId;
  final bool canStart;
  final String? blockReason;

  bool get hasActiveAttempt => activeAttemptId != null;

  factory QuizMyState.fromJson(Json json) => QuizMyState(
        attemptsUsed: asInt(json['attempts_used']),
        attemptsLeft: asIntOrNull(json['attempts_left']),
        activeAttemptId: asIntOrNull(json['active_attempt_id']),
        passed: asBool(json['passed']),
        attempted: asBool(json['attempted']),
        bestPercentage: asDoubleOrNull(json['best_percentage']),
        lastResultId: asIntOrNull(json['last_result_id']),
        canStart: asBool(json['can_start']),
        blockReason: asStringOrNull(json['block_reason']),
      );
}

class Quiz {
  const Quiz({
    required this.id,
    required this.title,
    required this.passingScore,
    required this.maxAttempts,
    required this.status,
    this.description,
    this.category,
    this.difficulty,
    this.timeLimitMinutes,
    this.shuffleQuestions = false,
    this.shuffleAnswers = false,
    this.showCorrectAnswers = true,
    this.showScoreAfterSubmit = true,
    this.activeFrom,
    this.activeUntil,
    this.lessonId,
    this.courseId,
    this.lessonTitle,
    this.lessonCourseId,
    this.courseTitle,
    this.questionsCount = 0,
    this.totalPoints = 0,
    this.attemptsCount = 0,
    this.my = const QuizMyState(),
    this.history = const [],
    this.questions = const [],
  });

  final int id;
  final String title;
  final String? description;
  final String? category;
  final String? difficulty;
  final int passingScore;
  final int? timeLimitMinutes;

  /// 0 means unlimited.
  final int maxAttempts;
  final bool shuffleQuestions;
  final bool shuffleAnswers;
  final bool showCorrectAnswers;
  final bool showScoreAfterSubmit;
  final DateTime? activeFrom;
  final DateTime? activeUntil;
  final QuizStatus status;
  final int? lessonId;
  final int? courseId;
  final String? lessonTitle;
  final int? lessonCourseId;
  final String? courseTitle;
  final int questionsCount;
  final int totalPoints;
  final int attemptsCount;

  final QuizMyState my;
  final List<QuizResult> history;

  /// Full questions with the answer key — admin endpoints only.
  final List<Question> questions;

  String get difficultyLabel => difficultyLabels[difficulty] ?? 'متوسط';

  /// Where the quiz belongs, for display.
  String? get contextLabel => lessonTitle ?? courseTitle;

  factory Quiz.fromJson(Json json) {
    final lesson = asMapOrNull(json['lesson']);
    final course = asMapOrNull(json['course']);
    return Quiz(
      id: asInt(json['id']),
      title: asString(json['title']),
      description: asStringOrNull(json['description']),
      category: asStringOrNull(json['category']),
      difficulty: asStringOrNull(json['difficulty']),
      passingScore: asInt(json['passing_score'], 60),
      timeLimitMinutes: asIntOrNull(json['time_limit_minutes']),
      maxAttempts: asInt(json['max_attempts']),
      shuffleQuestions: asBool(json['shuffle_questions']),
      shuffleAnswers: asBool(json['shuffle_answers']),
      showCorrectAnswers: asBool(json['show_correct_answers'], true),
      showScoreAfterSubmit: asBool(json['show_score_after_submit'], true),
      activeFrom: asDate(json['active_from']),
      activeUntil: asDate(json['active_until']),
      status: QuizStatus.parse(json['status']),
      lessonId: asIntOrNull(json['lesson_id']),
      courseId: asIntOrNull(json['course_id']),
      lessonTitle: lesson == null ? null : asStringOrNull(lesson['title']),
      lessonCourseId: lesson == null ? null : asIntOrNull(lesson['course_id']),
      courseTitle: course == null ? null : asStringOrNull(course['title']),
      questionsCount: asInt(json['questions_count']),
      totalPoints: asInt(json['total_points']),
      attemptsCount: asInt(json['attempts_count']),
      my: QuizMyState.fromJson(asMap(json['my'])),
      history: mapList(json['history'], QuizResult.fromJson),
      questions: mapList(json['questions'], Question.fromJson),
    );
  }
}

class QuestionOption {
  const QuestionOption({required this.id, required this.content, this.isCorrect = false, this.matchTarget});

  final int id;
  final String content;

  /// Admin payloads only.
  final bool isCorrect;
  final String? matchTarget;

  factory QuestionOption.fromJson(Json json) => QuestionOption(
        id: asInt(json['id']),
        content: asString(json['content']),
        isCorrect: asBool(json['is_correct']),
        matchTarget: asStringOrNull(json['match_target']),
      );
}

class QuestionMedia {
  const QuestionMedia({required this.id, required this.type, required this.url, this.altText});

  final int id;

  /// `image`, `audio` or `video`.
  final String type;
  final String url;
  final String? altText;

  bool get isImage => type == 'image';

  factory QuestionMedia.fromJson(Json json) => QuestionMedia(
        id: asInt(json['id']),
        type: asString(json['type'], 'image'),
        url: asString(json['url']),
        altText: asStringOrNull(json['alt_text']),
      );
}

/// A question. The same class serves three payloads: the student's attempt
/// (no answer key), the post-submit review and the admin question bank.
class Question {
  const Question({
    required this.id,
    required this.type,
    required this.content,
    required this.points,
    this.hint,
    this.explanation,
    this.difficulty,
    this.options = const [],
    this.media = const [],
    this.matchTargets = const [],
    this.blanksCount = 1,
    this.pointsOverride,
    this.quizzesCount = 0,
    this.review,
  });

  final int id;
  final QuestionType type;
  final String content;
  final String? hint;
  final String? explanation;
  final String? difficulty;
  final int points;
  final List<QuestionOption> options;
  final List<QuestionMedia> media;
  final List<String> matchTargets;
  final int blanksCount;

  /// Admin only.
  final int? pointsOverride;
  final int quizzesCount;

  /// Present in review payloads.
  final QuestionReview? review;

  int get effectivePoints => pointsOverride ?? points;

  QuestionOption? option(int? id) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return null;
  }

  factory Question.fromJson(Json json) => Question(
        id: asInt(json['id']),
        type: QuestionType.parse(json['type']),
        content: asString(json['content']),
        hint: asStringOrNull(json['hint']),
        explanation: asStringOrNull(json['explanation']),
        difficulty: asStringOrNull(json['difficulty']),
        points: asInt(json['points'], 1),
        options: mapList(json['options'], QuestionOption.fromJson),
        media: mapList(json['media'], QuestionMedia.fromJson),
        matchTargets: asList(json['match_targets']).map(asString).toList(),
        blanksCount: asInt(json['blanks_count'], 1).clamp(1, 50),
        pointsOverride: asIntOrNull(json['points_override']),
        quizzesCount: asInt(json['quizzes_count']),
        review: json.containsKey('answered') ? QuestionReview.fromJson(json) : null,
      );
}

/// How one question was answered and graded.
class QuestionReview {
  const QuestionReview({
    required this.answered,
    required this.pending,
    required this.pointsEarned,
    this.answerId,
    this.answerValue,
    this.isCorrect,
    this.feedback,
    this.correct,
  });

  final int? answerId;
  final Json? answerValue;
  final bool answered;

  /// `null` while a text answer waits for a teacher.
  final bool? isCorrect;
  final bool pending;
  final int pointsEarned;
  final String? feedback;

  /// The answer key, mirroring the shape of [answerValue]. `null` when the
  /// quiz hides correct answers.
  final Json? correct;

  factory QuestionReview.fromJson(Json json) => QuestionReview(
        answerId: asIntOrNull(json['answer_id']),
        answerValue: asMapOrNull(json['answer_value']),
        answered: asBool(json['answered']),
        isCorrect: asBoolOrNull(json['is_correct']),
        pending: asBool(json['pending']),
        pointsEarned: asInt(json['points_earned']),
        feedback: asStringOrNull(json['feedback']),
        correct: asMapOrNull(json['correct']),
      );
}

class QuizAttempt {
  const QuizAttempt({
    required this.id,
    required this.quizId,
    required this.status,
    this.statusLabel = '',
    this.startedAt,
    this.submittedAt,
    this.remainingSeconds,
    this.resultId,
  });

  final int id;
  final int quizId;
  final String status;
  final String statusLabel;
  final DateTime? startedAt;
  final DateTime? submittedAt;

  /// `null` for untimed quizzes and for closed attempts.
  final int? remainingSeconds;
  final int? resultId;

  bool get isInProgress => status == 'in_progress';

  factory QuizAttempt.fromJson(Json json) => QuizAttempt(
        id: asInt(json['id']),
        quizId: asInt(json['quiz_id']),
        status: asString(json['status'], 'in_progress'),
        statusLabel: asString(json['status_label']),
        startedAt: asDate(json['started_at']),
        submittedAt: asDate(json['submitted_at']),
        remainingSeconds: asIntOrNull(json['remaining_seconds']),
        resultId: asIntOrNull(json['result_id']),
      );
}

/// Everything needed to run an attempt: the attempt, its questions in the
/// order this student must see them, and whatever was already saved.
class AttemptSession {
  const AttemptSession({
    required this.attempt,
    required this.quiz,
    required this.questions,
    required this.savedAnswers,
    required this.savedTime,
    this.resumed = false,
  });

  final QuizAttempt attempt;
  final Quiz quiz;
  final List<Question> questions;
  final Map<int, Json> savedAnswers;
  final Map<int, int> savedTime;
  final bool resumed;

  factory AttemptSession.fromJson(Json json) {
    final answers = <int, Json>{};
    final time = <int, int>{};
    for (final row in asList(json['saved_answers'])) {
      final map = asMap(row);
      final questionId = asInt(map['question_id']);
      final value = asMapOrNull(map['answer_value']);
      if (value != null) answers[questionId] = value;
      time[questionId] = asInt(map['time_spent_seconds']);
    }
    return AttemptSession(
      attempt: QuizAttempt.fromJson(asMap(json['attempt'])),
      quiz: Quiz.fromJson(asMap(json['quiz'])),
      questions: mapList(json['questions'], Question.fromJson),
      savedAnswers: answers,
      savedTime: time,
      resumed: asBool(json['resumed']),
    );
  }
}

class QuizResult {
  const QuizResult({
    required this.id,
    required this.quizId,
    required this.attemptNumber,
    required this.scoreVisible,
    required this.answersVisible,
    required this.needsReview,
    this.quizTitle,
    this.passingScore,
    this.attemptId,
    this.rawScore,
    this.maxScore,
    this.percentage,
    this.passed,
    this.durationSeconds,
    this.createdAt,
    this.reviewedAt,
    this.userId,
    this.userName,
    this.userEmail,
  });

  final int id;
  final int quizId;
  final String? quizTitle;
  final int? passingScore;
  final int? attemptId;
  final int attemptNumber;
  final bool scoreVisible;
  final bool answersVisible;
  final int? rawScore;
  final int? maxScore;
  final double? percentage;
  final bool? passed;
  final bool needsReview;
  final int? durationSeconds;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final int? userId;
  final String? userName;
  final String? userEmail;

  factory QuizResult.fromJson(Json json) {
    final user = asMapOrNull(json['user']);
    return QuizResult(
      id: asInt(json['id']),
      quizId: asInt(json['quiz_id']),
      quizTitle: asStringOrNull(json['quiz_title']),
      passingScore: asIntOrNull(json['passing_score']),
      attemptId: asIntOrNull(json['attempt_id']),
      attemptNumber: asInt(json['attempt_number'], 1),
      scoreVisible: asBool(json['score_visible'], true),
      answersVisible: asBool(json['answers_visible']),
      rawScore: asIntOrNull(json['raw_score']),
      maxScore: asIntOrNull(json['max_score']),
      percentage: asDoubleOrNull(json['percentage']),
      passed: asBoolOrNull(json['passed']),
      needsReview: asBool(json['needs_review']),
      durationSeconds: asIntOrNull(json['duration_seconds']),
      createdAt: asDate(json['created_at']),
      reviewedAt: asDate(json['reviewed_at']),
      userId: user == null ? null : asIntOrNull(user['id']),
      userName: user == null ? null : asStringOrNull(user['full_name']),
      userEmail: user == null ? null : asStringOrNull(user['email']),
    );
  }
}

/// A result together with its per-question breakdown.
class ResultDetail {
  const ResultDetail({required this.result, required this.review});

  final QuizResult result;
  final List<Question> review;

  factory ResultDetail.fromJson(Json json) => ResultDetail(
        result: QuizResult.fromJson(asMap(json['result'])),
        review: mapList(json['review'], Question.fromJson),
      );
}
