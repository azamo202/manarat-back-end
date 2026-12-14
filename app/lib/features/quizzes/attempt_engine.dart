import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../core/utils/json.dart';
import '../../data/student_api.dart';
import '../../models/quiz.dart';

/// The two server calls an attempt needs. An interface so the engine can be
/// tested without a network.
abstract interface class AttemptGateway {
  /// Autosaves [answers]; returns the server's remaining seconds (timed quizzes).
  Future<int?> save(List<AnswerPayload> answers);

  /// Hands the attempt in. Must be safe to call more than once.
  Future<SubmitOutcome> submit(List<AnswerPayload> answers);
}

enum AttemptPhase {
  /// The student is answering.
  active,

  /// The final submission is on its way.
  submitting,

  /// Submitted and graded: [AttemptEngine.outcome] is set.
  submitted,

  /// The server already closed this attempt (time ran out elsewhere, or it
  /// was submitted from another device).
  closed,
}

enum SaveStatus { saved, pending, saving, failed }

/// Runs one quiz attempt: holds the answers, autosaves them, counts the time
/// down and submits — by the student, or by itself when the time is up.
///
/// It is deliberately free of widgets so every rule can be unit-tested:
///  * answers are never lost: a failed autosave is retried, and the final
///    submission always carries every answer again;
///  * the countdown follows the device clock (so it survives the app being
///    suspended) and is re-aligned with the server after each save;
///  * when the time runs out the attempt submits itself, and keeps retrying
///    if the network is down;
///  * submitting twice is impossible, however often the button is pressed.
class AttemptEngine extends ChangeNotifier {
  AttemptEngine({
    required AttemptSession session,
    required this.gateway,
    DateTime Function()? clock,
    this.autosaveDelay = const Duration(milliseconds: 1500),
    this.retryDelay = const Duration(seconds: 6),
  })  : _clock = clock ?? DateTime.now,
        quiz = session.quiz,
        attempt = session.attempt,
        questions = List.unmodifiable(session.questions),
        _answers = Map.of(session.savedAnswers),
        _time = Map.of(session.savedTime) {
    final remaining = session.attempt.remainingSeconds;
    if (remaining != null) _deadline = _clock().add(Duration(seconds: remaining));
    _enteredAt = _clock();
    if (!session.attempt.isInProgress) {
      _phase = AttemptPhase.closed;
      closedResultId = session.attempt.resultId;
    }
  }

  final AttemptGateway gateway;
  final DateTime Function() _clock;
  final Duration autosaveDelay;
  final Duration retryDelay;

  final Quiz quiz;
  final QuizAttempt attempt;
  final List<Question> questions;

  final Map<int, Json> _answers;
  final Map<int, int> _time;
  final Set<int> _dirty = {};
  final Set<int> _flagged = {};

  DateTime? _deadline;
  late DateTime _enteredAt;
  Timer? _ticker;
  Timer? _autosave;
  DateTime? _nextAutoSubmit;
  bool _saving = false;
  bool _disposed = false;

  AttemptPhase _phase = AttemptPhase.active;
  SaveStatus _saveStatus = SaveStatus.saved;
  int _index = 0;

  /// Set once the attempt has been handed in.
  SubmitOutcome? outcome;

  /// Why the last submission failed (cleared on the next try).
  String? submitError;

  /// Result to show when the server reports the attempt as already closed.
  int? closedResultId;

  // ── Read-only state ────────────────────────────────────────────────────
  AttemptPhase get phase => _phase;
  SaveStatus get saveStatus => _saveStatus;
  int get index => _index;
  Question get current => questions[_index];
  bool get isFirst => _index == 0;
  bool get isLast => _index >= questions.length - 1;
  bool get isTimed => _deadline != null;

