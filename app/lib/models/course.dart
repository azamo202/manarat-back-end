import '../core/utils/json.dart';

/// A quiz attached to a lesson, as listed inside the curriculum.
class LessonQuizRef {
  const LessonQuizRef({required this.id, required this.title});

  final int id;
  final String title;

  factory LessonQuizRef.fromJson(Json json) =>
      LessonQuizRef(id: asInt(json['id']), title: asString(json['title']));
}

class Lesson {
  const Lesson({
    required this.id,
    required this.courseId,
    required this.title,
    required this.youtubeVideoId,
    required this.durationSeconds,
    required this.orderNumber,
    this.groupId,
    this.quizzes = const [],
    this.courseTitle,
  });

  final int id;
  final int courseId;
  final int? groupId;
  final String title;
  final String youtubeVideoId;
  final int durationSeconds;
  final int orderNumber;
  final List<LessonQuizRef> quizzes;

  /// Only present when the lesson is fetched on its own.
  final String? courseTitle;

  factory Lesson.fromJson(Json json) => Lesson(
        id: asInt(json['id']),
        courseId: asInt(json['course_id']),
        groupId: asIntOrNull(json['lesson_group_id']),
        title: asString(json['title']),
        youtubeVideoId: asString(json['youtube_video_id']),
        durationSeconds: asInt(json['duration_in_seconds']),
        orderNumber: asInt(json['order_number']),
        quizzes: mapList(json['quizzes'], LessonQuizRef.fromJson),
        courseTitle: asStringOrNull(asMap(json['course'])['title']),
      );
}

class LessonGroup {
  const LessonGroup({
    required this.id,
    required this.courseId,
    required this.title,
    required this.orderNumber,
    this.pdfUrl,
    this.lessons = const [],
  });

  final int id;
  final int courseId;
  final String title;
  final int orderNumber;
  final String? pdfUrl;
  final List<Lesson> lessons;

  factory LessonGroup.fromJson(Json json) => LessonGroup(
        id: asInt(json['id']),
        courseId: asInt(json['course_id']),
        title: asString(json['title']),
        orderNumber: asInt(json['order_number']),
        pdfUrl: asStringOrNull(json['pdf_file_url']),
        lessons: mapList(json['lessons'], Lesson.fromJson),
      );
}

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.isActive,
    required this.section,
    this.description,
    this.teacher,
    this.level,
    this.coverUrl,
    this.planUrl,
    this.lessonsCount = 0,
    this.totalDurationSeconds = 0,
    this.groups = const [],
    this.ungroupedLessons = const [],
    this.completedLessonsCount = 0,
    this.lastLessonId,
    this.lastLessonTitle,
    this.lastActivityAt,
  });

  final int id;
  final String title;
  final String? description;
  final String? teacher;
  final String? level;
  final String section;
  final bool isActive;
  final String? coverUrl;
  final String? planUrl;
  final int lessonsCount;
  final int totalDurationSeconds;

  /// Curriculum — only filled by the course detail endpoints.
  final List<LessonGroup> groups;
  final List<Lesson> ungroupedLessons;

  /// "My courses" extras.
  final int completedLessonsCount;
  final int? lastLessonId;
  final String? lastLessonTitle;
  final DateTime? lastActivityAt;

  /// Every lesson in study order: grouped lessons first (group by group),
  /// then the lessons that belong to no group.
  List<Lesson> get orderedLessons => [for (final group in groups) ...group.lessons, ...ungroupedLessons];

  double get progress => lessonsCount == 0 ? 0 : (completedLessonsCount / lessonsCount).clamp(0, 1).toDouble();

  factory Course.fromJson(Json json) {
    final last = asMapOrNull(json['last_lesson']);
    return Course(
      id: asInt(json['id']),
      title: asString(json['title']),
      description: asStringOrNull(json['description']),
      teacher: asStringOrNull(json['teacher']),
      level: asStringOrNull(json['level']),
      section: asString(json['section'], 'homepage'),
      isActive: asBool(json['is_active'], true),
      coverUrl: asStringOrNull(json['cover_image_url']),
      planUrl: asStringOrNull(json['plan_file_url']),
      lessonsCount: asInt(json['lessons_count']),
      totalDurationSeconds: asInt(json['total_duration_seconds']),
      groups: mapList(json['lesson_groups'], LessonGroup.fromJson),
      ungroupedLessons: mapList(json['lessons'], Lesson.fromJson),
      completedLessonsCount: asInt(json['completed_lessons_count']),
      lastLessonId: last == null ? null : asIntOrNull(last['id']),
      lastLessonTitle: last == null ? null : asStringOrNull(last['title']),
      lastActivityAt: asDate(json['last_activity_at']),
    );
  }
}

class LessonProgress {
  const LessonProgress({required this.currentSecond, required this.isCompleted, this.notes});

  final int currentSecond;
  final bool isCompleted;
  final String? notes;

  factory LessonProgress.fromJson(Json json) => LessonProgress(
        currentSecond: asInt(json['current_second']),
        isCompleted: asBool(json['is_completed']),
        notes: asStringOrNull(json['personal_notes']),
      );
}

/// What the student has finished so far; drives lesson locking.
class LearningState {
  const LearningState({
    this.completedLessonIds = const {},
    this.attemptedQuizIds = const {},
    this.passedQuizIds = const {},
  });

  final Set<int> completedLessonIds;
  final Set<int> attemptedQuizIds;
  final Set<int> passedQuizIds;

  static const empty = LearningState();

  factory LearningState.fromJson(Json json) => LearningState(
        completedLessonIds: asIntList(json['completed_lesson_ids']).toSet(),
        attemptedQuizIds: asIntList(json['attempted_quiz_ids']).toSet(),
        passedQuizIds: asIntList(json['passed_quiz_ids']).toSet(),
      );

  /// A lesson is finished once it was watched and every quiz attached to it
  /// has been passed.
  bool isLessonDone(Lesson lesson) =>
      completedLessonIds.contains(lesson.id) && lesson.quizzes.every((quiz) => passedQuizIds.contains(quiz.id));

  /// Lessons unlock strictly in order: everything before must be finished.
  bool isUnlocked(List<Lesson> ordered, Lesson lesson) {
    for (final previous in ordered) {
      if (previous.id == lesson.id) return true;
      if (!isLessonDone(previous)) return false;
    }
    return true;
  }

  /// The lesson the student should open next, if any.
  Lesson? nextUp(List<Lesson> ordered) {
    for (final lesson in ordered) {
      if (!isLessonDone(lesson)) return lesson;
    }
    return null;
  }
}
