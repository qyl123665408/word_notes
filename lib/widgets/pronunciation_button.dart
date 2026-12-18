import 'package:flutter/material.dart';

import '../services/pronunciation_service.dart';

class PronunciationButton extends StatefulWidget {
  final String word;
  final IconData icon;

  const PronunciationButton({
    super.key,
    required this.word,
    this.icon = Icons.volume_up_rounded,
  });

  @override
  State<PronunciationButton> createState() => _PronunciationButtonState();
}

class _PronunciationButtonState extends State<PronunciationButton> {
  bool _speaking = false;

  Future<void> _speak() async {
    if (_speaking) return;
    setState(() => _speaking = true);
    try {
      await PronunciationService.instance.speak(widget.word);
    } on PronunciationException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('发音播放失败，请检查设备语音资源')),
        );
      }
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: '播放美式发音',
      onPressed: _speaking ? null : _speak,
      icon: SizedBox(
        width: 20,
        height: 20,
        child: _speaking
            ? const CircularProgressIndicator(strokeWidth: 2)
            : Icon(widget.icon, size: 20),
      ),
    );
  }
}
