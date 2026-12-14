import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';

/// 复习卡片页：一次显示一张，点卡片翻面看意思，
/// 底部两个按钮调整掌握程度，掌握到 5 的词条不再出现在待复习队列。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  int _index = 0;
  bool _showAnswer = false;

  void _next() {
    setState(() {
      _showAnswer = false;
      if (_index < _queue.length - 1) {
        _index++;
      }
    });
  }

  void _prev() {
    setState(() {
      _showAnswer = false;
      if (_index > 0) _index--;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    // 待复习队列：掌握程度 < 5 的词条，按掌握程度从低到高
    final queue = vm.allEntries.where((e) => e.mastery < 5).toList()
      ..sort((a, b) => a.mastery.compareTo(b.mastery));

    if (queue.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('复习卡片')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_outline, size: 72),
              SizedBox(height: 16),
              Text('全部掌握啦！', style: TextStyle(fontSize: 20)),
              SizedBox(height: 8),
              Text('没有待复习的词条'),
            ],
          ),
        ),
      );
    }

    // 删除或掌握后队列变短，索引越界时夹回合法范围
    if (_index >= queue.length) _index = queue.length - 1;
    final current = queue[_index];
    final known = current.mastery >= 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('复习卡片'),
        actions: [
          Center(child: Text('${_index + 1}/${queue.length}', style: const TextStyle(fontSize: 14))),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_index + 1) / queue.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _showAnswer = !_showAnswer),
                child: Card(
                  color: Theme.of(context).cardColor,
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
                            const Text('点卡片看意思', style: TextStyle(color: Colors.grey)),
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
                    onPressed: _index == 0 ? null : _prev,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('上一张'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final nextMastery = (current.mastery - 1).clamp(0, 5);
                      await vm.updateMastery(current.id!, nextMastery);
                      _next();
                    },
                    icon: const Icon(Icons.replay),
                    label: const Text('再学一遍'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final nextMastery = (current.mastery + 1).clamp(0, 5);
                      await vm.updateMastery(current.id!, nextMastery);
                      if (nextMastery >= 5 && _index >= queue.length - 2) {
                        setState(() => _showAnswer = false);
                      } else {
                        _next();
                      }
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
