import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:word_notes/data/ai_chat_service.dart';
import 'package:word_notes/models/chat_message.dart';
import 'package:word_notes/models/word_entry.dart';
import 'package:word_notes/pages/ai_chat_page.dart';

class FakeAiChatService extends AiChatService {
  @override
  Future<String> reply(
    List<ChatMessage> messages, {
    WordEntry? contextWord,
  }) async {
    return 'TCP（Transmission Control Protocol）是传输控制协议。';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('快捷问题发送后展示 AI 回答', (tester) async {
    SharedPreferences.setMockInitialValues({'deepseek_api_key': 'test-key'});
    const word = WordEntry(
      word: 'TCP',
      meaning: '传输控制协议',
      createdAt: '2026-12-01T00:00:00.000',
      updatedAt: '2026-12-01T00:00:00.000',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AiChatPage(word: word, service: FakeAiChatService()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('当前词条：TCP'), findsOneWidget);

    await tester.tap(find.text('解释这个单词'));
    await tester.pumpAndSettle();

    expect(find.text('解释这个单词'), findsOneWidget);
    expect(
      find.text('TCP（Transmission Control Protocol）是传输控制协议。'),
      findsOneWidget,
    );
  });
}
