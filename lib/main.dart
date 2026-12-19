import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/database_helper.dart';
import 'data/local_repository.dart';
import 'providers/word_provider.dart';
import 'pages/home_page.dart';
import 'notebook_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WordNotesApp());
}

class WordNotesApp extends StatelessWidget {
  const WordNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // 数据层在这里组装：V2 接云同步时，只需把这个 repo 换成云实现
      create: (_) {
        final repo = LocalRepository(DatabaseHelper.instance);
        return WordProvider(repo, repo)..load();
      },
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: '我的词本',
        theme: notebookTheme(Brightness.light),
        darkTheme: notebookTheme(Brightness.dark),
        home: const HomePage(),
      ),
    );
  }
}
