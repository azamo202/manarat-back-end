import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:manarat/core/api/api_client.dart';
import 'package:manarat/core/router/app_router.dart';
import 'package:manarat/core/utils/formatters.dart';
import 'package:manarat/core/utils/json.dart';
import 'package:manarat/features/home/student_shell.dart';
import 'package:manarat/models/course.dart';
import 'package:manarat/models/quiz.dart';

Lesson lesson(int id, {List<int> quizzes = const []}) => Lesson(
      id: id,
      courseId: 1,
      title: 'درس $id',
      youtubeVideoId: 'aqz-KE-bpKQ',
      durationSeconds: 600,
      orderNumber: id,
      quizzes: [for (final q in quizzes) LessonQuizRef(id: q, title: 'اختبار $q')],
    );

void main() {
  group('json readers', () {
    test('tolerate numbers sent as strings and the reverse', () {
      expect(asInt('12'), 12);
      expect(asInt(12.6), 13);
      expect(asInt(null, 3), 3);
      expect(asIntOrNull(''), isNull);
      expect(asDouble('87.50'), 87.5);
      expect(asBool(1), isTrue);
      expect(asBool('0'), isFalse);
      expect(asBoolOrNull(null), isNull);
      expect(asStringOrNull(''), isNull);
      expect(asMap(null), isEmpty);
      expect(mapList<int>('not a list', (_) => 1), isEmpty);
    });
  });

  group('formatters', () {
    test('clock', () {
      expect(Fmt.clock(75), '1:15');
      expect(Fmt.clock(3725), '1:02:05');
      expect(Fmt.clock(-4), '0:00');
    });

    test('Arabic plurals', () {
      expect(Fmt.questions(1), 'سؤال واحد');
      expect(Fmt.questions(2), 'سؤالان');
      expect(Fmt.questions(5), '5 أسئلة');
      expect(Fmt.questions(11), '11 سؤالاً');
      expect(Fmt.lessons(103), '103 دروس');
    });

    test('dates use Arabic month names with Western digits', () async {
      await initializeDateFormatting('ar');
      final text = Fmt.date(DateTime(2026, 12, 14));
      expect(text, contains('14'));
      expect(text, contains('2026'));
      expect(text, contains('ديسمبر'));
      expect(RegExp('[\u0660-\u0669]').hasMatch(Fmt.dateTime(DateTime(2026, 12, 14, 19, 32))), isFalse);
    });

    test('percent drops a useless decimal', () {
      expect(Fmt.percent(80), '80%');
      expect(Fmt.percent(66.67), '66.7%');
      expect(Fmt.percent(null), '—');
    });
  });

  group('lesson locking', () {
    final lessons = [lesson(1, quizzes: [50]), lesson(2), lesson(3)];

    test('only the first lesson is open for a new student', () {
      const state = LearningState.empty;
      expect(state.isUnlocked(lessons, lessons[0]), isTrue);
      expect(state.isUnlocked(lessons, lessons[1]), isFalse);
      expect(state.nextUp(lessons)?.id, 1);
    });

    test('watching is not enough when the lesson has a quiz', () {
      const state = LearningState(completedLessonIds: {1});
      expect(state.isLessonDone(lessons[0]), isFalse);
      expect(state.isUnlocked(lessons, lessons[1]), isFalse);
    });

    test('passing the quiz unlocks the next lesson', () {
      const state = LearningState(completedLessonIds: {1}, passedQuizIds: {50});
      expect(state.isLessonDone(lessons[0]), isTrue);
      expect(state.isUnlocked(lessons, lessons[1]), isTrue);
      expect(state.isUnlocked(lessons, lessons[2]), isFalse);
      expect(state.nextUp(lessons)?.id, 2);
    });

    test('a finished course has nothing next', () {
      const state = LearningState(completedLessonIds: {1, 2, 3}, passedQuizIds: {50});
      expect(state.nextUp(lessons), isNull);
    });
  });

  group('models', () {
    test('course keeps grouped lessons before ungrouped ones', () {
      final course = Course.fromJson({
        'id': 1,
        'title': 'كتاب التوحيد',
        'lessons_count': 3,
        'lesson_groups': [
          {
            'id': 1,
            'course_id': 1,
            'title': 'الباب الأول',
            'order_number': 1,
            'lessons': [
              {'id': 2, 'course_id': 1, 'title': 'ب', 'youtube_video_id': 'x', 'duration_in_seconds': '60'},
            ],
          },
        ],
        'lessons': [
          {'id': 9, 'course_id': 1, 'title': 'ج', 'youtube_video_id': 'x', 'duration_in_seconds': 60},
        ],
      });
      expect(course.orderedLessons.map((l) => l.id), [2, 9]);
      expect(course.isActive, isTrue);
    });

    test('unknown question types do not crash', () {
      final question = Question.fromJson({'id': 1, 'type': 'something_new', 'content': 'س'});
      expect(question.type, QuestionType.multipleChoice);
      expect(question.review, isNull);
    });

    test('review payload is parsed with the answer key', () {
      final question = Question.fromJson({
        'id': 1,
        'type': 'multiple_select',
        'content': 'س',
        'points': 4,
        'answered': true,
        'is_correct': null,
        'pending': true,
        'points_earned': '2',
        'answer_value': {
          'selected_option_ids': [1, 2],
        },
        'correct': {
          'selected_option_ids': [1, 3],
        },
      });
      expect(question.review!.pending, isTrue);
      expect(question.review!.isCorrect, isNull);
      expect(question.review!.pointsEarned, 2);
      expect(question.review!.correct, isNotNull);
    });

    test('hidden scores stay null instead of becoming zero', () {
      final result = QuizResult.fromJson({
        'id': 3,
        'quiz_id': 1,
        'score_visible': false,
        'percentage': null,
        'passed': null,
      });
      expect(result.scoreVisible, isFalse);
      expect(result.percentage, isNull);
      expect(result.passed, isNull);
    });

    test('unlimited attempts are represented by null', () {
      final quiz = Quiz.fromJson({
        'id': 1,
        'title': 'اختبار',
        'max_attempts': 0,
        'my': {'attempts_left': null, 'can_start': true},
      });
      expect(quiz.my.attemptsLeft, isNull);
      expect(quiz.my.canStart, isTrue);
    });

    test('pagination envelope', () {
      final page = Paged.fromJson({
        'data': [
          {'id': 1, 'quiz_id': 2},
        ],
        'meta': {'current_page': 1, 'last_page': 3, 'total': 41},
      }, QuizResult.fromJson);
      expect(page.items, hasLength(1));
      expect(page.hasMore, isTrue);
      expect(page.total, 41);
    });
  });

  group('route guard', () {
    String? guard(String path, {bool signedIn = false, bool isAdmin = false, String? from}) =>
        guardRedirect(path: path, fullLocation: path, signedIn: signedIn, isAdmin: isAdmin, from: from);

    test('visitors can browse the catalogue but not private pages', () {
      expect(guard('/'), isNull);
      expect(guard('/courses'), isNull);
      expect(guard('/courses/4'), isNull);
      expect(guard('/login'), isNull);
      expect(guard('/quizzes'), '/login?from=%2Fquizzes');
      expect(guard('/courses/4/lessons/2'), '/login?from=%2Fcourses%2F4%2Flessons%2F2');
      expect(guard('/admin'), '/login?from=%2Fadmin');
    });

    test('students are kept out of the admin area', () {
      expect(guard('/admin/users', signedIn: true), '/');
      expect(guard('/admin/users', signedIn: true, isAdmin: true), isNull);
    });

    test('after signing in the user returns to where they were going', () {
      expect(guard('/login', signedIn: true, from: '/quizzes/3'), '/quizzes/3');
      expect(guard('/login', signedIn: true), '/learning');
      expect(guard('/login', signedIn: true, isAdmin: true), '/admin');
      expect(guard('/login', signedIn: true, from: 'https://evil.example'), '/learning');
      expect(guard('/register', signedIn: true, from: '/login'), '/learning');
    });
  });

  test('navigation highlights the right tab', () {
    const paths = ['/', '/courses', '/learning', '/quizzes', '/profile'];
    expect(StudentShell.indexFor('/', paths), 0);
    expect(StudentShell.indexFor('/courses/3', paths), 1);
    expect(StudentShell.indexFor('/quizzes/2/results/9', paths), 3);
    expect(StudentShell.indexFor('/notifications', paths), 4);
  });
}
