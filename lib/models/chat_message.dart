import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, file, system }

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderRole;
  final MessageType type;
  final String text;
  final String? imageUrl;
  final String? fileUrl;
  final String? fileName;
  final int? fileSize;
  final String? mimeType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isEdited;
  final bool isDeleted;
  final String? replyToMessageId;
  final List<String> seenBy;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.type,
    required this.text,
    this.imageUrl,
    this.fileUrl,
    this.fileName,
    this.fileSize,
    this.mimeType,
    required this.createdAt,
    required this.updatedAt,
    this.isEdited = false,
    this.isDeleted = false,
    this.replyToMessageId,
    this.seenBy = const [],
  });

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};

    final rawType = d['type']?.toString();
    final parsedType = _parseType(rawType);

    final rawImageUrl = d['imageUrl']?.toString();
    final rawFileUrl = d['fileUrl']?.toString();

    return ChatMessage(
      id: doc.id,
      senderId: (d['senderId'] ?? '').toString(),
      senderName: (d['senderName'] ?? '').toString(),
      senderRole: (d['senderRole'] ?? 'user').toString(),
      type: parsedType,
      text: (d['text'] ?? '').toString(),
      imageUrl: parsedType == MessageType.image
          ? ((rawImageUrl?.trim().isNotEmpty == true)
              ? rawImageUrl!.trim()
              : rawFileUrl?.trim())
          : rawImageUrl,
      fileUrl: rawFileUrl,
      fileName: d['fileName']?.toString(),
      fileSize: _toInt(d['fileSize']),
      mimeType: d['mimeType']?.toString(),
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: d['updatedAt'] is Timestamp
          ? (d['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      isEdited: d['isEdited'] as bool? ?? false,
      isDeleted: (d['isDeleted'] as bool?) ?? (d['deleted'] as bool?) ?? false,
      replyToMessageId: d['replyToMessageId']?.toString(),
      seenBy: List<String>.from(d['seenBy'] ?? const []),
    );
  }

  static MessageType _parseType(String? raw) {
    switch (raw) {
      case 'image':
        return MessageType.image;
      case 'file':
        return MessageType.file;
      case 'system':
        return MessageType.system;
      default:
        return MessageType.text;
    }
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  String get typeString {
    switch (type) {
      case MessageType.image:
        return 'image';
      case MessageType.file:
        return 'file';
      case MessageType.system:
        return 'system';
      case MessageType.text:
        return 'text';
    }
  }

  bool get isSystem => type == MessageType.system;
  bool get isImage => type == MessageType.image;
  bool get isFile => type == MessageType.file;
}