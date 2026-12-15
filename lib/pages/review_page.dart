import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';

/// 复习卡片页。每轮队列独立维护，即使掌握度为 0，点击「再学一遍」
/// 也会把当前词移到队尾，避免反复停留在同一个词上。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  bool _showAnswer = false;
  bool _saving = false;
  List<int>? _queueIds;

  List<int> _pendingIds(WordProvider vm) {
    final pending = vm.allEntries.where((entry) => entry.mastery < 5).toList()
      ..sort((a, b) {
        final byMastery = a.mastery.compareTo(b.mastery);
        return byMastery != 0 ? byMastery : b.updatedAt.compareTo(a.updatedAt);
      });
    return pending.map((entry) => entry.id!).toList();
  }

  List<WordEntry> _resolveQueue(WordProvider vm) {
    final byId = {for (final entry in vm.allEntries) entry.id!: entry};
    final queue = (_queueIds ?? _pendingIds(vm))
        .where(byId.containsKey)
        .map((id) => byId[id]!)
        .where((entry) => entry.mastery < 5)
        .toList();

    // 词条可能在页面打开期间被新增或删除，过期队列回退到当前待复习列表。
    if (queue.isEmpty && vm.allEntries.any((entry) => entry.mastery < 5)) {
      return _pendingIds(vm).map((id) => byId[id]!).toList();
    }
    return queue;
  }

  Future<void> _grade(WordProvider vm, int id, int mastery) async {
    if (_saving) return;
    final queue = _resolveQueue(vm);
    final nextIds = queue
        .map((entry) => entry.id!)
        .where((entryId) => entryId != id)
        .toList();
    if (mastery < 5) nextIds.add(id);

    setState(() => _saving = true);
    try {
      await vm.updateMastery(id, mastery);
      if (!mounted) return;
      setState(() {
        _queueIds = nextIds;
        _showAnswer = false;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('更新失败，请重试')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final all = vm.allEntries;
    final queue = _resolveQueue(vm);
    final mastered = all.where((entry) => entry.mastery >= 5).length;
    final overallProgress = all.isEmpty ? 0.0 : mastered / all.length;

    if (queue.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('复习卡片')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                all.isEmpty
                    ? Icons.menu_book_outlined
                    : Icons.check_circle_outline,
                size: 72,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                all.isEmpty ? '词本还是空的' : '全部掌握啦！',
                style: const TextStyle(fontSize: 20),
              ),
              const SizedBox(height: 8),
              Text(all.isEmpty ? '先添加一些词条再来复习' : '没有待复习的词条'),
            ],
          ),
        ),
      );
    }

    final current = queue.first;
    final currentId = current.id!;
    final currentMastery = current.mastery;
    final known = currentMastery >= 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('复习卡片'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('待复习 ${queue.length}'),
            ),
          ),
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
            Text('已掌握 $mastered / ${all.length}'),
            const SizedBox(height: 24),
            Expanded(
              child: GestureDetector(
                onTap: _saving
                    ? null
                    : () => setState(() => _showAnswer = !_showAnswer),
                child: Card(
                  elevation: 3,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SingleChildScrollView(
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _grade(
                              vm,
                              currentId,
                              (currentMastery - 1).clamp(0, 5),
                            ),
                    icon: const Icon(Icons.replay),
                    label: const Text('再学一遍'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _grade(
                              vm,
                              currentId,
                              (currentMastery + 1).clamp(0, 5),
                            ),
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
