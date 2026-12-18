import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:word_notes/data/ai_chat_service.dart';
import 'package:word_notes/models/chat_message.dart';
import 'package:word_notes/models/word_entry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'deepseek_api_key': 'test-key'});
  });

  test('请求携带多轮消息和当前单词上下文', () async {
    late http.Request captured;
    final service = AiChatService(
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'TCP 是传输控制协议。'}
              }
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    const word = WordEntry(
      word: 'TCP',
      meaning: '传输控制协议',
      createdAt: '2026-12-01T00:00:00.000',
      updatedAt: '2026-12-01T00:00:00.000',
    );

    final answer = await service.reply(
      const [
        ChatMessage(role: 'user', content: '它做什么？'),
        ChatMessage(role: 'assistant', content: '保证可靠传输。'),
        ChatMessage(role: 'user', content: '给我例句'),
      ],
      contextWord: word,
    );

    expect(answer, 'TCP 是传输控制协议。');
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    final messages = body['messages'] as List<dynamic>;
    expect(messages, hasLength(4));
    expect(
        (messages.first as Map<String, dynamic>)['content'], contains('TCP'));
    expect((messages.last as Map<String, dynamic>)['content'], '给我例句');
    expect(captured.headers['Authorization'], 'Bearer test-key');
  });

  test('未配置密钥时给出明确提示且不发送请求', () async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    final service = AiChatService(client: MockClient((request) async {
      calls++;
      return http.Response('{}', 200);
    }));

    await expectLater(
      service.reply(const [ChatMessage(role: 'user', content: '你好')]),
      throwsA(isA<AiChatException>()),
    );
    expect(calls, 0);
  });

  test('401、402、429 分别映射为可操作提示', () async {
    for (final status in [401, 402, 429]) {
      final service = AiChatService(
        client: MockClient((request) async => http.Response('{}', status)),
      );
      await expectLater(
        service.reply(const [ChatMessage(role: 'user', content: '你好')]),
        throwsA(isA<AiChatException>()),
      );
    }
  });

  test('无效响应格式统一为友好异常', () {
    expect(() => parseAiResponse('{}'), throwsA(isA<AiChatException>()));
    expect(
      () => parseAiResponse('{"choices":[{"message":{"content":""}}]}'),
      throwsA(isA<AiChatException>()),
    );
  });
}
