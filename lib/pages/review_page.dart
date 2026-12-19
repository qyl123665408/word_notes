import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import '../widgets/word_card.dart';
import '../widgets/pronunciation_button.dart';
import '../widgets/lake_scene.dart';
import '../notebook_theme.dart';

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
        body: Center(
            child: SingleChildScrollView(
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
        )),
      );
    }

    final current = queue.first;
    final currentId = current.id!;
    final currentMastery = current.mastery;
    final known = currentMastery >= 3;
    final inset = notebookInset(context);
    final size = MediaQuery.sizeOf(context);
    final short = size.height < 450;
    final compactActions =
        size.width < MediaQuery.textScalerOf(context).scale(15) * 16;

    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(fit: BoxFit.scaleDown, child: Text('复习卡片')),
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
      body: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                inset, short ? 0 : 8, inset, short ? 4 : 16),
            child: Column(
              children: [
                if (!short)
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
                SizedBox(height: short ? 8 : 16),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _saving
                        ? null
                        : () => setState(() => _showAnswer = !_showAnswer),
                    child: _ReviewCard(
                        current: current,
                        showAnswer: _showAnswer,
                        cardId: widget.cardId),
                  ),
                ),
                SizedBox(height: short ? 8 : 16),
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
                        icon: compactActions
                            ? null
                            : const Icon(Icons.replay_rounded),
                        label: const FittedBox(
                            fit: BoxFit.scaleDown, child: Text('再学一遍')),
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
                        icon: compactActions
                            ? null
                            : const Icon(Icons.check_rounded),
                        label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(known ? '已掌握' : '记住了')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(
      {required this.current, required this.showAnswer, required this.cardId});

  final WordEntry current;
  final bool showAnswer;
  final int? cardId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: LayoutBuilder(builder: (context, box) {
        final landscape = box.maxHeight < 380;
        final footer =
            landscape ? 0.0 : (box.maxHeight * .23).clamp(76.0, 152.0);
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(current.id),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: box.maxHeight - footer),
                  child: Padding(
                    padding: EdgeInsets.all(landscape ? 12 : 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: colors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  current.type.isEmpty ? '词条' : current.type,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.onSecondaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            MasteryIndicator(mastery: current.mastery),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              vertical: landscape ? 12 : 28),
                          child: _prompt(context, box.maxWidth >= 480),
                        ),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (footer > 0)
              SizedBox(
                height: footer,
                width: double.infinity,
                child: LakeScene(
                  coverIndex: cardId == null ? 0 : cardId! - 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colors.surfaceContainerLow,
                          colors.surfaceContainerLow.withOpacity(0)
                        ],
                        stops: const [0, .65],
                      ),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _prompt(BuildContext context, bool wide) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Text(
          current.word,
          textAlign: TextAlign.center,
          style: theme.textTheme.displaySmall?.copyWith(
            fontFamily: 'serif',
            color: colors.onSurface,
            fontSize: wide ? 44 : 34,
            fontWeight: FontWeight.w700,
            height: 1.22,
          ),
        ),
        const SizedBox(height: 10),
        PronunciationButton(word: current.word),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: showAnswer
              ? Column(
                  key: const ValueKey('answer'),
                  children: [
                    Container(
                      width: 36,
                      height: 3,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      current.meaning,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    if (current.example.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        current.example,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ],
                )
              : Wrap(
                  key: const ValueKey('hint'),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    Icon(Icons.touch_app_outlined,
                        size: 18, color: colors.onSurfaceVariant),
                    Text('点卡片看意思',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        )),
                  ],
                ),
        ),
      ],
    );
  }
}
