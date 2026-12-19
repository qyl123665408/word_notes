import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/word_entry.dart';
import '../providers/word_provider.dart';
import 'edit_page.dart';
import '../widgets/card_picker.dart';
import '../widgets/pronunciation_button.dart';
import 'ai_chat_page.dart';

class DetailPage extends StatelessWidget {
  final WordEntry entry;
  const DetailPage({super.key, required this.entry});

  WordEntry _currentEntry(BuildContext context) {
    final entries = context.read<WordProvider>().allEntries;
    for (final item in entries) {
      if (item.id == entry.id) return item;
    }
    return entry;
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final current = _currentEntry(context);
    final id = current.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除词条'),
        content: Text('确定要删除「${current.word}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<WordProvider>().remove(id);
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('删除失败，请重试')),
        );
      }
    }
  }

  Future<void> _manageCards(BuildContext context, WordEntry current) async {
    final vm = context.read<WordProvider>();
    final id = current.id!;
    final selected = await chooseCards(
      context,
      cards: vm.cards,
      selected: vm.cardsForWord(id).map((card) => card.id!).toSet(),
    );
    if (selected == null || !context.mounted) return;
    try {
      await vm.setCardsForWord(id, selected);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('卡片更新失败，请重试')),
        );
      }
    }
  }

  String _createdDate(WordEntry entry) {
    final date = DateTime.tryParse(entry.createdAt);
    if (date == null) return entry.createdAt;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final current = context.select<WordProvider, WordEntry>(
      (vm) => vm.allEntries.firstWhere(
        (item) => item.id == entry.id,
        orElse: () => entry,
      ),
    );
    final id = current.id;
    final memberships = context.select<WordProvider, List<String>>(
      (vm) => id == null
          ? const []
          : vm.cardsForWord(id).map((card) => card.name).toList(),
    );
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final colors = theme.colorScheme;
    final metadata = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('词条详情'),
        ),
        actions: [
          IconButton(
            tooltip: '问 AI',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AiChatPage(word: current),
              ),
            ),
          ),
          IconButton(
            tooltip: '编辑',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EditPage(entry: current)),
            ),
          ),
          IconButton(
            tooltip: '删除',
            icon: const Icon(Icons.delete_outline),
            onPressed: id == null ? null : () => _confirmDelete(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          wide ? 24 : 16,
          10,
          wide ? 24 : 16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(wide ? 26 : 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: SelectionArea(
                                child: Text(
                                  current.word,
                                  style:
                                      theme.textTheme.headlineLarge?.copyWith(
                                    fontFamily: 'serif',
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: wide ? 40 : 32,
                                    height: 1.25,
                                    letterSpacing: -.6,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            PronunciationButton(word: current.word),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (current.type.isNotEmpty)
                              _Label(text: current.type),
                            Text('掌握程度 ${current.mastery}/5', style: metadata),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 20),
                        _EntrySection(title: '意思', text: current.meaning),
                        if (current.example.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: colors.primary.withOpacity(.07),
                            ),
                            child: _EntrySection(
                                title: '例句',
                                text: current.example,
                                icon: Icons.format_quote_rounded),
                          ),
                        ],
                        if (current.note.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _EntrySection(
                              title: '备注',
                              text: current.note,
                              icon: Icons.edit_note_rounded,
                              color: colors.tertiary),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: wide ? 26 : 18, vertical: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (current.tag.isNotEmpty) ...[
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('分类标签', style: metadata),
                              Text(current.tag,
                                  style: theme.textTheme.bodyLarge),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 6),
                        ],
                        SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 12,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('所属卡片', style: metadata),
                                TextButton.icon(
                                  onPressed: id == null
                                      ? null
                                      : () => _manageCards(context, current),
                                  style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero),
                                  icon: const Icon(Icons.playlist_add_rounded,
                                      size: 19),
                                  label: const Text('管理所属卡片'),
                                ),
                              ],
                            )),
                        const SizedBox(height: 4),
                        if (memberships.isEmpty)
                          const Text('仅存总词库')
                        else
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final name in memberships)
                              _Label(text: name, card: true),
                          ]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text('创建于 ${_createdDate(current)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  final bool card;

  const _Label({required this.text, this.card = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: card ? 7 : 4),
      decoration: BoxDecoration(
        color: card ? colors.surfaceContainer : colors.primaryContainer,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (card) ...[
            Icon(Icons.style_outlined, color: colors.primary, size: 16),
            const SizedBox(width: 6),
          ],
          Flexible(
              child: Text(text,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: card ? colors.onSurface : colors.onPrimaryContainer,
                  ))),
        ],
      ),
    );
  }
}

class _EntrySection extends StatelessWidget {
  final String title;
  final String text;
  final IconData? icon;
  final Color? color;

  const _EntrySection(
      {required this.title, required this.text, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: accent),
            const SizedBox(width: 5),
          ],
          Text(title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              )),
        ]),
        const SizedBox(height: 6),
        SelectionArea(
            child: Text(text,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: icon == null ? 18 : 16,
                  height: 1.6,
                ))),
      ],
    );
  }
}
