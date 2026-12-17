import 'dart:convert';
import 'package:http/http.dart' as http;
import 'settings_service.dart';

/// 翻译服务：两种方式的统一入口。
/// - web：返回 DeepSeek 网页版地址，交给浏览器页面打开，用户手动翻译（免费）。
/// - api：调用 DeepSeek 官方 API 自动翻译（需用户自己的密钥，按量计费）。
class TranslationService {
  static const webUrl = 'https://chat.deepseek.com/';
  static const _apiUrl = 'https://api.deepseek.com/chat/completions';

  /// 用 API 翻译文本，返回中文结果。失败时抛出异常，由调用方处理。
  static Future<String> translate(String text) async {
    final key = await SettingsService.getApiKey();
    if (key.isEmpty) {
      throw Exception('还没有填写 API 密钥，请先到设置页填写');
    }

    final response = await http
        .post(
          Uri.parse(_apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': 'deepseek-flash',
            'messages': [
              {
                'role': 'system',
                'content':
                    '你是一个翻译助手。把用户输入的任意文本翻译成简体中文，只输出译文，不要解释、不要加引号、不要多余文字。',
              },
              {'role': 'user', 'content': text},
            ],
            'stream': false,
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      return parseTranslationResponse(response.body);
    } else {
      // 常见错误给友好提示
      if (response.statusCode == 401) {
        throw Exception('API 密钥不正确，请到设置页检查');
      } else if (response.statusCode == 402) {
        throw Exception('账户余额不足，请到 DeepSeek 官网充值');
      } else if (response.statusCode == 429) {
        throw Exception('请求太频繁，稍后再试');
      }
      throw Exception('翻译失败（${response.statusCode}），请稍后再试');
    }
  }
}

/// 解析 API 响应并将格式异常统一为可展示的提示。
String parseTranslationResponse(String body) {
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
    throw const FormatException('翻译服务返回格式异常，请稍后重试');
  }
}
