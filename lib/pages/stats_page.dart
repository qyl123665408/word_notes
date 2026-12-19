import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';
import '../notebook_theme.dart';

/// 学习统计页：总词条数、平均掌握度、掌握程度分布、标签/类型分布。
/// 用纯 Flutter 绘制条形，不引入图表库，保持 App 体积和依赖最小。
class StatsPage extends StatelessWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final list = vm.allEntries;
    final total = list.length;
    final mastered = list.where((e) => e.mastery >= 5).length;
    final avg =
        total == 0 ? 0.0 : list.fold<int>(0, (s, e) => s + e.mastery) / total;
    final inset = notebookInset(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // 掌握程度 0~5 各档数量
    final masteryCounts = List<int>.filled(6, 0);
    for (final e in list) {
      masteryCounts[e.mastery.clamp(0, 5)]++;
    }
    // 按标签 / 类型统计
    final tagCounts = <String, int>{};
    final typeCounts = <String, int>{};
    for (final e in list) {
      final t = e.tag.isEmpty ? '未分类' : e.tag;
      tagCounts[t] = (tagCounts[t] ?? 0) + 1;
      typeCounts[e.type] = (typeCounts[e.type] ?? 0) + 1;
    }

    final sortedTags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedTypes = typeCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(title: const Text('学习统计')),
      body: total == 0
          ? Center(
              child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Icon(
                      Icons.insights_rounded,
                      size: 44,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '还没有学习数据',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '添加词条并开始复习后，这里会展示你的学习进度',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ))
          : ListView(
              padding: EdgeInsets.fromLTRB(
                  inset, 8, inset, 20 + MediaQuery.paddingOf(context).bottom),
              children: [
                _Overview(total: total, mastered: mastered, average: avg),
                const SizedBox(height: 16),
                _DistributionCard(
                  title: '掌握程度分布',
                  subtitle: '从生疏到熟练',
                  children: [
                    for (int i = 0; i <= 5; i++)
                      _BarRow(
                        label: '$i 级',
                        value: masteryCounts[i],
                        max: total,
                        color: i == 0
                            ? colors.outline
                            : i <= 2
                                ? colors.tertiary
                                : colors.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _DistributionCard(
                  title: '类型分布',
                  subtitle: '按词条类型统计',
                  children: [
                    for (final e in sortedTypes)
                      _BarRow(
                        label: e.key,
                        value: e.value,
                        max: total,
                        color: colors.secondary,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _DistributionCard(
                  title: '标签分布',
                  subtitle: '按分类标签统计',
                  children: [
                    for (final e in sortedTags)
                      _BarRow(
                        label: e.key,
                        value: e.value,
                        max: total,
                        color: colors.primary,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _Overview extends StatelessWidget {
  final int total;
  final int mastered;
  final double average;
  const _Overview(
      {required this.total, required this.mastered, required this.average});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final scale = MediaQuery.textScalerOf(context);
    final progress = mastered / total;
    final ring = SizedBox.square(
      dimension: 104,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
              child: CircularProgressIndicator(
            value: progress,
            strokeCap: StrokeCap.round,
            strokeWidth: 9,
            backgroundColor: colors.primary.withOpacity(.12),
          )),
          Padding(
            padding: const EdgeInsets.all(10),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${(100 * progress).round()}%',
                        style: theme.headlineSmall?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        )),
                    Text('已掌握',
                        style: theme.labelMedium
                            ?.copyWith(color: colors.onPrimaryContainer)),
                  ],
                )),
          ),
        ],
      ),
    );
    final figures = Column(
      children: [
        for (final item in [
          ('总词条', '$total'),
          ('已掌握', '$mastered'),
          ('待复习', '${total - mastered}'),
          ('平均掌握度', average.toStringAsFixed(1)),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                    child: Text(item.$1,
                        style: theme.bodyMedium
                            ?.copyWith(color: colors.onPrimaryContainer))),
                Text(item.$2,
                    style: theme.titleMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(22)),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 128 + scale.scale(128)) {
          return Column(children: [ring, const SizedBox(height: 16), figures]);
        }
        return Row(children: [
          ring,
          SizedBox(width: box.maxWidth >= 460 ? 48 : 24),
          Expanded(child: figures)
        ]);
      }),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _DistributionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final Color color;

  const _BarRow({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = max == 0 ? 0.0 : value / max;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(64).clamp(64, 116),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 10,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$value',
            textAlign: TextAlign.right,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
