import 'package:cloud_firestore/cloud_firestore.dart';

class BranchService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get branchRef =>
      _firestore.collection('branches');

  CollectionReference<Map<String, dynamic>> get roomRef =>
      _firestore.collection('rooms');

  CollectionReference<Map<String, dynamic>> get bedRef =>
      _firestore.collection('beds');

  CollectionReference<Map<String, dynamic>> get toolRef =>
      _firestore.collection('tools');

  String _normalize(dynamic value) => (value ?? '').toString().trim();

  int _normalizeInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  Future<String> createBranch({
    String? imgUrl,
    required String name,
    required String address,
    required String roomType,
    int roomQuantity = 0,
    required String status,
    String? phone,
    required String createdBy,
    String? currentAdminId,
    String? currentAdminName,
  }) async {
    try {
      final normalizedName = _normalize(name);
      final normalizedAddress = _normalize(address);
      final normalizedRoomType = _normalize(roomType);
      final normalizedStatus = _normalize(status);
      final normalizedPhone = _normalize(phone);
      final normalizedCreatedBy = _normalize(createdBy);
      final normalizedAdminId = _normalize(currentAdminId);
      final normalizedAdminName = _normalize(currentAdminName);

      if (normalizedName.isEmpty ||
          normalizedAddress.isEmpty ||
          normalizedRoomType.isEmpty ||
          normalizedStatus.isEmpty ||
          normalizedCreatedBy.isEmpty) {
        return 'Vui lòng điền đầy đủ thông tin';
      }

      if (normalizedAdminId.isNotEmpty && normalizedAdminName.isEmpty) {
        return 'Thiếu tên admin hiện tại của chi nhánh';
      }

      if (normalizedAdminId.isEmpty && normalizedAdminName.isNotEmpty) {
        return 'Thiếu mã admin hiện tại của chi nhánh';
      }

      final docRef = await branchRef.add({
        'imgUrl': _normalize(imgUrl),
        'name': normalizedName,
        'address': normalizedAddress,
        'roomType': normalizedRoomType,
        'roomQuantity': roomQuantity < 0 ? 0 : roomQuantity,
        'status': normalizedStatus,
        'phone': normalizedPhone,
        'currentAdminId': normalizedAdminId,
        'currentAdminName': normalizedAdminName,
        'createdBy': normalizedCreatedBy,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': normalizedCreatedBy,
      });

      return 'Tạo chi nhánh thành công với ID: ${docRef.id}';
    } catch (e) {
      return 'Lỗi tạo chi nhánh: $e';
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getAllBranches() {
    return branchRef.orderBy('createdAt', descending: true).snapshots();
  }

  Future<String> updateBranch(
    String id,
    Map<String, dynamic> data,
  ) async {
    try {
      final branchId = _normalize(id);
      if (branchId.isEmpty) {
        return 'Lỗi: ID chi nhánh không hợp lệ';
      }

      final payload = <String, dynamic>{};

      if (data.containsKey('imgUrl')) {
        payload['imgUrl'] = _normalize(data['imgUrl']);
      }

      if (data.containsKey('name')) {
        final value = _normalize(data['name']);
        if (value.isEmpty) return 'Tên chi nhánh không được để trống';
        payload['name'] = value;
      }

      if (data.containsKey('address')) {
        final value = _normalize(data['address']);
        if (value.isEmpty) return 'Địa chỉ không được để trống';
        payload['address'] = value;
      }

      if (data.containsKey('roomType')) {
        final value = _normalize(data['roomType']);
        if (value.isEmpty) return 'Loại phòng không được để trống';
        payload['roomType'] = value;
      }

      if (data.containsKey('roomQuantity')) {
        payload['roomQuantity'] =
            _normalizeInt(data['roomQuantity'], fallback: 0) < 0
                ? 0
                : _normalizeInt(data['roomQuantity'], fallback: 0);
      }

      if (data.containsKey('status')) {
        final value = _normalize(data['status']);
        if (value.isEmpty) return 'Trạng thái không được để trống';
        payload['status'] = value;
      }

      if (data.containsKey('phone')) {
        payload['phone'] = _normalize(data['phone']);
      }

      final hasCurrentAdminId = data.containsKey('currentAdminId');
      final hasCurrentAdminName = data.containsKey('currentAdminName');

      if (hasCurrentAdminId || hasCurrentAdminName) {
        final adminId = _normalize(data['currentAdminId']);
        final adminName = _normalize(data['currentAdminName']);

        if (adminId.isNotEmpty && adminName.isEmpty) {
          return 'Thiếu tên admin hiện tại của chi nhánh';
        }

        if (adminId.isEmpty && adminName.isNotEmpty) {
          return 'Thiếu mã admin hiện tại của chi nhánh';
        }

        payload['currentAdminId'] = adminId;
        payload['currentAdminName'] = adminName;
      }

      if (data.containsKey('updatedBy')) {
        payload['updatedBy'] = _normalize(data['updatedBy']);
      }

      payload['updatedAt'] = FieldValue.serverTimestamp();

      await branchRef.doc(branchId).update(payload);
      return 'Cập nhật chi nhánh thành công';
    } catch (e) {
      return 'Lỗi cập nhật chi nhánh: $e';
    }
  }

  Future<String> deleteBranch(String id) async {
    try {
      final branchId = _normalize(id);
      if (branchId.isEmpty) {
        return 'Lỗi: ID chi nhánh không hợp lệ';
      }

      final roomSnapshot =
          await roomRef.where('branchId', isEqualTo: branchId).get();

      for (final roomDoc in roomSnapshot.docs) {
        final bedSnapshot =
            await bedRef.where('roomId', isEqualTo: roomDoc.id).get();

        final hasRentedBeds = bedSnapshot.docs.any((doc) {
          final data = doc.data();
          final status = (data['status'] ?? 'Trống').toString().trim();
          return status != 'Trống';
        });

        if (hasRentedBeds) {
          return 'Không thể xóa chi nhánh vì có ít nhất 1 giường đang được thuê';
        }
      }

      WriteBatch batch = _firestore.batch();
      int opCount = 0;

      Future<void> flushIfNeeded() async {
        if (opCount >= 400) {
          await batch.commit();
          batch = _firestore.batch();
          opCount = 0;
        }
      }

      for (final roomDoc in roomSnapshot.docs) {
        final bedSnapshot =
            await bedRef.where('roomId', isEqualTo: roomDoc.id).get();

        for (final bedDoc in bedSnapshot.docs) {
          final toolsWithBed =
              await toolRef.where('bedId', isEqualTo: bedDoc.id).get();

          for (final toolDoc in toolsWithBed.docs) {
            batch.update(toolDoc.reference, {
              'bedId': null,
            });
            opCount++;
            await flushIfNeeded();
          }

          batch.delete(bedDoc.reference);
          opCount++;
          await flushIfNeeded();
        }

        final toolsWithRoom =
            await toolRef.where('roomId', isEqualTo: roomDoc.id).get();

        for (final toolDoc in toolsWithRoom.docs) {
          batch.update(toolDoc.reference, {
            'roomId': null,
            'bedId': null,
          });
          opCount++;
          await flushIfNeeded();
        }

        batch.delete(roomDoc.reference);
        opCount++;
        await flushIfNeeded();
      }

      final toolsWithBranch = await toolRef
          .where('branchId', isEqualTo: branchId)
          .where('roomId', isNull: true)
          .get();

      for (final toolDoc in toolsWithBranch.docs) {
        batch.update(toolDoc.reference, {
          'branchId': null,
        });
        opCount++;
        await flushIfNeeded();
      }

      batch.delete(branchRef.doc(branchId));
      await batch.commit();

      return 'Xóa chi nhánh thành công';
    } catch (e) {
      return 'Lỗi xóa chi nhánh: $e';
    }
  }

  Future<String> updateRoomQuantity(String branchId) async {
    try {
      final normalizedBranchId = _normalize(branchId);
      if (normalizedBranchId.isEmpty) {
        return 'Lỗi: ID chi nhánh không hợp lệ';
      }

      final roomSnapshot =
          await roomRef.where('branchId', isEqualTo: normalizedBranchId).get();

      final int actualRoomCount = roomSnapshot.docs.length;

      await branchRef.doc(normalizedBranchId).update({
        'roomQuantity': actualRoomCount,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return 'Cập nhật số lượng phòng thành công: $actualRoomCount phòng';
    } catch (e) {
      return 'Lỗi cập nhật số lượng phòng: $e';
    }
  }
}