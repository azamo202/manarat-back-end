import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manarat/core/api/api_exception.dart';
import 'package:manarat/core/utils/json.dart';
import 'package:manarat/data/student_api.dart';
import 'package:manarat/features/quizzes/attempt_engine.dart';
import 'package:manarat/models/quiz.dart';

/// Scriptable stand-in for the server.
class FakeGateway implements AttemptGateway {
  final List<List<AnswerPayload>> saves = [];
  final List<List<AnswerPayload>> submits = [];

  /// Errors to throw, consumed one per call.
  final List<Object> saveErrors = [];
  final List<Object> submitErrors = [];
  int? serverRemaining;

  @override
  Future<int?> save(List<AnswerPayload> answers) async {
    saves.add(answers);
    if (saveErrors.isNotEmpty) throw saveErrors.removeAt(0);
    return serverRemaining;
  }

  @override
  Future<SubmitOutcome> submit(List<AnswerPayload> answers) async {
    submits.add(answers);
    if (submitErrors.isNotEmpty) throw submitErrors.removeAt(0);
    return const SubmitOutcome(quizId: 1, resultId: 77);
  }
}

AttemptSession session({int? remaining = 600, Map<int, Json> saved = const {}, String status = 'in_progress'}) {
  return AttemptSession.fromJson({
    'attempt': {
      'id': 5,
      'quiz_id': 1,
      'status': status,
      'remaining_seconds': remaining,
      'result_id': status == 'in_progress' ? null : 42,
    },
    'quiz': {'id': 1, 'title': 'اختبار', 'passing_score': 60, 'max_attempts': 3, 'status': 'published'},
    'questions': [
      {
        'id': 10,
        'type': 'multiple_choice',
        'content': 'س1',
        'points': 1,
        'options': [
          {'id': 100, 'content': 'أ'},
          {'id': 101, 'content': 'ب'},
        ],
      },
      {'id': 11, 'type': 'short_text', 'content': 'س2', 'points': 2, 'options': <Object>[]},
      {'id': 12, 'type': 'fill_in_blank', 'content': 'س3', 'points': 2, 'blanks_count': 2},
    ],
    'saved_answers': [
      for (final entry in saved.entries)
        {'question_id': entry.key, 'answer_value': entry.value, 'time_spent_seconds': 4},
    ],
  });
}

const networkDown = ApiException('لا يوجد اتصال');

