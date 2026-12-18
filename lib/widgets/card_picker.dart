import 'package:flutter/material.dart';

import '../models/study_card.dart';
import '../models/word_entry.dart';

/// 在临时集合里勾选。取消、点遮罩或返回都不会改动原来的归属。
Future<Set<int>?> chooseCards(
  BuildContext context, {
  required List<StudyCard> cards,
  required Set<int> selected,
  Set<int> retained = const {},
}) =>
    showDialog<Set<int>>(
      context: context,
      builder: (_) => _Picker(
        title: retained.isEmpty ? '所属卡片' : '同时加入卡片',
        hint: '搜索卡片',
        selected: selected,
        retained: retained,
        choices: [
          for (final card in cards)
            _Choice(
                card.id!,
                card.name,
                retained.contains(card.id)
                    ? '已加入，保留原有归属'
                    : card.isDefault
                        ? '默认卡片'
                        : ''),
        ],
      ),
    );

Future<Set<int>?> chooseExistingWords(
  BuildContext context,
  List<WordEntry> entries,
) =>
    showDialog<Set<int>>(
      context: context,
      builder: (_) => _Picker(
        title: '从总词库添加',
        hint: '搜索单词、意思或备注',
        addingWords: true,
        choices: [
          for (final entry in entries)
            _Choice(entry.id!, entry.word, entry.meaning, entry.note),
        ],
      ),
    );

class _Choice {
  _Choice(this.id, this.title, this.subtitle, [String note = ''])
      : searchText = normalizeWordKey('$title\n$subtitle\n$note');

  final int id;
  final String title;
  final String subtitle;
  final String searchText;
}

class _Picker extends StatefulWidget {
  const _Picker({
    required this.title,
    required this.hint,
    required this.choices,
    this.selected = const {},
    this.retained = const {},
    this.addingWords = false,
  });

  final String title;
  final String hint;
  final List<_Choice> choices;
  final Set<int> selected;
  final Set<int> retained;
  final bool addingWords;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late final _selected = widget.selected.toSet();
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  int get _count => widget.retained.isEmpty
      ? _selected.length
      : _selected.difference(widget.retained).length;

  String get _summary {
    if (widget.retained.isNotEmpty) {
      return _count == 0 ? '保留原有卡片' : '新增 $_count 张';
    }
    if (!widget.addingWords && _count == 0) return '仅存总词库';
    return '已选 $_count';
  }

  Widget _confirmButton({bool inline = false}) {
    final canSave = !widget.addingWords || _selected.isNotEmpty;
    final label = widget.addingWords ? '添加' : '确定';
    return FilledButton(
      onPressed: canSave ? () => Navigator.pop(context, _selected) : null,
      child: Text(inline ? '$label ($_count)' : label),
    );
  }

  Widget _searchBar(bool inline) => Padding(
        key: const ValueKey('search'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (value) =>
                    setState(() => _query = normalizeWordKey(value)),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.hint,
                  prefixIcon: inline ? null : const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清空搜索',
                          onPressed: () => setState(() {
                            _search.clear();
                            _query = '';
                          }),
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            if (inline) ...[
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: '取消',
                icon: const Icon(Icons.close_rounded),
              ),
              _confirmButton(inline: true),
            ],
          ],
        ),
      );

  Widget _choice(_Choice item) {
    final retained = widget.retained.contains(item.id);
    return CheckboxListTile(
      key: ValueKey(item.id),
      value: retained || _selected.contains(item.id),
      title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: item.subtitle.isEmpty
          ? null
          : Text(item.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onChanged: retained
          ? null
          : (checked) => setState(() {
                if (checked == true) {
                  _selected.add(item.id);
                } else {
                  _selected.remove(item.id);
                }
              }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _query.isEmpty
        ? widget.choices
        : widget.choices
            .where((item) => item.searchText.contains(_query))
            .toList();
    final showSearch = widget.addingWords || widget.choices.length > 6;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 540),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxHeight < 325;
          // 横屏键盘打开和收起的过程中，让操作按钮与搜索框共用一行。
          final inline = showSearch && constraints.maxHeight < 195;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!compact)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Text(widget.title, style: theme.textTheme.titleLarge),
                ),
              if (showSearch) _searchBar(inline),
              Flexible(
                child: items.isEmpty
                    ? const SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: Text('没有匹配结果', textAlign: TextAlign.center),
                      )
                    : ListView.builder(
                        key: ValueKey(_query),
                        shrinkWrap: true,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: items.length,
                        itemBuilder: (_, index) => _choice(items[index]),
                      ),
              ),
              if (!inline) ...[
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: 16, vertical: compact ? 2 : 12),
                  child: Row(
                    children: [
                      Expanded(
                          child:
                              Text(_summary, style: theme.textTheme.bodySmall)),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 4),
                      _confirmButton(),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }
}
