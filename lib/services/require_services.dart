import 'package:cloud_firestore/cloud_firestore.dart';

class RequireService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _collection = 'bed_change_requests';

  Future<String> createRequest({
    required String userId,
    required String userName,
    required String branchId,
    required String branchName,
    required String roomId,
    required String roomName,
    required String bedId,
    required String bedName,
    String note = '',
  }) async {
    try {
      final existing = await _db
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .where('bedId', isEqualTo: bedId)
          .where('status', isEqualTo: 'pending')
          .get();

      if (existing.docs.isNotEmpty) {
        return 'Bạn đã có yêu cầu đang chờ duyệt cho giường này';
      }

      await _db.collection(_collection).add({
        'userId': userId,
        'userName': userName,
        'branchId': branchId,
        'branchName': branchName,
        'roomId': roomId,
        'roomName': roomName,
        'bedId': bedId,
        'bedName': bedName,
        'note': note.trim(),
        'status': 'pending',
        'adminNote': null,
        'resolvedBy': null,
        'resolvedAt': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _db.collection('notifications').add({
        'userId': userId,
        'title': 'Yêu cầu đổi giường đã được gửi',
        'body': 'Yêu cầu đổi sang giường $bedName (phòng $roomName) của bạn đã được gửi đến admin. Vui lòng chờ phê duyệt.',
        'type': 'bed_change_submitted',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return 'Yêu cầu đã được gửi thành công';
    } catch (e) {
      return 'Lỗi gửi yêu cầu: $e';
    }
  }

  Stream<QuerySnapshot> getAllRequestsStream() {
    return _db
        .collection(_collection)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getRequestsByStatusStream(String status) {
    return _db
        .collection(_collection)
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot> getUserRequestsStream(String userId) {
    return _db
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

Future<String> approveRequest(String requestId, String adminId) async {
  try {
    final reqRef = _db.collection(_collection).doc(requestId);
    final reqDoc = await reqRef.get();

    if (!reqDoc.exists) return 'Lỗi: Yêu cầu không tồn tại';

    final data = reqDoc.data() as Map<String, dynamic>;
    if (data['status'] != 'pending') {
      return 'Lỗi: Yêu cầu đã được xử lý';
    }

    final userId = (data['userId'] ?? '').toString();
    final branchId = (data['branchId'] ?? '').toString();
    final roomId = (data['roomId'] ?? '').toString();
    final bedId = (data['bedId'] ?? '').toString();
    final bedName = (data['bedName'] ?? '').toString();
    final roomName = (data['roomName'] ?? '').toString();

    if (userId.isEmpty || roomId.isEmpty || bedId.isEmpty) {
      return 'Lỗi: Dữ liệu yêu cầu không hợp lệ';
    }

    // 1) Kiểm tra giường đích còn tồn tại không
    final newBedRef = _db.collection('beds').doc(bedId);
    final newBedDoc = await newBedRef.get();

    if (!newBedDoc.exists) {
      await reqRef.update({
        'status': 'rejected',
        'adminNote': 'Giường được yêu cầu không còn tồn tại trong hệ thống.',
        'resolvedBy': adminId,
        'resolvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _db.collection('notifications').add({
        'userId': userId,
        'title': 'Yêu cầu đổi giường không thể xử lý',
        'body':
            'Yêu cầu đổi sang giường $bedName (phòng $roomName) không thể xử lý vì giường này không còn tồn tại.',
        'type': 'bed_change_rejected',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return 'Không thể chấp nhận: giường này đã không còn trong hệ thống';
    }

    final newBedData = newBedDoc.data() as Map<String, dynamic>;
    final newBedStatus = (newBedData['status'] ?? '').toString().trim();
    final newBedRoomId = (newBedData['roomId'] ?? '').toString().trim();

    // 2) Kiểm tra giường còn trống không
    if (newBedStatus != 'Trống') {
      await reqRef.update({
        'status': 'rejected',
        'adminNote': 'Giường được yêu cầu hiện không còn trống.',
        'resolvedBy': adminId,
        'resolvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _db.collection('notifications').add({
        'userId': userId,
        'title': 'Yêu cầu đổi giường không thể xử lý',
        'body':
            'Yêu cầu đổi sang giường $bedName không thể xử lý vì giường này hiện không còn trống.',
        'type': 'bed_change_rejected',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return 'Không thể chấp nhận: giường này hiện không còn trống';
    }

    // 3) Đồng bộ roomId thực tế theo bed hiện tại, tránh dùng dữ liệu request cũ nếu cần
    final finalRoomId = newBedRoomId.isNotEmpty ? newBedRoomId : roomId;

    // Fetch user to find old bed assignment
    final userDoc = await _db.collection('user').doc(userId).get();
    final userData = userDoc.data() ?? {};
    final oldBedId = (userData['bedId'] ?? '').toString().trim();
    final oldRoomId = (userData['roomId'] ?? '').toString().trim();

    // Fetch old bed's roomId in case it differs from user's stored roomId
    String oldBedRoomId = oldRoomId;
    if (oldBedId.isNotEmpty && oldBedId != bedId) {
      final oldBedDoc = await _db.collection('beds').doc(oldBedId).get();
      if (oldBedDoc.exists) {
        oldBedRoomId =
            ((oldBedDoc.data() ?? {})['roomId'] ?? '').toString().trim();
      }
    }

    final batch = _db.batch();

    batch.update(_db.collection('user').doc(userId), {
      'branchId': branchId,
      'roomId': finalRoomId,
      'bedId': bedId,
      'updateAt': FieldValue.serverTimestamp(),
    });

    batch.update(reqRef, {
      'status': 'approved',
      'adminNote': null,
      'resolvedBy': adminId,
      'resolvedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.update(newBedRef, {
      'status': 'Đã thuê',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (oldBedId.isNotEmpty && oldBedId != bedId) {
      final oldBedRef = _db.collection('beds').doc(oldBedId);
      final oldBedDoc = await oldBedRef.get();

      if (oldBedDoc.exists) {
        batch.update(oldBedRef, {
          'status': 'Trống',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    await batch.commit();

    await _updateRoomAvailableBeds(finalRoomId);
    if (oldBedRoomId.isNotEmpty && oldBedRoomId != finalRoomId) {
      await _updateRoomAvailableBeds(oldBedRoomId);
    }

    await _db.collection('notifications').add({
      'userId': userId,
      'title': 'Yêu cầu đổi giường đã được duyệt',
      'body':
          'Yêu cầu đổi sang giường $bedName (phòng $roomName) của bạn đã được admin chấp nhận.',
      'type': 'bed_change_approved',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return 'Đã chấp nhận yêu cầu';
  } catch (e) {
    return 'Lỗi xử lý yêu cầu: $e';
  }
}

  Future<void> _updateRoomAvailableBeds(String roomId) async {
    try {
      final availSnap = await _db
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .where('status', isEqualTo: 'Trống')
          .get();
      final totalSnap = await _db
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();
      await _db.collection('rooms').doc(roomId).update({
        'availableBeds': availSnap.docs.length,
        'bedQuantity': totalSnap.docs.length,
      });
    } catch (_) {}
  }

  Future<String> rejectRequest(
    String requestId,
    String adminId, {
    String adminNote = '',
  }) async {
    try {
      final doc = await _db.collection(_collection).doc(requestId).get();
      if (!doc.exists) return 'Lỗi: Yêu cầu không tồn tại';

      final data = doc.data() as Map<String, dynamic>;
      if (data['status'] != 'pending') return 'Lỗi: Yêu cầu đã được xử lý';

      await _db.collection(_collection).doc(requestId).update({
        'status': 'rejected',
        'adminNote': adminNote.trim(),
        'resolvedBy': adminId,
        'resolvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return 'Đã từ chối yêu cầu';
    } catch (e) {
      return 'Lỗi xử lý yêu cầu: $e';
    }
  }
}
