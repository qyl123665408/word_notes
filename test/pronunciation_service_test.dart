import 'package:flutter_test/flutter_test.dart';
import 'package:word_notes/services/pronunciation_service.dart';

void main() {
  test('优先选择 en-US 语音并避开低质量紧凑语音', () {
    final selected = selectAmericanVoice([
      {'name': 'English UK', 'locale': 'en-GB'},
      {'name': 'English US Compact', 'locale': 'en-US'},
      {'name': 'Samantha', 'locale': 'en_US'},
      {'name': 'English US', 'locale': 'en-US'},
    ]);

    expect(selected, isNotNull);
    expect(selected!['locale'], 'en_US');
    expect(selected['name'], 'Samantha');
  });

  test('没有美式语音时返回 null，交给调用方提示或回退', () {
    expect(
      selectAmericanVoice([
        {'name': 'English UK', 'locale': 'en-GB'},
      ]),
      isNull,
    );
    expect(selectAmericanVoice([]), isNull);
  });
}
