import 'package:flutter/material.dart';
import '../models/word_entry.dart';
import 'pronunciation_button.dart';

class WordCard extends StatelessWidget {
  final WordEntry entry;
  final VoidCallback onTap;
  final Widget? trailing;

  const WordCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final meaning = entry.meaning.trim();
    final nextLine = meaning.indexOf('\n');
    final summary = nextLine == -1
        ? meaning
        : '${meaning.substring(0, nextLine).trimRight()}…';
    final word = Text(
      entry.word,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
    );
    final preview = Text(
      summary,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
        height: 1.3,
      ),
    );

    return LayoutBuilder(builder: (context, constraints) {
      // 字号放大时优先给单词和释义留宽度，行高由内容撑开。
      final wide = constraints.maxWidth >=
          32 * MediaQuery.textScalerOf(context).scale(16);
      return InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: wide ? 52 : 60),
          padding: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.outlineVariant, width: 0.5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(flex: 2, child: word),
                            const SizedBox(width: 16),
                            Expanded(flex: 3, child: preview),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [word, const SizedBox(height: 2), preview],
                        ),
                ),
              ),
              const SizedBox(width: 8),
              MasteryIndicator(mastery: entry.mastery, compact: !wide),
              const SizedBox(width: 4),
              PronunciationButton(word: entry.word, tonal: false),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                    size: 20,
                  ),
            ],
          ),
        ),
      );
    });
  }
}

class MasteryIndicator extends StatelessWidget {
  final int mastery;
  final bool compact;

  const MasteryIndicator({
    super.key,
    required this.mastery,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final value = mastery.clamp(0, 5);
    final score = Text(
      '$value/5',
      semanticsLabel: '掌握程度 $value/5',
      style: theme.textTheme.labelMedium?.copyWith(
        color: value == 5 ? colors.primary : colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
    if (compact) return score;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < 5; index++)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              color: index < value ? colors.primary : colors.outlineVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 4),
        score,
      ],
    );
  }
}