void main() {
  group('AttemptEngine', () {
    test('restores saved answers and position data from the session', () {
      final engine = AttemptEngine(
        session: session(saved: {
          10: {'selected_option_id': 101},
        }),
        gateway: FakeGateway(),
      );
      addTearDown(engine.dispose);

      expect(engine.questions, hasLength(3));
      expect(engine.isAnswered(10), isTrue);
      expect(engine.answerOf(10), {'selected_option_id': 101});
      expect(engine.answeredCount, 1);
      expect(engine.unansweredCount, 2);
      expect(engine.saveStatus, SaveStatus.saved);
    });

    test('autosaves a changed answer once, after the debounce', () {
      fakeAsync((async) {
        final gateway = FakeGateway();
        final engine = AttemptEngine(session: session(), gateway: gateway)..start();

        engine.setAnswer(10, {'selected_option_id': 100});
        engine.setAnswer(10, {'selected_option_id': 101});
        expect(engine.saveStatus, SaveStatus.pending);
        expect(gateway.saves, isEmpty);

        async.elapse(const Duration(seconds: 2));

        expect(gateway.saves, hasLength(1));
        expect(gateway.saves.single.single.questionId, 10);
        expect(gateway.saves.single.single.value, {'selected_option_id': 101});
        expect(engine.saveStatus, SaveStatus.saved);
        expect(engine.hasUnsavedChanges, isFalse);
        engine.dispose();
      });
    });

    test('a failed autosave keeps the answer and is retried', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..saveErrors.add(networkDown);
        final engine = AttemptEngine(session: session(), gateway: gateway)..start();

        engine.setAnswer(11, {'text': 'التوحيد'});
        async.elapse(const Duration(seconds: 2));
        expect(engine.saveStatus, SaveStatus.failed);
        expect(engine.hasUnsavedChanges, isTrue);
        expect(engine.answerOf(11), {'text': 'التوحيد'});

        async.elapse(const Duration(seconds: 7));
        expect(gateway.saves, hasLength(2));
        expect(engine.saveStatus, SaveStatus.saved);
        expect(engine.hasUnsavedChanges, isFalse);
        engine.dispose();
      });
    });

    test('empty answers count as unanswered', () {
      final engine = AttemptEngine(session: session(), gateway: FakeGateway());
      addTearDown(engine.dispose);

      engine.setAnswer(11, {'text': '   '});
      expect(engine.isAnswered(11), isFalse);

      engine.setAnswer(12, {
        'answers': ['', ' '],
      });
      expect(engine.isAnswered(12), isFalse);

      engine.setAnswer(12, {
        'answers': ['', 'مكة'],
      });
      expect(engine.isAnswered(12), isTrue);

      engine.setAnswer(12, null);
      expect(engine.isAnswered(12), isFalse);
    });

    test('clearing a saved answer sends null to the server', () {
      fakeAsync((async) {
        final gateway = FakeGateway();
        final engine = AttemptEngine(
          session: session(saved: {
            11: {'text': 'قديم'},
          }),
          gateway: gateway,
        )..start();

        engine.setAnswer(11, {'text': ''});
        async.elapse(const Duration(seconds: 2));

        expect(gateway.saves.single.single.questionId, 11);
        expect(gateway.saves.single.single.value, isNull);
        engine.dispose();
      });
    });

    test('submission carries every answer, including ones never autosaved', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..saveErrors.addAll([networkDown, networkDown]);
        final engine = AttemptEngine(
          session: session(saved: {
            10: {'selected_option_id': 100},
          }),
          gateway: gateway,
        )..start();

        engine.setAnswer(11, {'text': 'إجابة'});
        async.elapse(const Duration(seconds: 2)); // autosave fails

        engine.submit();
        async.flushMicrotasks();

        expect(gateway.submits, hasLength(1));
        expect(gateway.submits.single.map((a) => a.questionId), containsAll([10, 11]));
        expect(engine.phase, AttemptPhase.submitted);
        expect(engine.outcome?.resultId, 77);
        engine.dispose();
      });
    });

    test('pressing submit repeatedly sends a single request', () {
      fakeAsync((async) {
        final gateway = FakeGateway();
        final engine = AttemptEngine(session: session(), gateway: gateway)..start();

        engine
          ..submit()
          ..submit()
          ..submit();
        async.flushMicrotasks();

        expect(gateway.submits, hasLength(1));
        engine.dispose();
      });
    });

    test('a failed submission can be retried and loses nothing', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..submitErrors.add(networkDown);
        final engine = AttemptEngine(session: session(), gateway: gateway)..start();
        engine.setAnswer(10, {'selected_option_id': 101});

        engine.submit();
        async.flushMicrotasks();
        expect(engine.phase, AttemptPhase.active);
        expect(engine.submitError, isNotNull);
        expect(engine.answerOf(10), {'selected_option_id': 101});

        engine.submit();
        async.flushMicrotasks();
        expect(engine.phase, AttemptPhase.submitted);
        expect(engine.submitError, isNull);
        expect(gateway.submits.last.single.value, {'selected_option_id': 101});
        engine.dispose();
      });
    });

    test('submits by itself when the time runs out', () {
      fakeAsync((async) {
        final gateway = FakeGateway();
        final engine = AttemptEngine(session: session(remaining: 5), gateway: gateway, clock: () => async.getClock(DateTime(2026)).now())
          ..start();
        engine.setAnswer(10, {'selected_option_id': 100});

        async.elapse(const Duration(seconds: 4));
        expect(engine.phase, AttemptPhase.active);
        expect(engine.remainingSeconds, 1);

        async.elapse(const Duration(seconds: 2));
        expect(gateway.submits, hasLength(1));
        expect(gateway.submits.single.single.value, {'selected_option_id': 100});
        expect(engine.phase, AttemptPhase.submitted);
        engine.dispose();
      });
    });

    test('keeps retrying the automatic submission while offline', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..submitErrors.addAll([networkDown, networkDown]);
        final engine = AttemptEngine(
          session: session(remaining: 2),
          gateway: gateway,
          clock: () => async.getClock(DateTime(2026)).now(),
          retryDelay: const Duration(seconds: 5),
        )..start();

        async.elapse(const Duration(seconds: 3));
        expect(gateway.submits, hasLength(1));
        expect(engine.phase, AttemptPhase.active);
        expect(engine.canEdit, isFalse, reason: 'answers are locked once the time is up');

        async.elapse(const Duration(seconds: 12));
        expect(gateway.submits, hasLength(3));
        expect(engine.phase, AttemptPhase.submitted);
        engine.dispose();
      });
    });

    test('answers cannot change after the time is up', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..submitErrors.addAll(List.filled(5, networkDown));
        final engine = AttemptEngine(
          session: session(remaining: 1),
          gateway: gateway,
          clock: () => async.getClock(DateTime(2026)).now(),
        )..start();

        async.elapse(const Duration(seconds: 2));
        engine.setAnswer(10, {'selected_option_id': 100});
        expect(engine.isAnswered(10), isFalse);
        engine.dispose();
      });
    });

    test('follows the server clock after a save', () {
      fakeAsync((async) {
        final gateway = FakeGateway()..serverRemaining = 30;
        final engine = AttemptEngine(
          session: session(remaining: 600),
          gateway: gateway,
          clock: () => async.getClock(DateTime(2026)).now(),
        )..start();

        engine.setAnswer(10, {'selected_option_id': 100});
        async.elapse(const Duration(seconds: 2));

        expect(engine.remainingSeconds, lessThanOrEqualTo(30));
        engine.dispose();
      });
    });

    test('an attempt closed by the server stops accepting answers', () {
      fakeAsync((async) {
        final gateway = FakeGateway()
          ..saveErrors.add(const ApiException('مغلقة', statusCode: 409, data: {'code': 'attempt_closed', 'result_id': 9}));
        final engine = AttemptEngine(session: session(), gateway: gateway)..start();

        engine.setAnswer(10, {'selected_option_id': 100});
        async.elapse(const Duration(seconds: 2));

        expect(engine.phase, AttemptPhase.closed);
        expect(engine.closedResultId, 9);
        expect(engine.canEdit, isFalse);

        async.elapse(const Duration(seconds: 30));
        expect(gateway.saves, hasLength(1), reason: 'no more saves after closing');
        expect(gateway.submits, isEmpty);
        engine.dispose();
      });
    });

    test('untimed quizzes have no countdown and never auto-submit', () {
      fakeAsync((async) {
        final gateway = FakeGateway();
        final engine = AttemptEngine(session: session(remaining: null), gateway: gateway)..start();

        async.elapse(const Duration(hours: 3));

        expect(engine.isTimed, isFalse);
        expect(engine.remainingSeconds, isNull);
        expect(gateway.submits, isEmpty);
        expect(engine.canEdit, isTrue);
        engine.dispose();
      });
    });

    test('an attempt that is already finished opens as closed', () {
      final engine = AttemptEngine(session: session(status: 'submitted', remaining: null), gateway: FakeGateway());
      addTearDown(engine.dispose);

      expect(engine.phase, AttemptPhase.closed);
      expect(engine.closedResultId, 42);
    });

    test('navigation stays within bounds and flags toggle', () {
      final engine = AttemptEngine(session: session(), gateway: FakeGateway());
      addTearDown(engine.dispose);

      expect(engine.isFirst, isTrue);
      engine.previous();
      expect(engine.index, 0);
      engine
        ..next()
        ..next()
        ..next();
      expect(engine.index, 2);
      expect(engine.isLast, isTrue);

      engine.toggleFlag(11);
      expect(engine.isFlagged(11), isTrue);
      engine.toggleFlag(11);
      expect(engine.isFlagged(11), isFalse);
    });
  });
}
