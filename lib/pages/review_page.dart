import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import '../widgets/word_card.dart';
import '../widgets/pronunciation_button.dart';

/// 复习卡片页。每轮队列独立维护，即使掌握度为 0，点击「再学一遍」
/// 也会把当前词移到队尾，避免反复停留在同一个词上。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, this.cardId});

  final int? cardId;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  bool _showAnswer = false;
  bool _saving = false;
  List<int>? _queueIds;

  List<WordEntry> _scopeEntries(WordProvider vm) {
    final cardId = widget.cardId;
    return cardId == null ? vm.allEntries : vm.entriesForCard(cardId);
  }

  List<int> _pendingIds(WordProvider vm) {
    final pending = _scopeEntries(vm)
        .where((entry) => entry.mastery < 5)
        .toList()
      ..sort((a, b) {
        final byMastery = a.mastery.compareTo(b.mastery);
        return byMastery != 0 ? byMastery : b.updatedAt.compareTo(a.updatedAt);
      });
    return pending.map((entry) => entry.id!).toList();
  }

  List<WordEntry> _resolveQueue(WordProvider vm) {
    final scope = _scopeEntries(vm);
    final byId = {for (final entry in scope) entry.id!: entry};
    final queue = (_queueIds ?? _pendingIds(vm))
        .where(byId.containsKey)
        .map((id) => byId[id]!)
        .where((entry) => entry.mastery < 5)
        .toList();

    // 词条可能在页面打开期间被新增或删除，过期队列回退到当前待复习列表。
    if (queue.isEmpty && scope.any((entry) => entry.mastery < 5)) {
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
    final all = _scopeEntries(vm);
    final queue = _resolveQueue(vm);
    final mastered = all.where((entry) => entry.mastery >= 5).length;
    final overallProgress = all.isEmpty ? 0.0 : mastered / all.length;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (queue.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('复习卡片')),
        body: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Icon(
                  all.isEmpty
                      ? Icons.menu_book_outlined
                      : Icons.check_circle_outline,
                  size: 48,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                all.isEmpty
                    ? (widget.cardId == null ? '词本还是空的' : '这张卡片还没有词条')
                    : '全部掌握啦！',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                all.isEmpty
                    ? (widget.cardId == null ? '先添加一些词条再来复习' : '先向这张卡片添加词条吧')
                    : '没有待复习的词条',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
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
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '待复习 ${queue.length}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  '整体掌握进度',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  '$mastered / ${all.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: overallProgress,
                minHeight: 6,
                backgroundColor: colors.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _saving
                    ? null
                    : () => setState(() => _showAnswer = !_showAnswer),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.secondaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                current.type.isEmpty ? '词条' : current.type,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Spacer(),
                            MasteryIndicator(mastery: current.mastery),
                          ],
                        ),
                        const SizedBox(height: 36),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                current.word,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PronunciationButton(word: current.word),
                          ],
                        ),
                        const SizedBox(height: 28),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: _showAnswer
                              ? Column(
                                  key: const ValueKey('answer'),
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      current.meaning,
                                      textAlign: TextAlign.center,
                                      style:
                                          theme.textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                      ),
                                    ),
                                    if (current.example.isNotEmpty) ...[
                                      const SizedBox(height: 18),
                                      Text(
                                        current.example,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                )
                              : Row(
                                  key: const ValueKey('hint'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.touch_app_outlined,
                                      size: 18,
                                      color: colors.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '点卡片看意思',
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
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
                    icon: const Icon(Icons.replay_rounded),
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
                    icon: const Icon(Icons.check_rounded),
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
