import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:word_notes/data/translation_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseTranslationResponse', () {
    test('提取并修剪有效译文', () {
      final body = jsonEncode({
        'choices': [
          {
            'message': {'content': '  大语言模型  '},
          },
        ],
      });

      expect(parseTranslationResponse(body), '大语言模型');
    });

    test('无效 JSON 返回统一格式错误', () {
      expect(
        () => parseTranslationResponse('not-json'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            '翻译服务返回格式异常，请稍后重试',
          ),
        ),
      );
    });

    test('空 choices 返回统一格式错误', () {
      expect(
        () => parseTranslationResponse(jsonEncode({'choices': []})),
        throwsFormatException,
      );
    });

    test('错误响应结构返回统一格式错误', () {
      final body = jsonEncode({
        'choices': [
          {
            'message': {'content': 123}
          },
        ],
      });

      expect(() => parseTranslationResponse(body), throwsFormatException);
    });

    test('空译文返回统一格式错误', () {
      final body = jsonEncode({
        'choices': [
          {
            'message': {'content': '   '},
          },
        ],
      });

      expect(() => parseTranslationResponse(body), throwsFormatException);
    });
  });

  test('未配置密钥时在发起网络请求前失败', () async {
    SharedPreferences.setMockInitialValues({});

    await expectLater(
      TranslationService.translate('hello'),
      throwsA(
        isA<Exception>().having(
          (error) => error.toString(),
          'message',
          contains('还没有填写 API 密钥'),
        ),
      ),
    );
  });
}
