import 'package:flutter_test/flutter_test.dart';
import 'package:word_notes/models/word_entry.dart';

WordEntry entry({
  String word = 'TCP',
  String meaning = '传输控制协议',
  String note = '',
  String example = '',
  int mastery = 0,
  String createdAt = '2026-12-01T00:00:00.000',
  String updatedAt = '2026-12-02T00:00:00.000',
}) =>
    WordEntry(
      word: word,
      meaning: meaning,
      note: note,
      example: example,
      mastery: mastery,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );

void main() {
  test('去重键忽略大小写、首尾空白和连续空格', () {
    expect(normalizeWordKey('  TCP  '), 'tcp');
    expect(normalizeWordKey('Transmission   Control'), 'transmission control');
    expect(normalizeWordKey('T.C.P.'), 't.c.p.');
    expect(normalizeWordKey('apple'), isNot(normalizeWordKey('apples')));
  });

  test('重复词条合并不丢释义、备注、例句和最高掌握度', () {
    final first = entry(
      meaning: '传输控制协议',
      note: '来自网络课',
      mastery: 2,
    );
    final second = entry(
      word: ' tcp ',
      meaning: 'TCP 协议',
      note: '来自阅读\n来自网络课',
      example: 'TCP ensures reliable delivery.',
      mastery: 4,
      createdAt: '2026-11-30T00:00:00.000',
      updatedAt: '2026-12-03T00:00:00.000',
    );

    final merged = first.mergeWith(second);

    expect(merged.word, 'TCP');
    expect(merged.meaning, '传输控制协议\nTCP 协议');
    expect(merged.note, '来自网络课\n来自阅读');
    expect(merged.example, 'TCP ensures reliable delivery.');
    expect(merged.mastery, 4);
    expect(merged.createdAt, '2026-11-30T00:00:00.000');
    expect(merged.updatedAt, '2026-12-03T00:00:00.000');
  });
}
