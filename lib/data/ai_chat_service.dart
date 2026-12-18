import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import '../models/word_entry.dart';
import 'settings_service.dart';

/// AI 学习助手：复用用户在本机配置的 DeepSeek 密钥，不引入内置密钥或后端。
class AiChatService {
  AiChatService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _apiUrl = 'https://api.deepseek.com/chat/completions';

  Future<String> reply(
    List<ChatMessage> messages, {
    WordEntry? contextWord,
  }) async {
    final key = await SettingsService.getApiKey();
    if (key.isEmpty) {
      throw const AiChatException('还没有填写 API 密钥，请先到设置页填写');
    }

    final context = contextWord == null
        ? ''
        : '''
当前正在学习的词条：
单词/缩写：${contextWord.word}
意思：${contextWord.meaning}
类型：${contextWord.type}
例句：${contextWord.example}
备注：${contextWord.note}
''';
    final requestMessages = <Map<String, String>>[
      {
        'role': 'system',
        'content': '''
你是一个耐心、简洁的英语学习助手。默认用简体中文回答，英文例句保留英文。
请围绕用户的总词库和当前词条提供准确帮助：解释词义与缩写、对比易混词、给例句、
提供记忆方法，或出一次只问一个的小练习。不要编造不确定的释义；不确定时明确说明。
回答尽量短小、结构化，避免冗长说教。
$context''',
      },
      for (final message in messages)
        {'role': message.role, 'content': message.content},
    ];

    final response = await _client
        .post(
          Uri.parse(_apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': 'deepseek-flash',
            'messages': requestMessages,
            'stream': false,
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw _errorForStatus(response.statusCode);
    }
    return parseAiResponse(response.body);
  }

  AiChatException _errorForStatus(int status) {
    if (status == 401) {
      return const AiChatException('API 密钥不正确，请到设置页检查');
    }
    if (status == 402) {
      return const AiChatException('账户余额不足，请到 DeepSeek 官网充值');
    }
    if (status == 429) {
      return const AiChatException('请求太频繁，稍后再试');
    }
    return AiChatException('AI 暂时无法回答（$status），请稍后再试');
  }
}

class AiChatException implements Exception {
  const AiChatException(this.message);
  final String message;

  @override
  String toString() => message;
}

String parseAiResponse(String body) {
  try {
    final data = jsonDecode(body);
    if (data is! Map<String, dynamic>) throw const FormatException();
    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) throw const FormatException();
    final choice = choices.first;
    if (choice is! Map<String, dynamic>) throw const FormatException();
    final message = choice['message'];
    if (message is! Map<String, dynamic>) throw const FormatException();
    final content = message['content'];
    if (content is! String || content.trim().isEmpty) {
      throw const FormatException();
    }
    return content.trim();
  } catch (_) {
    throw const AiChatException('AI 返回格式异常，请稍后重试');
  }
}
