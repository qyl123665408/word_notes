import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/word_provider.dart';
import '../widgets/word_card.dart';
import 'edit_page.dart';
import 'detail_page.dart';
import 'review_page.dart';
import 'stats_page.dart';
import 'browser_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
    final entries = vm.entries;
    final hasEntries = vm.allEntries.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的词本'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '翻译设置',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.public),
            tooltip: '网页取词',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BrowserPage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: '学习统计',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StatsPage()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: hasEntries && !vm.loading
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ReviewPage()),
                        )
                    : null,
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('开始复习卡片'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: vm.search,
              decoration: InputDecoration(
                hintText: '搜索单词、意思或备注…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: vm.keyword.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          vm.search('');
                        },
                      ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: vm.tags.length + 1,
              itemBuilder: (_, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('全部'),
                      selected: vm.selectedTag == null,
                      onSelected: (_) => vm.filterTag(null),
                    ),
                  );
                }
                final tag = vm.tags[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(tag),
                    selected: vm.selectedTag == tag,
                    onSelected: (_) => vm.filterTag(
                      vm.selectedTag == tag ? null : tag,
                    ),
                  ),
                );
              },
            ),
          ),
          if (vm.error != null)
            MaterialBanner(
              content: Text(vm.error!),
              leading: const Icon(Icons.error_outline),
              actions: [
                TextButton(
                  onPressed: vm.clearError,
                  child: const Text('关闭'),
                ),
                TextButton(
                  onPressed: vm.load,
                  child: const Text('重试'),
                ),
              ],
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: vm.load,
              child: vm.loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: entries.isEmpty ? 1 : entries.length,
                      itemBuilder: (_, index) {
                        if (entries.isNotEmpty) {
                          final entry = entries[index];
                          return WordCard(
                            key: ValueKey('word-${entry.id}'),
                            entry: entry,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailPage(entry: entry),
                              ),
                            ),
                          );
                        }
                        return SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.55,
                          child: Center(
                            child: Text(
                              hasEntries
                                  ? '没有匹配的词条，试试其他关键词或标签'
                                  : '还没有词条，点右下角 ＋ 添加一个吧',
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: '添加词条',
        onPressed: vm.loading
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditPage()),
                ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
