import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/json.dart';
import '../../models/quiz.dart';

/// The answering control for one question, whatever its type.
///
/// [value] uses the server's answer format and [onChanged] reports the new
/// value in that same format (`null` = no answer).
class QuestionInput extends StatelessWidget {
  const QuestionInput({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final Question question;
  final Json? value;
  final ValueChanged<Json?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final type = question.type;
    final answer = value ?? const <String, dynamic>{};

    if (type == QuestionType.multipleSelect) {
      final selected = asIntList(answer['selected_option_ids']).toSet();
      return _OptionList(
        options: question.options,
        isSelected: (option) => selected.contains(option.id),
        multi: true,
        enabled: enabled,
        caption: 'يمكنك اختيار أكثر من إجابة.',
        onTap: (option) {
          final next = {...selected};
          if (!next.remove(option.id)) next.add(option.id);
          // Keep the server's option order so the payload is stable.
          onChanged({
            'selected_option_ids': [
              for (final o in question.options)
                if (next.contains(o.id)) o.id,
            ],
          });
        },
      );
    }

    if (type.isSingleChoice) {
      final selected = asIntOrNull(answer['selected_option_id']);
      return _OptionList(
        options: question.options,
        isSelected: (option) => option.id == selected,
        enabled: enabled,
        sideBySide: type == QuestionType.trueFalse,
        onTap: (option) => onChanged({'selected_option_id': option.id}),
      );
    }

    if (type.isText) {
      return _TextAnswer(
        key: ValueKey('text-${question.id}'),
        initial: asString(answer['text']),
        long: type == QuestionType.longText,
        enabled: enabled,
        onChanged: (text) => onChanged({'text': text}),
      );
    }

    if (type == QuestionType.fillInBlank) {
      return _BlanksAnswer(
        key: ValueKey('blanks-${question.id}'),
        count: question.blanksCount,
        initial: asList(answer['answers']).map(asString).toList(),
        enabled: enabled,
        onChanged: (answers) => onChanged({'answers': answers}),
      );
    }

    if (type == QuestionType.ordering) {
      final saved = asIntList(answer['order']);
      final ids = [for (final option in question.options) option.id];
      // Use the saved order when it is a valid arrangement of the options.
      final valid = saved.length == ids.length && saved.toSet().containsAll(ids);
      return _OrderingAnswer(
        question: question,
        order: valid ? saved : ids,
        confirmed: valid,
        enabled: enabled,
        onChanged: (order) => onChanged({'order': order}),
      );
    }

    // Matching.
    final pairs = {
      for (final pair in asList(answer['pairs']).map(asMap)) asInt(pair['left_id']): asString(pair['right_value']),
    };
    return _MatchingAnswer(
      question: question,
      pairs: pairs,
      enabled: enabled,
      onChanged: (next) => onChanged({
        'pairs': [
          for (final option in question.options)
            if ((next[option.id] ?? '').isNotEmpty) {'left_id': option.id, 'right_value': next[option.id]},
        ],
      }),
    );
  }
}

class _OptionList extends StatelessWidget {
  const _OptionList({
    required this.options,
    required this.isSelected,
    required this.onTap,
    required this.enabled,
    this.multi = false,
    this.sideBySide = false,
    this.caption,
  });

