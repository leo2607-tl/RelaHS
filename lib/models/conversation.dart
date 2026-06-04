import 'package:cloud_firestore/cloud_firestore.dart';

enum ConversationType { direct, group }

class Conversation {
  final String id;
  final ConversationType type;
  final String title;
  final String branchId;
  final List<String> memberIds;
  final List<String> adminIds;
  final Map<String, String> memberNames;
  final String? directKey;
  final String lastMessageText;
  final String lastMessageType;
  final String lastMessageSenderId;
  final DateTime? lastMessageAt;
  final Map<String, int> unreadCountMap;
  final Map<String, DateTime?> clearedAtMap;
  final bool isActive;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Conversation({
    required this.id,
    required this.type,
    required this.title,
    required this.branchId,
    required this.memberIds,
    required this.adminIds,
    this.memberNames = const {},
    this.directKey,
    this.lastMessageText = '',
    this.lastMessageType = 'text',
    this.lastMessageSenderId = '',
    this.lastMessageAt,
    this.unreadCountMap = const {},
    this.clearedAtMap = const {},
    this.isActive = true,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Conversation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;

    final rawUnread = d['unreadCountMap'] as Map<String, dynamic>? ?? {};
    final unreadCountMap =
        rawUnread.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0));

    final rawCleared = d['clearedAtMap'] as Map<String, dynamic>? ?? {};
    final clearedAtMap = rawCleared.map(
      (k, v) => MapEntry(k, v is Timestamp ? v.toDate() : null),
    );

    final rawNames = d['memberNames'] as Map<String, dynamic>? ?? {};
    final memberNames = rawNames.map((k, v) => MapEntry(k, v.toString()));

    return Conversation(
      id: doc.id,
      type: (d['type'] ?? '') == 'group'
          ? ConversationType.group
          : ConversationType.direct,
      title: (d['title'] ?? '').toString(),
      branchId: (d['branchId'] ?? '').toString(),
      memberIds: List<String>.from(d['memberIds'] ?? []),
      adminIds: List<String>.from(d['adminIds'] ?? []),
      memberNames: memberNames,
      directKey: d['directKey']?.toString(),
      lastMessageText: (d['lastMessageText'] ?? '').toString(),
      lastMessageType: (d['lastMessageType'] ?? 'text').toString(),
      lastMessageSenderId: (d['lastMessageSenderId'] ?? '').toString(),
      lastMessageAt: d['lastMessageAt'] is Timestamp
          ? (d['lastMessageAt'] as Timestamp).toDate()
          : null,
      unreadCountMap: unreadCountMap,
      clearedAtMap: clearedAtMap,
      isActive: d['isActive'] as bool? ?? true,
      createdBy: (d['createdBy'] ?? '').toString(),
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: d['updatedAt'] is Timestamp
          ? (d['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }


  int unreadCount(String userId) => unreadCountMap[userId] ?? 0;

  DateTime? clearedAt(String userId) => clearedAtMap[userId];

  bool isMember(String userId) => memberIds.contains(userId);

  bool isAdmin(String userId) => adminIds.contains(userId);

  bool isGroup() => type == ConversationType.group;

  String displayTitle(String currentUserId) {
    if (type == ConversationType.group) return title;
    final otherId =
        memberIds.firstWhere((id) => id != currentUserId, orElse: () => '');
    return memberNames[otherId] ?? 'Người dùng';
  }

  bool isVisibleToUser(String userId) {
    if (!memberIds.contains(userId)) return false;
    final cleared = clearedAtMap[userId];
    if (cleared == null) return true;
    if (lastMessageAt == null) return false;
    return lastMessageAt!.isAfter(cleared);
  }
}
