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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<WordProvider>();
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
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ReviewPage()),
                ),
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('开始复习卡片'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: vm.search,
              decoration: InputDecoration(
                hintText: '搜索单词、意思或备注…',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterChip(
                  label: const Text('全部'),
                  selected: vm.selectedTag == null,
                  onSelected: (_) => vm.filterTag(null),
                ),
                const SizedBox(width: 8),
                for (final t in vm.tags)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(t),
                      selected: vm.selectedTag == t,
                      onSelected: (_) =>
                          vm.filterTag(vm.selectedTag == t ? null : t),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: vm.loading
                ? const Center(child: CircularProgressIndicator())
                : vm.entries.isEmpty
                    ? const Center(child: Text('还没有词条，点右下角 ＋ 添加一个吧'))
                    : ListView.builder(
                        itemCount: vm.entries.length,
                        itemBuilder: (_, i) {
                          final e = vm.entries[i];
                          return WordCard(
                            entry: e,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetailPage(entry: e),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const EditPage()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
