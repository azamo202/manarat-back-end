import 'package:flutter_test/flutter_test.dart';
import 'package:manarat/core/theme/app_theme.dart';
import 'package:manarat/core/utils/json.dart';
import 'package:manarat/features/quizzes/question_input.dart';
import 'package:manarat/models/quiz.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts one question the way the attempt screen does: the latest answer is
/// kept by the parent and handed back in.
class _Host extends StatefulWidget {
  const _Host({super.key, required this.question, required this.answers});

  final Question question;
  final List<Json?> answers;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Json? _value;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            child: QuestionInput(
              question: widget.question,
              value: _value,
              onChanged: (value) {
                widget.answers.add(value);
                setState(() => _value = value);
              },
            ),
          ),
        ),
      ),
    );
  }
}

Question _question(String type, {List<Json> options = const [], Json extra = const {}}) =>
    Question.fromJson({'id': 1, 'type': type, 'content': 'سؤال', 'points': 5, 'options': options, ...extra});

const _options = <Json>[
  {'id': 11, 'content': 'الأول'},
  {'id': 12, 'content': 'الثاني'},
  {'id': 13, 'content': 'الثالث'},
];

void main() {
  testWidgets('single choice reports the chosen option', (tester) async {
    final answers = <Json?>[];
    await tester.pumpWidget(
      _Host(
        question: _question('multiple_choice', options: _options),
        answers: answers,
      ),
    );

    await tester.tap(find.text('الثاني'));
    await tester.pump();
    expect(answers.last, {'selected_option_id': 12});

    await tester.tap(find.text('الثالث'));
    await tester.pump();
    expect(answers.last, {'selected_option_id': 13});
  });

  testWidgets('multiple select toggles options on and off', (tester) async {
    final answers = <Json?>[];
    await tester.pumpWidget(
      _Host(
        question: _question('multiple_select', options: _options),
        answers: answers,
      ),
    );

    await tester.tap(find.text('الأول'));
    await tester.pump();
    await tester.tap(find.text('الثالث'));
    await tester.pump();
    expect(asIntList(answers.last!['selected_option_ids']).toSet(), {11, 13});

    await tester.tap(find.text('الأول'));
    await tester.pump();
    expect(asIntList(answers.last!['selected_option_ids']), [13]);
  });

  testWidgets('short text reports what was typed', (tester) async {
    final answers = <Json?>[];
    await tester.pumpWidget(_Host(question: _question('short_text'), answers: answers));

    await tester.enterText(find.byType(TextField), 'خمسة');
    await tester.pump();
    expect(answers.last, {'text': 'خمسة'});
  });

  testWidgets('fill in the blanks keeps one answer per blank', (tester) async {
    final answers = <Json?>[];
    await tester.pumpWidget(
      _Host(
        question: _question('fill_in_blank', extra: {'blanks_count': 2}),
        answers: answers,
      ),
    );

    expect(find.byType(TextField), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).at(1), 'الإيمان');
    await tester.pump();
    expect(answers.last, {
      'answers': ['', 'الإيمان'],
    });
  });

  testWidgets('every question type renders without errors', (tester) async {
    for (final type in QuestionType.values) {
      await tester.pumpWidget(
        _Host(
          key: ValueKey(type),
          question: _question(
            type.value,
            options: _options,
            extra: {
              'match_targets': ['أ', 'ب', 'ج'],
              'blanks_count': 2,
            },
          ),
          answers: [],
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'type $type');
    }
  });
}
