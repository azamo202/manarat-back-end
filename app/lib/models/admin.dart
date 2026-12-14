import '../core/utils/json.dart';
import 'quiz.dart';
import 'user.dart';

class DailyCount {
  const DailyCount({required this.date, required this.count});

  final DateTime date;
  final int count;

  factory DailyCount.fromJson(Json json) => DailyCount(
        date: DateTime.tryParse(asString(json['date'])) ?? DateTime(2000),
        count: asInt(json['count']),
      );
}

class AdminStats {
  const AdminStats({
    required this.usersCount,
    required this.adminsCount,
    required this.coursesCount,
    required this.activeCourses,
    required this.lessonsCount,
    required this.totalWatches,
    required this.activeLearners,
    required this.totalQuizzes,
    required this.publishedQuizzes,
    required this.totalAttempts,
    required this.totalSubmissions,
    required this.pendingReviews,
    required this.overallPassRate,
    required this.avgScore,
    required this.signups,
    required this.recentUsers,
  });

  final int usersCount;
  final int adminsCount;
  final int coursesCount;
  final int activeCourses;
  final int lessonsCount;
  final int totalWatches;
  final int activeLearners;
  final int totalQuizzes;
  final int publishedQuizzes;
  final int totalAttempts;
  final int totalSubmissions;
  final int pendingReviews;
  final double overallPassRate;
  final double avgScore;
  final List<DailyCount> signups;
  final List<AppUser> recentUsers;

  factory AdminStats.fromJson(Json json) {
    final quizzes = asMap(json['quizzes']);
    return AdminStats(
      usersCount: asInt(json['users_count']),
      adminsCount: asInt(json['admins_count']),
      coursesCount: asInt(json['courses_count']),
      activeCourses: asInt(json['active_courses']),
      lessonsCount: asInt(json['lessons_count']),
      totalWatches: asInt(json['total_watches']),
      activeLearners: asInt(json['active_learners']),
      totalQuizzes: asInt(quizzes['total_quizzes']),
      publishedQuizzes: asInt(quizzes['published_quizzes']),
      totalAttempts: asInt(quizzes['total_attempts']),
      totalSubmissions: asInt(quizzes['total_submissions']),
      pendingReviews: asInt(quizzes['pending_reviews']),
      overallPassRate: asDouble(quizzes['overall_pass_rate']),
      avgScore: asDouble(quizzes['avg_score']),
      signups: mapList(json['signups'], DailyCount.fromJson),
      recentUsers: mapList(json['recent_users'], AppUser.fromJson),
    );
  }
}

class UserCourseProgress {
  const UserCourseProgress({
    required this.courseId,
    required this.courseTitle,
    required this.startedLessons,
    required this.completedLessons,
    this.lastActivityAt,
  });

  final int courseId;
  final String courseTitle;
  final int startedLessons;
  final int completedLessons;
  final DateTime? lastActivityAt;

  factory UserCourseProgress.fromJson(Json json) => UserCourseProgress(
        courseId: asInt(json['course_id']),
        courseTitle: asString(json['course_title']),
        startedLessons: asInt(json['started_lessons']),
        completedLessons: asInt(json['completed_lessons']),
        lastActivityAt: asDate(json['last_activity_at']),
      );
}

class AdminUserDetail {
  const AdminUserDetail({required this.user, required this.courses, required this.results});

  final AppUser user;
  final List<UserCourseProgress> courses;
  final List<QuizResult> results;

  factory AdminUserDetail.fromJson(Json json) => AdminUserDetail(
        user: AppUser.fromJson(asMap(json['user'])),
        courses: mapList(json['courses'], UserCourseProgress.fromJson),
        results: mapList(json['results'], QuizResult.fromJson),
      );
}

class ScoreBucket {
  const ScoreBucket({required this.label, required this.count});

  final String label;
  final int count;

  factory ScoreBucket.fromJson(Json json) =>
      ScoreBucket(label: asString(json['label']), count: asInt(json['count']));
}

