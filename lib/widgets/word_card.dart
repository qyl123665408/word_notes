import 'package:flutter/material.dart';
import '../models/word_entry.dart';
import 'pronunciation_button.dart';

class WordCard extends StatelessWidget {
  final WordEntry entry;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool first;
  final bool last;

  const WordCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.trailing,
    this.first = true,
    this.last = true,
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
        letterSpacing: -.15,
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
      const corner = Radius.circular(18);
      final radius = BorderRadius.vertical(
          top: first ? corner : Radius.zero,
          bottom: last ? corner : Radius.zero);
      return Material(
        color: colors.surfaceContainerLow,
        borderRadius: radius,
        child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: BoxConstraints(minHeight: wide ? 50 : 60),
              padding: EdgeInsets.only(
                  left: wide ? 16 : 14, right: trailing == null ? 10 : 4),
              decoration: last
                  ? null
                  : BoxDecoration(
                      border: Border(
                          bottom: BorderSide(
                              color: colors.outlineVariant, width: .6))),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: wide
                          ? Row(
                              children: [
                                Expanded(flex: 2, child: word),
                                const SizedBox(width: 12),
                                Expanded(flex: 3, child: preview),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                word,
                                const SizedBox(height: 2),
                                preview
                              ],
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
                        color: colors.outline.withOpacity(.75),
                        size: 17,
                      ),
                ],
              ),
            )),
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
    final tone = value == 5
        ? colors.primary
        : value > 0 && value <= 2
            ? colors.tertiary
            : colors.onSurfaceVariant;
    final score = Text(
      '$value/5',
      semanticsLabel: '掌握程度 $value/5',
      style: theme.textTheme.labelMedium?.copyWith(
        color: tone,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
      ),
    );
    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: tone.withOpacity(.08),
            borderRadius: BorderRadius.circular(8)),
        child: score,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < 5; index++)
          Container(
            width: 7,
            height: 5,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              color: index < value
                  ? (value <= 2 ? colors.tertiary : colors.primary)
                  : colors.outlineVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 4),
        score,
      ],
    );
  }
}
