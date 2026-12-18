import 'package:flutter/material.dart';

import '../data/ai_chat_service.dart';
import '../data/settings_service.dart';
import '../models/chat_message.dart';
import '../models/word_entry.dart';
import 'settings_page.dart';

/// AI 学习助手：支持多轮问答，可携带当前单词作为上下文。
class AiChatPage extends StatefulWidget {
  final WordEntry? word;
  final AiChatService? service;

  const AiChatPage({super.key, this.word, this.service});

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final _messages = <ChatMessage>[];
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  late final AiChatService _service;
  bool _sending = false;
  bool _checkingKey = true;
  bool _hasKey = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AiChatService();
    _loadKey();
  }

  Future<void> _loadKey() async {
    setState(() => _checkingKey = true);
    try {
      final key = await SettingsService.getApiKey();
      if (!mounted) return;
      setState(() => _hasKey = key.isNotEmpty);
    } catch (_) {
      if (mounted) setState(() => _hasKey = false);
    } finally {
      if (mounted) setState(() => _checkingKey = false);
    }
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
    if (mounted) await _loadKey();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending || !_hasKey) return;
    if (preset == null) _inputCtrl.clear();
    setState(() {
      _messages.add(ChatMessage(role: 'user', content: text));
      _sending = true;
    });
    _scrollToBottom();
    try {
      final answer = await _service.reply(_messages, contextWord: widget.word);
      if (!mounted) return;
      setState(
          () => _messages.add(ChatMessage(role: 'assistant', content: answer)));
    } on AiChatException catch (error) {
      if (!mounted) return;
      setState(() => _messages.add(
            ChatMessage(
                role: 'assistant', content: error.message, isError: true),
          ));
    } catch (_) {
      if (!mounted) return;
      setState(() => _messages.add(
            const ChatMessage(
              role: 'assistant',
              content: '网络连接失败，请检查网络后重试',
              isError: true,
            ),
          ));
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 学习助手'),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: '清空对话',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed:
                  _sending ? null : () => setState(() => _messages.clear()),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            children: [
              if (widget.word != null)
                Container(
                  width: double.infinity,
                  color: colors.secondaryContainer,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.center_focus_strong_outlined,
                        size: 18,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '当前词条：${widget.word!.word}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _checkingKey
                    ? const Center(child: CircularProgressIndicator())
                    : !_hasKey
                        ? _KeySetup(onOpenSettings: _openSettings)
                        : _messages.isEmpty
                            ? _Welcome(
                                word: widget.word,
                                onPrompt: (value) => _send(value),
                              )
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 8),
                                itemCount:
                                    _messages.length + (_sending ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index >= _messages.length) {
                                    return const _TypingBubble();
                                  }
                                  final message = _messages[index];
                                  return _MessageBubble(message: message);
                                },
                              ),
              ),
              if (_hasKey && !_checkingKey)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inputCtrl,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.newline,
                            decoration: InputDecoration(
                              hintText: '问一个英语学习问题…',
                              filled: true,
                              fillColor: colors.surfaceContainerHighest,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 52,
                          height: 52,
                          child: FilledButton(
                            onPressed: _sending ? null : () => _send(),
                            style: FilledButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: _sending
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.send_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeySetup extends StatelessWidget {
  final VoidCallback onOpenSettings;
  const _KeySetup({required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const SizedBox(height: 36),
        Icon(
          Icons.auto_awesome_outlined,
          size: 56,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 18),
        Text(
          '先配置 AI 密钥',
          textAlign: TextAlign.center,
          style:
              theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          'AI 问答复用翻译功能的 DeepSeek API 密钥。密钥只保存在本机，不会写进安装包。',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onOpenSettings,
          icon: const Icon(Icons.settings_rounded),
          label: const Text('前往设置'),
        ),
      ],
    );
  }
}

class _Welcome extends StatelessWidget {
  final WordEntry? word;
  final ValueChanged<String> onPrompt;
  const _Welcome({required this.word, required this.onPrompt});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompts = word == null
        ? const ['怎么高效背单词？', '帮我制定复习计划', '解释一个易混词']
        : ['解释这个单词', '给我一个例句', '出一道默写题', '记忆技巧'];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 28),
        Icon(
          Icons.auto_awesome_outlined,
          size: 52,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          '今天想学点什么？',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          '可以解释词义、拆解缩写、练例句，也可以一次只问一道题。',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final prompt in prompts)
              ActionChip(
                label: Text(prompt),
                onPressed: () => onPrompt(prompt),
              ),
          ],
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 680),
        decoration: BoxDecoration(
          color: message.isError
              ? colors.errorContainer
              : isUser
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 6),
            bottomRight: Radius.circular(isUser ? 6 : 20),
          ),
        ),
        child: SelectableText(
          message.content,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: message.isError
                ? colors.onErrorContainer
                : isUser
                    ? colors.onPrimaryContainer
                    : colors.onSurface,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
