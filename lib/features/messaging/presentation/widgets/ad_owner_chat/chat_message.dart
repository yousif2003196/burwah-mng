/// One message in a supervisor chat thread (`AdOwnerChatScreen`).
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.mine,
    required this.at,
    this.imageUrl,
    this.videoUrl,
    this.audioUrl,
    this.seconds = 0,
  });
  final int id;
  final String text;
  final bool mine;
  final DateTime at;
  final String? imageUrl;
  final String? videoUrl;
  final String? audioUrl;
  final int seconds;
}