class QuestionStat {
  const QuestionStat({
    required this.questionId,
    required this.content,
    required this.typeLabel,
    required this.totalAnswers,
    required this.correctCount,
    required this.wrongCount,
    required this.skipCount,
    required this.correctRate,
    required this.avgTimeSeconds,
  });

  final int questionId;
  final String content;
  final String typeLabel;
  final int totalAnswers;
  final int correctCount;
  final int wrongCount;
  final int skipCount;
  final double correctRate;
  final int avgTimeSeconds;

  factory QuestionStat.fromJson(Json json) => QuestionStat(
        questionId: asInt(json['question_id']),
        content: asString(json['content']),
        typeLabel: asString(json['type_label']),
        totalAnswers: asInt(json['total_answers']),
        correctCount: asInt(json['correct_count']),
        wrongCount: asInt(json['wrong_count']),
        skipCount: asInt(json['skip_count']),
        correctRate: asDouble(json['correct_rate']),
        avgTimeSeconds: asInt(json['avg_time_seconds']),
      );
}

class StudentScore {
  const StudentScore({
    required this.resultId,
    required this.userId,
    required this.fullName,
    required this.percentage,
    required this.attemptNumber,
  });

  final int resultId;
  final int userId;
  final String fullName;
  final double percentage;
  final int attemptNumber;

  factory StudentScore.fromJson(Json json) => StudentScore(
        resultId: asInt(json['result_id']),
        userId: asInt(json['user_id']),
        fullName: asString(json['full_name'], 'مستخدم محذوف'),
        percentage: asDouble(json['percentage']),
        attemptNumber: asInt(json['attempt_number'], 1),
      );
}

class QuizAnalytics {
  const QuizAnalytics({
    required this.title,
    required this.passingScore,
    required this.totalAttempts,
    required this.inProgressAttempts,
    required this.completedAttempts,
    required this.uniqueStudents,
    required this.passCount,
    required this.failCount,
    required this.pendingReviews,
    required this.passRate,
    required this.avgScore,
    required this.highestScore,
    required this.lowestScore,
    required this.avgDurationSeconds,
    required this.distribution,
    required this.questions,
    required this.topStudents,
    required this.strugglingStudents,
  });

  final String title;
  final int passingScore;
  final int totalAttempts;
  final int inProgressAttempts;
  final int completedAttempts;
  final int uniqueStudents;
  final int passCount;
  final int failCount;
  final int pendingReviews;
  final double passRate;
  final double avgScore;
  final double highestScore;
  final double lowestScore;
  final int avgDurationSeconds;
  final List<ScoreBucket> distribution;
  final List<QuestionStat> questions;
  final List<StudentScore> topStudents;
  final List<StudentScore> strugglingStudents;

  factory QuizAnalytics.fromJson(Json json) {
    final quiz = asMap(json['quiz']);
    final overview = asMap(json['overview']);
    return QuizAnalytics(
      title: asString(quiz['title']),
      passingScore: asInt(quiz['passing_score']),
      totalAttempts: asInt(overview['total_attempts']),
      inProgressAttempts: asInt(overview['in_progress_attempts']),
      completedAttempts: asInt(overview['completed_attempts']),
      uniqueStudents: asInt(overview['unique_students']),
      passCount: asInt(overview['pass_count']),
      failCount: asInt(overview['fail_count']),
      pendingReviews: asInt(overview['pending_reviews']),
      passRate: asDouble(overview['pass_rate']),
      avgScore: asDouble(overview['avg_score']),
      highestScore: asDouble(overview['highest_score']),
      lowestScore: asDouble(overview['lowest_score']),
      avgDurationSeconds: asInt(overview['avg_duration_seconds']),
      distribution: mapList(json['score_distribution'], ScoreBucket.fromJson),
      questions: mapList(json['questions'], QuestionStat.fromJson),
      topStudents: mapList(json['top_students'], StudentScore.fromJson),
      strugglingStudents: mapList(json['struggling_students'], StudentScore.fromJson),
    );
  }
}
