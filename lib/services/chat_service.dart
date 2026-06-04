import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

import 'package:homestay/models/chat_message.dart';
import 'package:homestay/models/conversation.dart';

class ChatService {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  static const String convCollection = 'conversations';
  static const String msgCollection = 'messages';
  static const String userCollection = 'user';
  static const String branchCollection = 'branches';

  final Map<String, String?> _avatarCache = {};

  // ───────────────────────────── Common helpers ────────────────────────────────

  CollectionReference<Map<String, dynamic>> get convCol =>
      db.collection(convCollection);

  CollectionReference<Map<String, dynamic>> msgCol(String convId) =>
      convCol.doc(convId).collection(msgCollection);

  String get currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  String directKey(String uid1, String uid2) {
    final sorted = [uid1, uid2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  Future<String?> getUserAvatarUrl(String userId) async {
    if (userId.isEmpty) return null;

    if (_avatarCache.containsKey(userId)) {
      return _avatarCache[userId];
    }

    try {
      final snap = await db.collection(userCollection).doc(userId).get();
      if (!snap.exists) {
        _avatarCache[userId] = null;
        return null;
      }
      final data = snap.data() ?? {};
      final url = (data['avatarUrl'] ?? '').toString().trim();
      _avatarCache[userId] = url.isEmpty ? null : url;
      return _avatarCache[userId];
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> systemMsg({
    required String text,
    required String actorId,
    required String actorName,
    required FieldValue now,
    List<String> seenBy = const [],
  }) {
    return {
      'senderId': actorId,
      'senderName': actorName,
      'senderRole': 'system',
      'type': 'system',
      'text': text,
      'imageUrl': null,
      'fileUrl': null,
      'fileName': null,
      'createdAt': now,
      'updatedAt': now,
      'isEdited': false,
      'isDeleted': false,
      'replyToMessageId': null,
      'seenBy': seenBy,
    };
  }

  // ─────────────────────── Direct + branch admin conversation ─────────────────

  Future<Map<String, String?>> createOrGetDirectConversation({
    required String currentUserId,
    required String currentUserName,
    required String adminId,
    required String adminName,
    String branchId = '',
    bool onlyAllowAdminTarget = true,
    String directType = 'branch_admin',
  }) async {
    if (currentUserId.isEmpty || adminId.isEmpty) {
      return {
        'convId': null,
        'error': 'Lỗi: Thiếu thông tin người dùng',
      };
    }

    if (currentUserId == adminId) {
      return {
        'convId': null,
        'error': 'Lỗi: Không thể tự chat với chính mình',
      };
    }

    try {
      final currentUserDoc =
          await db.collection(userCollection).doc(currentUserId).get();
      final adminDoc = await db.collection(userCollection).doc(adminId).get();

      if (!currentUserDoc.exists) {
        return {
          'convId': null,
          'error': 'Lỗi: Người dùng hiện tại không tồn tại',
        };
      }

      if (!adminDoc.exists) {
        return {
          'convId': null,
          'error': 'Lỗi: Admin không tồn tại',
        };
      }

      final adminData = adminDoc.data() ?? {};

      final targetIsAdmin = adminData['isAdmin'] == true;
      final targetDisabled = adminData['isDisabled'] == true;

      if (onlyAllowAdminTarget && !targetIsAdmin) {
        return {
          'convId': null,
          'error': 'Lỗi: Tài khoản được chọn không phải admin',
        };
      }

      if (targetDisabled) {
        return {
          'convId': null,
          'error': 'Lỗi: Admin hiện đang bị khóa',
        };
      }

      final key = directKey(currentUserId, adminId);

      final existing =
          await convCol.where('directKey', isEqualTo: key).limit(1).get();

      if (existing.docs.isNotEmpty) {
        return {
          'convId': existing.docs.first.id,
          'error': null,
        };
      }

      final now = FieldValue.serverTimestamp();
      final ref = convCol.doc();
      final batch = db.batch();

      batch.set(ref, {
        'type': 'direct',
        'directType': directType,
        'title': '',
        'branchId': branchId.trim(),
        'memberIds': [currentUserId, adminId],
        'adminIds': [adminId],
        'memberNames': {
          currentUserId: currentUserName,
          adminId: adminName,
        },
        'directKey': key,
        'lastMessageText': 'Cuộc trò chuyện bắt đầu',
        'lastMessageType': 'system',
        'lastMessageSenderId': '',
        'lastMessageAt': now,
        'unreadCountMap': {
          currentUserId: 0,
          adminId: 0,
        },
        'clearedAtMap': {},
        'isActive': true,
        'createdBy': currentUserId,
        'createdAt': now,
        'updatedAt': now,
      });

      batch.set(
        ref.collection(msgCollection).doc(),
        systemMsg(
          text: '$currentUserName bắt đầu cuộc trò chuyện',
          actorId: currentUserId,
          actorName: currentUserName,
          now: now,
          seenBy: [currentUserId],
        ),
      );

      await batch.commit();

      return {
        'convId': ref.id,
        'error': null,
      };
    } catch (e) {
      return {
        'convId': null,
        'error': 'Lỗi: $e',
      };
    }
  }

  Future<Map<String, String?>> createOrGetBranchAdminConversation({
    required String currentUserId,
    required String currentUserName,
  }) async {
    if (currentUserId.trim().isEmpty) {
      return {
        'convId': null,
        'error': 'Lỗi: Không xác định được người dùng hiện tại',
      };
    }

    try {
      final userDoc =
          await db.collection(userCollection).doc(currentUserId).get();

      if (!userDoc.exists) {
        return {
          'convId': null,
          'error': 'Lỗi: Người dùng không tồn tại',
        };
      }

      final userData = userDoc.data() ?? {};
      final isDisabled = userData['isDisabled'] == true;
      final userBranchId = (userData['branchId'] ?? '').toString().trim();

      if (isDisabled) {
        return {
          'convId': null,
          'error': 'Lỗi: Tài khoản của bạn đang bị khóa',
        };
      }

      if (userBranchId.isEmpty) {
        return {
          'convId': null,
          'error': 'Lỗi: Bạn chưa được gán cơ sở',
        };
      }

      final branchDoc =
          await db.collection(branchCollection).doc(userBranchId).get();

      if (!branchDoc.exists) {
        return {
          'convId': null,
          'error': 'Lỗi: Cơ sở hiện tại không tồn tại',
        };
      }

      final branchData = branchDoc.data() ?? {};
      final currentAdminId =
          (branchData['currentAdminId'] ?? '').toString().trim();
      String currentAdminName =
          (branchData['currentAdminName'] ?? '').toString().trim();

      if (currentAdminId.isEmpty) {
        return {
          'convId': null,
          'error': 'Chi nhánh hiện chưa được gán admin phụ trách',
        };
      }

      if (currentAdminId == currentUserId) {
        return {
          'convId': null,
          'error': 'Lỗi: Bạn đang là admin của chính cơ sở này',
        };
      }

      final adminDoc =
          await db.collection(userCollection).doc(currentAdminId).get();

      if (!adminDoc.exists) {
        return {
          'convId': null,
          'error': 'Lỗi: Admin phụ trách không tồn tại',
        };
      }

      final adminData = adminDoc.data() ?? {};
      final adminIsDisabled = adminData['isDisabled'] == true;
      final adminIsAdmin = adminData['isAdmin'] == true;

      if (!adminIsAdmin) {
        return {
          'convId': null,
          'error': 'Lỗi: Tài khoản được gán hiện không còn quyền admin',
        };
      }

      if (adminIsDisabled) {
        return {
          'convId': null,
          'error': 'Lỗi: Admin phụ trách hiện đang bị khóa',
        };
      }

      if (currentAdminName.isEmpty) {
        currentAdminName = (adminData['fullname'] ??
                adminData['fullName'] ??
                adminData['name'] ??
                adminData['displayName'] ??
                adminData['email'] ??
                currentAdminId)
            .toString()
            .trim();
      }

      return await createOrGetDirectConversation(
        currentUserId: currentUserId,
        currentUserName: currentUserName,
        adminId: currentAdminId,
        adminName: currentAdminName,
        branchId: userBranchId,
        onlyAllowAdminTarget: true,
        directType: 'branch_admin',
      );
    } catch (e) {
      return {
        'convId': null,
        'error': 'Lỗi: $e',
      };
    }
  }

  // ───────────────────────────── Group management ─────────────────────────────

  Future<Map<String, String?>> createGroupConversation({
    required String creatorId,
    required String creatorName,
    required String title,
    required String branchId,
    List<String> initialMemberIds = const [],
    List<String> initialMemberNames = const [],
  }) async {
    if (title.trim().isEmpty) {
      return {
        'convId': null,
        'error': 'Lỗi: Tên nhóm không được trống',
      };
    }

    if (branchId.trim().isEmpty) {
      return {
        'convId': null,
        'error': 'Lỗi: Vui lòng chọn cơ sở cho nhóm',
      };
    }

    if (initialMemberIds.length != initialMemberNames.length) {
      return {
        'convId': null,
        'error': 'Lỗi: Dữ liệu thành viên không hợp lệ',
      };
    }

    try {
      for (int i = 0; i < initialMemberIds.length; i++) {
        final uid = initialMemberIds[i];
        if (uid == creatorId) continue;

        final userDoc = await db.collection(userCollection).doc(uid).get();
        if (!userDoc.exists) {
          return {
            'convId': null,
            'error': 'Lỗi: Người dùng không tồn tại',
          };
        }

        final userBranch = (userDoc.data()?['branchId'] ?? '').toString().trim();
        if (userBranch != branchId.trim()) {
          return {
            'convId': null,
            'error': 'Lỗi: ${initialMemberNames[i]} không thuộc cơ sở này',
          };
        }
      }

      final allMembers = {...initialMemberIds, creatorId}.toList();

      final memberNamesMap = <String, String>{
        creatorId: creatorName,
      };
      for (int i = 0; i < initialMemberIds.length; i++) {
        memberNamesMap[initialMemberIds[i]] = initialMemberNames[i];
      }

      final unreadMap = {
        for (final uid in allMembers) uid: 0,
      };

      final addedNames =
          initialMemberNames.where((n) => n.isNotEmpty).join(', ');

      final systemText = addedNames.isEmpty
          ? '$creatorName tạo nhóm ${title.trim()}'
          : '$creatorName tạo nhóm ${title.trim()} với $addedNames';

      final now = FieldValue.serverTimestamp();
      final ref = convCol.doc();
      final batch = db.batch();

      batch.set(ref, {
        'type': 'group',
        'title': title.trim(),
        'branchId': branchId.trim(),
        'memberIds': allMembers,
        'adminIds': [creatorId],
        'memberNames': memberNamesMap,
        'directKey': null,
        'lastMessageText': systemText,
        'lastMessageType': 'system',
        'lastMessageSenderId': creatorId,
        'lastMessageAt': now,
        'unreadCountMap': unreadMap,
        'clearedAtMap': {},
        'isActive': true,
        'createdBy': creatorId,
        'createdAt': now,
        'updatedAt': now,
      });

      batch.set(
        ref.collection(msgCollection).doc(),
        systemMsg(
          text: systemText,
          actorId: creatorId,
          actorName: creatorName,
          now: now,
          seenBy: [creatorId],
        ),
      );

      await batch.commit();

      return {
        'convId': ref.id,
        'error': null,
      };
    } catch (e) {
      return {
        'convId': null,
        'error': 'Lỗi: $e',
      };
    }
  }

  Future<String> addMembersToGroup({
    required String conversationId,
    required String actorId,
    required String actorName,
    required List<String> newMemberIds,
  }) async {
    if (newMemberIds.isEmpty) return 'Lỗi: Danh sách thành viên trống';

    try {
      final convRef = convCol.doc(conversationId);

      return await db.runTransaction<String>((txn) async {
        final convSnap = await txn.get(convRef);
        if (!convSnap.exists) return 'Lỗi: Cuộc trò chuyện không tồn tại';

        final d = convSnap.data()!;
        if ((d['type'] as String?) != 'group') {
          return 'Lỗi: Chỉ áp dụng cho nhóm chat';
        }

        if (!((d['isActive'] as bool?) ?? true)) {
          return 'Lỗi: Nhóm đã đóng';
        }

        final adminIds = List<String>.from(d['adminIds'] ?? []);
        if (!adminIds.contains(actorId)) {
          return 'Lỗi: Chỉ admin nhóm mới có thể thêm thành viên';
        }

        final branchId = (d['branchId'] ?? '').toString().trim();
        final currentMembers = List<String>.from(d['memberIds'] ?? []);
        final toAdd =
            newMemberIds.where((id) => !currentMembers.contains(id)).toList();

        if (toAdd.isEmpty) return 'Lỗi: Tất cả người dùng đã là thành viên';

        final userSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
        for (final uid in toAdd) {
          userSnaps[uid] = await txn.get(db.collection(userCollection).doc(uid));
        }

        final newNames = <String, String>{};
        for (final uid in toAdd) {
          final snap = userSnaps[uid];
          if (snap == null || !snap.exists) {
            return 'Lỗi: Người dùng không tồn tại';
          }

          if (branchId.isNotEmpty) {
            final userBranch = (snap.data()?['branchId'] ?? '').toString().trim();
            if (userBranch != branchId) {
              final name = (snap.data()?['name'] ?? uid).toString();
              return 'Lỗi: $name không thuộc cơ sở của nhóm';
            }
          }

          newNames[uid] = (snap.data()?['name'] ?? uid).toString();
        }

        final updatedMembers = [...currentMembers, ...toAdd];
        final rawUnread = Map<String, dynamic>.from(d['unreadCountMap'] ?? {});
        for (final uid in toAdd) {
          rawUnread[uid] = 0;
        }

        final addedNamesStr =
            newNames.values.where((n) => n.isNotEmpty).join(', ');
        final systemText = '$actorName thêm $addedNamesStr vào nhóm';
        final now = FieldValue.serverTimestamp();

        final memberNameUpdates = <String, dynamic>{};
        for (final entry in newNames.entries) {
          memberNameUpdates['memberNames.${entry.key}'] = entry.value;
        }

        txn.update(convRef, {
          'memberIds': updatedMembers,
          'unreadCountMap': rawUnread,
          ...memberNameUpdates,
          'lastMessageText': systemText,
          'lastMessageType': 'system',
          'lastMessageSenderId': actorId,
          'lastMessageAt': now,
          'updatedAt': now,
        });

        txn.set(
          convRef.collection(msgCollection).doc(),
          systemMsg(
            text: systemText,
            actorId: actorId,
            actorName: actorName,
            now: now,
            seenBy: [actorId],
          ),
        );

        return 'Đã thêm ${toAdd.length} thành viên';
      });
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> removeMemberFromGroup({
    required String conversationId,
    required String actorId,
    required String actorName,
    required String targetUserId,
    required String targetUserName,
  }) async {
    try {
      final convRef = convCol.doc(conversationId);

      return await db.runTransaction<String>((txn) async {
        final snap = await txn.get(convRef);
        if (!snap.exists) return 'Lỗi: Cuộc trò chuyện không tồn tại';

        final d = snap.data()!;
        if ((d['type'] as String?) != 'group') {
          return 'Lỗi: Chỉ áp dụng cho nhóm chat';
        }

        final adminIds = List<String>.from(d['adminIds'] ?? []);
        if (!adminIds.contains(actorId)) {
          return 'Lỗi: Chỉ admin nhóm mới có thể xóa thành viên';
        }

        final isTargetAdmin = adminIds.contains(targetUserId);
        if (isTargetAdmin && adminIds.length == 1) {
          return 'Lỗi: Không thể xóa admin duy nhất của nhóm';
        }

        final currentMembers = List<String>.from(d['memberIds'] ?? []);
        if (!currentMembers.contains(targetUserId)) {
          return 'Lỗi: Người dùng không phải thành viên nhóm';
        }

        final updatedMembers =
            currentMembers.where((id) => id != targetUserId).toList();
        final updatedAdmins =
            adminIds.where((id) => id != targetUserId).toList();

        final systemText = '$actorName đã xóa $targetUserName khỏi nhóm';
        final now = FieldValue.serverTimestamp();

        txn.update(convRef, {
          'memberIds': updatedMembers,
          'adminIds': updatedAdmins,
          'lastMessageText': systemText,
          'lastMessageType': 'system',
          'lastMessageSenderId': actorId,
          'lastMessageAt': now,
          'updatedAt': now,
        });

        txn.set(
          convRef.collection(msgCollection).doc(),
          systemMsg(
            text: systemText,
            actorId: actorId,
            actorName: actorName,
            now: now,
            seenBy: [actorId],
          ),
        );

        return 'Đã xóa $targetUserName khỏi nhóm';
      });
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  // ────────────────────────────────── Messages ────────────────────────────────

  Future<String> sendTextMessageLegacy({
    // GIỮ CHO CÁC CHỖ CODE CŨ ĐANG GỌI
    required String conversationId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required String text,
    String? replyToMessageId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'Lỗi: Tin nhắn không được trống';

    try {
      final convRef = convCol.doc(conversationId);
      final convSnap = await convRef.get();

      if (!convSnap.exists) return 'Lỗi: Cuộc trò chuyện không tồn tại';

      final d = convSnap.data()!;
      if (!((d['isActive'] as bool?) ?? true)) {
        return 'Lỗi: Cuộc trò chuyện đã đóng';
      }

      final memberIds = List<String>.from(d['memberIds'] ?? []);
      if (!memberIds.contains(senderId)) {
        return 'Lỗi: Bạn không phải thành viên cuộc trò chuyện';
      }

      final now = FieldValue.serverTimestamp();
      final batch = db.batch();

      batch.set(convRef.collection(msgCollection).doc(), {
        'senderId': senderId,
        'senderName': senderName,
        'senderRole': senderRole,
        'type': 'text',
        'text': trimmed,
        'imageUrl': null,
        'fileUrl': null,
        'fileName': null,
        'createdAt': now,
        'updatedAt': now,
        'isEdited': false,
        'isDeleted': false,
        'replyToMessageId': replyToMessageId,
        'seenBy': [senderId],
      });

      final Map<String, dynamic> unreadUpdates = {};
      for (final uid in memberIds) {
        if (uid != senderId) {
          unreadUpdates['unreadCountMap.$uid'] = FieldValue.increment(1);
        }
      }

      batch.update(convRef, {
        ...unreadUpdates,
        'lastMessageText': trimmed,
        'lastMessageType': 'text',
        'lastMessageSenderId': senderId,
        'lastMessageAt': now,
        'updatedAt': now,
      });

      await batch.commit();
      return 'ok';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  /// New unified writer for text / image / file
  Future<void> _writeMessageAndConversation({
    required String conversationId,
    required Map<String, dynamic> messageData,
    required String lastMessageText,
    required String lastMessageType,
    required String senderId,
  }) async {
    final convRef = convCol.doc(conversationId);
    final msgRef = msgCol(conversationId).doc();

    await db.runTransaction((tx) async {
      final convSnap = await tx.get(convRef);
      if (!convSnap.exists) {
        throw Exception('Conversation không tồn tại');
      }

      final convData = convSnap.data() ?? {};
      final memberIds = List<String>.from(convData['memberIds'] ?? []);

      final unread = Map<String, dynamic>.from(
        convData['unreadCountMap'] ?? {},
      );

      for (final uid in memberIds) {
        if (uid == senderId) {
          unread[uid] = 0;
        } else {
          unread[uid] = ((unread[uid] ?? 0) as int) + 1;
        }
      }

      tx.set(msgRef, {
        'id': msgRef.id,
        ...messageData,
      });

      tx.update(convRef, {
        'lastMessageText': lastMessageText,
        'lastMessageType': lastMessageType,
        'lastMessageSenderId': senderId,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'unreadCountMap': unread,
      });
    });
  }

  Future<void> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required String text,
  }) async {
    final value = text.trim();
    if (value.isEmpty) return;

    await _writeMessageAndConversation(
      conversationId: conversationId,
      senderId: senderId,
      lastMessageText: value,
      lastMessageType: 'text',
      messageData: {
        'conversationId': conversationId,
        'senderId': senderId,
        'senderName': senderName,
        'senderRole': senderRole,
        'text': value,
        'type': 'text',
        'imageUrl': null,
        'fileUrl': null,
        'fileName': null,
        'fileSize': null,
        'mimeType': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'isDeleted': false,
      },
    );
  }

  Future<String> _uploadChatFile({
    required String conversationId,
    required String senderId,
    required File file,
    required String folder,
    String? customName,
    void Function(double progress)? onProgress,
  }) async {
    final ext = p.extension(file.path);
    final filename =
        customName ??
        '${DateTime.now().millisecondsSinceEpoch}_${senderId}${ext.isNotEmpty ? ext : ''}';

    final ref = _storage
        .ref()
        .child('chat_uploads')
        .child(conversationId)
        .child(folder)
        .child(filename);

    final metadata = SettableMetadata(
      contentType: _guessMimeType(ext),
    );

    final uploadTask = ref.putFile(file, metadata);

    uploadTask.snapshotEvents.listen((snapshot) {
      final total = snapshot.totalBytes;
      final sent = snapshot.bytesTransferred;
      if (total > 0) {
        onProgress?.call((sent / total).clamp(0, 1));
      }
    });

    await uploadTask;
    return ref.getDownloadURL();
  }

  String _guessMimeType(String ext) {
    switch (ext.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.pdf':
        return 'application/pdf';
      case '.doc':
        return 'application/msword';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case '.zip':
        return 'application/zip';
      case '.txt':
        return 'text/plain';
      default:
        return 'application/octet-stream';
    }
  }

Future<void> sendImageMessage({
  required String conversationId,
  required String senderId,
  required String senderName,
  required String senderRole,
  required File imageFile,
  String? caption,
  void Function(double progress)? onProgress,
}) async {
  final imageUrl = await _uploadChatFile(
    conversationId: conversationId,
    senderId: senderId,
    file: imageFile,
    folder: 'images',
    onProgress: onProgress,
  );

  final text = (caption ?? '').trim();

  await _writeMessageAndConversation(
    conversationId: conversationId,
    senderId: senderId,
    lastMessageText: text.isNotEmpty ? text : 'Đã gửi một hình ảnh',
    lastMessageType: 'image',
    messageData: {
      'conversationId': conversationId,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'text': text,
      'type': 'image',
      'imageUrl': imageUrl,
      'fileUrl': imageUrl,
      'fileName': p.basename(imageFile.path),
      'fileSize': await imageFile.length(),
      'mimeType': _guessMimeType(p.extension(imageFile.path)),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'isDeleted': false,
    },
  );
}

Future<void> sendFileMessage({
  required String conversationId,
  required String senderId,
  required String senderName,
  required String senderRole,
  required File file,
  String? customFileName,
  void Function(double progress)? onProgress,
}) async {
  final fileUrl = await _uploadChatFile(
    conversationId: conversationId,
    senderId: senderId,
    file: file,
    folder: 'files',
    customName: customFileName,
    onProgress: onProgress,
  );

  final actualFileName =
      (customFileName?.trim().isNotEmpty == true)
          ? customFileName!.trim()
          : p.basename(file.path);

  await _writeMessageAndConversation(
    conversationId: conversationId,
    senderId: senderId,
    lastMessageText: actualFileName,
    lastMessageType: 'file',
    messageData: {
      'conversationId': conversationId,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'text': actualFileName,
      'type': 'file',
      'imageUrl': null,
      'fileUrl': fileUrl,
      'fileName': actualFileName,
      'fileSize': await file.length(),
      'mimeType': _guessMimeType(p.extension(actualFileName)),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'isDeleted': false,
    },
  );
}

  // ───────────────────────────── Conversation state ───────────────────────────

  Future<void> markConversationAsRead(
    String conversationId,
    String userId,
  ) async {
    try {
      await convCol.doc(conversationId).update({
        'unreadCountMap.$userId': 0,
      });
    } catch (_) {}
  }

  Future<String> clearConversationForUser({
    required String conversationId,
    required String userId,
  }) async {
    try {
      final convRef = convCol.doc(conversationId);
      final snap = await convRef.get();

      if (!snap.exists) return 'Lỗi: Cuộc trò chuyện không tồn tại';

      final memberIds = List<String>.from(snap.data()?['memberIds'] ?? []);
      if (!memberIds.contains(userId)) {
        return 'Lỗi: Bạn không phải thành viên cuộc trò chuyện';
      }

      await convRef.update({
        'clearedAtMap.$userId': FieldValue.serverTimestamp(),
        'unreadCountMap.$userId': 0,
      });

      return 'Đã xóa lịch sử chat';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> closeConversation({
    required String conversationId,
    required String actorId,
    required String actorName,
  }) async {
    try {
      final convRef = convCol.doc(conversationId);
      final snap = await convRef.get();

      if (!snap.exists) return 'Lỗi: Cuộc trò chuyện không tồn tại';

      final d = snap.data()!;
      if ((d['type'] as String?) != 'group') {
        return 'Lỗi: Chỉ có thể đóng nhóm chat';
      }

      final adminIds = List<String>.from(d['adminIds'] ?? []);
      if (!adminIds.contains(actorId)) {
        return 'Lỗi: Chỉ admin nhóm mới có thể đóng nhóm';
      }

      if (!((d['isActive'] as bool?) ?? true)) {
        return 'Lỗi: Nhóm đã đóng rồi';
      }

      final now = FieldValue.serverTimestamp();
      final batch = db.batch();

      batch.update(convRef, {
        'isActive': false,
        'updatedAt': now,
      });

      batch.set(
        convRef.collection(msgCollection).doc(),
        systemMsg(
          text: '$actorName đã đóng nhóm',
          actorId: actorId,
          actorName: actorName,
          now: now,
          seenBy: [actorId],
        ),
      );

      await batch.commit();
      return 'Đã đóng nhóm';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  // ─────────────────────────────── Streaming APIs ─────────────────────────────

  Stream<List<Conversation>> getConversationsStreamForUser(String userId) {
    return convCol
        .where('memberIds', arrayContains: userId)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => Conversation.fromDoc(doc))
              .where((c) => c.isVisibleToUser(userId))
              .toList(),
        );
  }

  Stream<List<ChatMessage>> getMessagesStream(
    String conversationId, {
    DateTime? clearedAt,
  }) {
    Query<Map<String, dynamic>> query =
        msgCol(conversationId).orderBy('createdAt');

    if (clearedAt != null) {
      query = query.where(
        'createdAt',
        isGreaterThan: Timestamp.fromDate(clearedAt),
      );
    }

    return query.snapshots().map(
          (snap) => snap.docs.map((doc) => ChatMessage.fromDoc(doc)).toList(),
        );
  }

  Stream<Conversation?> getConversationStream(String conversationId) {
    return convCol.doc(conversationId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return Conversation.fromDoc(snap);
    });
  }

  Future<void> markMessageSeen(
    String conversationId,
    String messageId,
    String userId,
  ) async {
    try {
      await msgCol(conversationId).doc(messageId).update({
        'seenBy': FieldValue.arrayUnion([userId]),
      });
    } catch (_) {}
  }
}