import 'package:flutter_tts/flutter_tts.dart';

/// 优先使用设备 en-US 语音朗读单词。无独立语音资源时交给系统按 en-US 语言播放。
class PronunciationService {
  PronunciationService._();
  static final PronunciationService instance = PronunciationService._();

  FlutterTts? _tts;

  Future<void> speak(String word) async {
    final text = word.trim();
    if (text.isEmpty) return;
    final tts = _tts ??= FlutterTts();
    await tts.stop();
    await tts.setLanguage('en-US');
    await tts.setSpeechRate(0.82);
    await tts.setVolume(1.0);
    await tts.setPitch(1.0);
    await tts.awaitSpeakCompletion(true);

    final voices = (await tts.getVoices) as List<dynamic>;
    final selected = selectAmericanVoice(voices);
    if (selected != null) {
      await tts.setVoice(selected);
    } else if (voices.isNotEmpty) {
      throw const PronunciationException(
        '设备未安装美式英语语音，请在系统设置中下载英语（美国）',
      );
    }
    await tts.speak(text);
  }

  Future<void> stop() async {
    await _tts?.stop();
  }
}

class PronunciationException implements Exception {
  const PronunciationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 从系统语音列表中挑选美式英语语音，优先常见美式引擎音色。
Map<String, String>? selectAmericanVoice(List<dynamic> voices) {
  final candidates = <Map<String, String>>[];
  for (final raw in voices) {
    if (raw is! Map) continue;
    final locale =
        _stringValue(raw['locale']).replaceAll('_', '-').toLowerCase();
    if (locale != 'en-us' && !locale.startsWith('en-us-')) continue;
    final name = _stringValue(raw['name']);
    candidates.add({'name': name, 'locale': _stringValue(raw['locale'])});
  }
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) {
    final score = _voiceScore(b['name']!).compareTo(_voiceScore(a['name']!));
    return score != 0 ? score : a['name']!.compareTo(b['name']!);
  });
  return candidates.first;
}

String _stringValue(Object? value) => value is String ? value : '';

int _voiceScore(String name) {
  final value = name.toLowerCase();
  var score = 0;
  if (value.contains('compact') || value.contains('low quality')) score -= 5;
  if (value.contains('samantha')) score += 5;
  if (value.contains('alex')) score += 5;
  if (value.contains('google us english')) score += 4;
  if (value.contains('english united states')) score += 4;
  if (value.contains('usa') || value.contains('u.s.')) score += 3;
  if (value.contains('en-us')) score += 2;
  return score;
}