  /// Seconds left, never negative. `null` for untimed quizzes.
  int? get remainingSeconds {
    final deadline = _deadline;
    if (deadline == null) return null;
    final ms = deadline.difference(_clock()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  bool get timeIsUp => isTimed && remainingSeconds == 0;

  /// Answers can be changed only while the attempt is open and in time.
  bool get canEdit => _phase == AttemptPhase.active && !timeIsUp;

  Json? answerOf(int questionId) => _answers[questionId];
  bool isFlagged(int questionId) => _flagged.contains(questionId);
  bool isAnswered(int questionId) => _answers[questionId] != null;
  int get answeredCount => questions.where((q) => isAnswered(q.id)).length;
  int get unansweredCount => questions.length - answeredCount;
  bool get hasUnsavedChanges => _dirty.isNotEmpty;

  // ── Lifecycle ──────────────────────────────────────────────────────────
  /// Starts the clock. Call once after construction.
  void start() {
    if (_phase != AttemptPhase.active || questions.isEmpty) return;
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _tick();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _autosave?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _tick() {
    if (_phase == AttemptPhase.active && timeIsUp) {
      final now = _clock();
      final next = _nextAutoSubmit;
      if (next == null || !now.isBefore(next)) {
        _nextAutoSubmit = now.add(retryDelay);
        unawaited(submit());
      }
    }
    if (isTimed) _notify();
  }

  // ── Navigation ─────────────────────────────────────────────────────────
  void goTo(int index) {
    if (index < 0 || index >= questions.length || index == _index) return;
    _recordTime();
    _index = index;
    _notify();
  }

  void next() => goTo(_index + 1);
  void previous() => goTo(_index - 1);

  void toggleFlag(int questionId) {
    if (!_flagged.remove(questionId)) _flagged.add(questionId);
    _notify();
  }

  /// Adds the time spent on the current question to its total.
  void _recordTime() {
    if (questions.isEmpty) return;
    final now = _clock();
    final seconds = now.difference(_enteredAt).inSeconds;
    if (seconds > 0) {
      final id = current.id;
      _time[id] = (_time[id] ?? 0) + seconds;
      _enteredAt = now;
    }
  }

  // ── Answers ────────────────────────────────────────────────────────────
  /// Records the answer to a question (`null` clears it) and schedules an
  /// autosave. Ignored once the attempt is closed or out of time.
  void setAnswer(int questionId, Json? value) {
    if (!canEdit) return;
    final normalized = normalizeAnswer(value);
    if (normalized == null) {
      if (!_answers.containsKey(questionId)) return;
      _answers.remove(questionId);
    } else {
      _answers[questionId] = normalized;
    }
    _dirty.add(questionId);
    _saveStatus = SaveStatus.pending;
    _autosave?.cancel();
    _autosave = Timer(autosaveDelay, () => unawaited(flush()));
    _notify();
  }

  /// Treats structurally empty answers as "no answer", so a cleared text
  /// box or an unticked last checkbox does not count as answered.
  static Json? normalizeAnswer(Json? value) {
    if (value == null) return null;
    if (value.containsKey('text')) {
      return asString(value['text']).trim().isEmpty ? null : value;
    }
    if (value.containsKey('selected_option_ids')) {
      return asList(value['selected_option_ids']).isEmpty ? null : value;
    }
    if (value.containsKey('selected_option_id')) {
      return value['selected_option_id'] == null ? null : value;
    }
    if (value.containsKey('answers')) {
      return asList(value['answers']).every((a) => asString(a).trim().isEmpty) ? null : value;
    }
    if (value.containsKey('order')) {
      return asList(value['order']).isEmpty ? null : value;
    }
    if (value.containsKey('pairs')) {
      final pairs = asList(value['pairs']).map(asMap).where((p) => asString(p['right_value']).isNotEmpty).toList();
      return pairs.isEmpty ? null : {'pairs': pairs};
    }
    return value;
  }

  AnswerPayload _payload(int questionId) =>
      AnswerPayload(questionId: questionId, value: _answers[questionId], timeSpentSeconds: _time[questionId] ?? 0);

  /// Sends the unsaved answers now. Never throws.
  Future<void> flush() async {
    _autosave?.cancel();
    if (_phase != AttemptPhase.active || _saving || _dirty.isEmpty) return;

    _recordTime();
    final ids = _dirty.toList();
    final sent = {for (final id in ids) id: _answers[id]};
    _saving = true;
    _saveStatus = SaveStatus.saving;
    _notify();

    try {
      final remaining = await gateway.save([for (final id in ids) _payload(id)]);
      // Only answers that did not change while the request was in flight
      // are now safe on the server.
      for (final id in ids) {
        if (identical(_answers[id], sent[id])) _dirty.remove(id);
      }
      if (remaining != null && _deadline != null) {
        _deadline = _clock().add(Duration(seconds: remaining));
      }
      _saveStatus = _dirty.isEmpty ? SaveStatus.saved : SaveStatus.pending;
    } on ApiException catch (error) {
      if (error.isConflict) {
        _close(asIntOrNull(error.data['result_id']));
      } else {
        _saveStatus = SaveStatus.failed;
      }
    } catch (_) {
      _saveStatus = SaveStatus.failed;
    } finally {
      _saving = false;
    }

    if (_disposed || _phase != AttemptPhase.active) {
      _notify();
      return;
    }
    if (_dirty.isNotEmpty) {
      _autosave?.cancel();
      _autosave = Timer(
        _saveStatus == SaveStatus.failed ? retryDelay : autosaveDelay,
        () => unawaited(flush()),
      );
    }
    _notify();
  }

  /// Hands the attempt in. Every answer is sent again with the submission,
  /// so nothing depends on earlier autosaves having succeeded.
  Future<void> submit() async {
    if (_phase != AttemptPhase.active) return;
    _autosave?.cancel();
    _recordTime();
    _phase = AttemptPhase.submitting;
    submitError = null;
    _notify();

    final ids = {..._answers.keys, ..._dirty};
    try {
      outcome = await gateway.submit([for (final id in ids) _payload(id)]);
      _dirty.clear();
      _saveStatus = SaveStatus.saved;
      _phase = AttemptPhase.submitted;
      _ticker?.cancel();
    } on ApiException catch (error) {
      if (error.isConflict) {
        _close(asIntOrNull(error.data['result_id']));
      } else {
        submitError = error.display;
        _phase = AttemptPhase.active;
      }
    } catch (_) {
      submitError = 'تعذّر تسليم الاختبار. تحقق من اتصالك ثم أعد المحاولة.';
      _phase = AttemptPhase.active;
    }
    _notify();
  }

  void _close(int? resultId) {
    closedResultId = resultId ?? closedResultId;
    _phase = AttemptPhase.closed;
    _ticker?.cancel();
    _autosave?.cancel();
  }
}
