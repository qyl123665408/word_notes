import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';

/// 复习卡片页：一次显示一张，点卡片翻面看意思。
/// 底部两个按钮调整掌握程度：
/// - 「再学一遍」降低掌握度，该词会留在队首继续复习；
/// - 「记住了」提高掌握度，到 5 级后移出复习队列，自动进入下一个。
/// 始终展示「最该复习」的词（掌握度最低），不依赖翻页索引，
/// 因此不会出现越界或跳词。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  bool _showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final all = vm.allEntries;
    // 待复习队列：掌握程度 < 5 的词条，按掌握程度从低到高
    final queue = all.where((e) => e.mastery < 5).toList()
      ..sort((a, b) => a.mastery.compareTo(b.mastery));
    final mastered = all.length - queue.length;
    final overallProgress = all.isEmpty ? 0.0 : mastered / all.length;

    if (queue.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('复习卡片')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_outline, size: 72,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              const Text('全部掌握啦！', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 8),
              const Text('没有待复习的词条'),
            ],
          ),
        ),
      );
    }

    final current = queue.first;
    final known = current.mastery >= 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('复习卡片'),
        actions: [
          Center(
            child: Text('待复习 ${queue.length}',
                style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            LinearProgressIndicator(
              value: overallProgress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            const SizedBox(height: 6),
            Text('已掌握 $mastered / ${all.length}',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 24),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _showAnswer = !_showAnswer),
                child: Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            current.word,
                            style: Theme.of(context).textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          if (_showAnswer) ...[
                            const Divider(),
                            const SizedBox(height: 12),
                            Text(
                              current.meaning,
                              style: Theme.of(context).textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            if (current.example.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                current.example,
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ] else
                            const Text('点卡片看意思',
                                style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final next = (current.mastery - 1).clamp(0, 5);
                      await vm.updateMastery(current.id!, next);
                      setState(() => _showAnswer = false);
                    },
                    icon: const Icon(Icons.replay),
                    label: const Text('再学一遍'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final next = (current.mastery + 1).clamp(0, 5);
                      await vm.updateMastery(current.id!, next);
                      setState(() => _showAnswer = false);
                    },
                    icon: const Icon(Icons.check),
                    label: Text(known ? '已掌握' : '记住了'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
