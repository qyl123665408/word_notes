class ChatMessage {
  final String role;
  final String content;
  final bool isError;

  const ChatMessage({
    required this.role,
    required this.content,
    this.isError = false,
  });

  bool get isUser => role == 'user';
}
