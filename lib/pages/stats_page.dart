import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';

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
          ? const Center(child: Text('还没有词条，先去添加一些吧'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(child: _StatCard(label: '总词条', value: '$total')),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _StatCard(label: '已掌握', value: '$mastered')),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        label: '平均掌握度',
                        value: avg.toStringAsFixed(1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const _SectionTitle('掌握程度分布'),
                for (int i = 0; i <= 5; i++)
                  _BarRow(
                    label: '$i 级',
                    value: masteryCounts[i],
                    max: total,
                    color: i == 5 ? Colors.green : Colors.teal,
                  ),
                const SizedBox(height: 24),
                const _SectionTitle('类型分布'),
                for (final e in sortedTypes)
                  _BarRow(
                      label: e.key,
                      value: e.value,
                      max: total,
                      color: Colors.blue),
                const SizedBox(height: 24),
                const _SectionTitle('标签分布'),
                for (final e in sortedTags)
                  _BarRow(
                      label: e.key,
                      value: e.value,
                      max: total,
                      color: Colors.orange),
                const SizedBox(height: 32),
              ],
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        child: Column(
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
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
    final ratio = max == 0 ? 0.0 : value / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
              width: 64, child: Text(label, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 14,
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
              width: 28, child: Text('$value', textAlign: TextAlign.right)),
        ],
      ),
    );
  }
}