  final List<QuestionOption> options;
  final bool Function(QuestionOption option) isSelected;
  final ValueChanged<QuestionOption> onTap;
  final bool enabled;
  final bool multi;
  final bool sideBySide;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      for (var i = 0; i < options.length; i++)
        _OptionTile(
          label: options[i].content,
          letter: multi || sideBySide ? null : _letters[i % _letters.length],
          selected: isSelected(options[i]),
          multi: multi,
          centered: sideBySide,
          onTap: enabled ? () => onTap(options[i]) : null,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (caption != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(caption!, style: context.text.bodySmall),
          ),
        if (sideBySide && options.length == 2)
          Row(
            children: [
              Expanded(child: tiles[0]),
              const SizedBox(width: 12),
              Expanded(child: tiles[1]),
            ],
          )
        else
          for (final tile in tiles) Padding(padding: const EdgeInsets.only(bottom: 10), child: tile),
      ],
    );
  }

  static const _letters = ['أ', 'ب', 'ج', 'د', 'هـ', 'و', 'ز', 'ح', 'ط', 'ي'];
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.letter,
    this.multi = false,
    this.centered = false,
  });

  final String label;
  final String? letter;
  final bool selected;
  final bool multi;
  final bool centered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final Widget leading;
    if (multi) {
      leading = Icon(
        selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
        color: selected ? colors.primary : colors.outline,
      );
    } else if (letter != null) {
      leading = AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          border: Border.all(color: selected ? colors.primary : colors.outline),
          shape: BoxShape.circle,
        ),
        child: Text(
          letter!,
          style: context.text.labelMedium?.copyWith(color: selected ? colors.onPrimary : colors.onSurfaceVariant),
        ),
      );
    } else {
      leading = Icon(
        selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
        color: selected ? colors.primary : colors.outline,
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primaryContainer.withValues(alpha: 0.55) : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? colors.primary : colors.outlineVariant, width: selected ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                leading,
                const SizedBox(width: 12),
                Flexible(
                  fit: centered ? FlexFit.loose : FlexFit.tight,
                  child: Text(
                    label,
                    style: context.text.bodyLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TextAnswer extends StatefulWidget {
  const _TextAnswer({
    super.key,
    required this.initial,
    required this.long,
    required this.enabled,
    required this.onChanged,
  });

  final String initial;
  final bool long;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      minLines: widget.long ? 6 : 1,
      maxLines: widget.long ? 14 : 3,
      maxLength: widget.long ? 5000 : 500,
      textInputAction: widget.long ? TextInputAction.newline : TextInputAction.done,
      decoration: InputDecoration(
        hintText: widget.long ? 'اكتب إجابتك بالتفصيل…' : 'اكتب إجابتك…',
        helperText: widget.long ? 'يصحّح المعلّم هذه الإجابة يدوياً.' : null,
      ),
    );
  }
}

class _BlanksAnswer extends StatefulWidget {
  const _BlanksAnswer({
    super.key,
    required this.count,
    required this.initial,
    required this.enabled,
    required this.onChanged,
  });

  final int count;
  final List<String> initial;
  final bool enabled;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_BlanksAnswer> createState() => _BlanksAnswerState();
}

class _BlanksAnswerState extends State<_BlanksAnswer> {
  late final List<TextEditingController> _controllers = [
    for (var i = 0; i < widget.count; i++)
      TextEditingController(text: i < widget.initial.length ? widget.initial[i] : ''),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _controllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: _controllers[i],
              enabled: widget.enabled,
              maxLength: 300,
              textInputAction: i == _controllers.length - 1 ? TextInputAction.done : TextInputAction.next,
              onChanged: (_) => widget.onChanged([for (final c in _controllers) c.text]),
              decoration: InputDecoration(
                counterText: '',
                prefixIcon: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
                  child: Text(
                    _controllers.length == 1 ? 'الفراغ' : 'الفراغ ${i + 1}',
                    style: context.text.labelMedium?.copyWith(color: context.colors.secondary),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(),
                hintText: 'اكتب الكلمة المناسبة',
              ),
            ),
          ),
      ],
    );
  }
}

class _OrderingAnswer extends StatelessWidget {
  const _OrderingAnswer({
    required this.question,
    required this.order,
    required this.confirmed,
    required this.enabled,
    required this.onChanged,
  });

  final Question question;
  final List<int> order;

  /// Whether the student has already arranged (or accepted) the order.
  final bool confirmed;
  final bool enabled;
  final ValueChanged<List<int>> onChanged;

  void _move(int from, int to) {
    if (to < 0 || to >= order.length) return;
    final next = [...order];
    next.insert(to, next.removeAt(from));
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('رتّب العناصر من الأول إلى الأخير بالسحب أو بالأسهم.', style: context.text.bodySmall),
        ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: order.length,
          onReorderItem: _move,
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 4, child: child),
          itemBuilder: (context, i) {
            final option = question.option(order[i]);
            return Padding(
              key: ValueKey(order[i]),
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: confirmed ? colors.primary.withValues(alpha: 0.6) : colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: colors.primaryContainer,
                        child: Text(
                          '${i + 1}',
                          style: context.text.labelMedium?.copyWith(color: colors.onPrimaryContainer),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(option?.content ?? '—', style: context.text.bodyLarge)),
                      IconButton(
                        tooltip: 'تقديم',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                        onPressed: enabled && i > 0 ? () => _move(i, i - 1) : null,
                      ),
                      IconButton(
                        tooltip: 'تأخير',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        onPressed: enabled && i < order.length - 1 ? () => _move(i, i + 1) : null,
                      ),
                      if (enabled)
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(Icons.drag_indicator_rounded, color: colors.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (!confirmed && enabled)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => onChanged([...order]),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('هذا الترتيب صحيح كما هو'),
            ),
          ),
      ],
    );
  }
}

class _MatchingAnswer extends StatelessWidget {
  const _MatchingAnswer({
    required this.question,
    required this.pairs,
    required this.enabled,
    required this.onChanged,
  });

  final Question question;
  final Map<int, String> pairs;
  final bool enabled;
  final ValueChanged<Map<int, String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('اختر لكل عنصر ما يناسبه.', style: context.text.bodySmall),
        ),
        for (final option in question.options)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(
                color: (pairs[option.id] ?? '').isEmpty ? colors.outlineVariant : colors.primary.withValues(alpha: 0.6),
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(option.content, style: context.text.titleSmall),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  // The key makes the field pick up a value restored from the server.
                  key: ValueKey('match-${option.id}-${pairs[option.id] ?? ''}'),
                  initialValue: question.matchTargets.contains(pairs[option.id]) ? pairs[option.id] : null,
                  isExpanded: true,
                  hint: const Text('اختر المقابل'),
                  items: [
                    for (final target in question.matchTargets)
                      DropdownMenuItem(value: target, child: Text(target, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: enabled ? (target) => onChanged({...pairs, option.id: target ?? ''}) : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
