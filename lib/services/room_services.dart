import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:homestay/services/branch_services.dart';

class RoomService {
  final CollectionReference _roomRef =
      FirebaseFirestore.instance.collection('rooms');
  final BranchService _branchService = BranchService();

  // ─── CREATE ────────────────────────────────────────────────────────────────

  Future<String> createRoom({
    String? imgUrl,
    required String branchId,
    required String name,
    required String floor,
    required String roomType,
    required String genderType, // 'Nam' | 'Nữ' | 'Hỗn hợp'
    int bedQuantity = 0,
    int availableBeds = 0,
    required String createdBy,
  }) async {
    String res = "Đã xảy ra lỗi";
    try {
      if (branchId.isEmpty ||
          name.isEmpty ||
          floor.isEmpty ||
          roomType.isEmpty ||
          genderType.isEmpty ||
          createdBy.isEmpty) {
        res = "Vui lòng điền đầy đủ thông tin";
      } else {
        if (!_validGenderTypes.contains(genderType)) {
          return "Loại giới tính không hợp lệ. Chọn: Nam, Nữ hoặc Hỗn hợp";
        }

        DocumentReference docRef = await _roomRef.add({
          'branchId': branchId,
          'name': name,
          'imgUrl': imgUrl ?? '',
          'floor': floor,
          'roomType': roomType,
          'genderType': genderType,
          'bedQuantity': bedQuantity,
          'availableBeds': availableBeds,
          'createdBy': createdBy,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await _branchService.updateRoomQuantity(branchId);
        res = "Tạo phòng thành công với ID: ${docRef.id}";
      }
    } catch (e) {
      res = "Lỗi tạo phòng: ${e.toString()}";
    }
    return res;
  }

  // ─── READ ──────────────────────────────────────────────────────────────────

  Stream<QuerySnapshot> getRoomsByBranch(String branchId) {
    return _roomRef
        .where('branchId', isEqualTo: branchId)
        .snapshots();
  }

  Stream<QuerySnapshot> getAllRooms() {
    return _roomRef.orderBy('createdAt', descending: true).snapshots();
  }

  // Lọc phòng theo giới tính trong một chi nhánh
  Stream<QuerySnapshot> getRoomsByGender(String branchId, String genderType) {
    return _roomRef
        .where('branchId', isEqualTo: branchId)
        .where('genderType', isEqualTo: genderType)
        .snapshots();
  }

  // ─── UPDATE ────────────────────────────────────────────────────────────────

  Future<String> updateRoom(String id, Map<String, dynamic> data) async {
    String res = "Đã xảy ra lỗi";
    try {
      // Ngăn cập nhật averagePrice nếu vô tình truyền vào
      data.remove('averagePrice');

      // Validate genderType nếu có trong payload
      if (data.containsKey('genderType') &&
          !_validGenderTypes.contains(data['genderType'])) {
        return "Loại giới tính không hợp lệ. Chọn: Nam, Nữ hoặc Hỗn hợp";
      }

      await _roomRef.doc(id).update(data);
      res = "Cập nhật phòng thành công";
    } catch (e) {
      res = "Lỗi cập nhật phòng: ${e.toString()}";
    }
    return res;
  }

  // ─── DELETE ────────────────────────────────────────────────────────────────

  Future<String> deleteRoom(String id) async {
    String res = "Đã xảy ra lỗi";
    try {
      final DocumentSnapshot roomDoc = await _roomRef.doc(id).get();

      if (!roomDoc.exists) {
        return "Phòng không tồn tại";
      }

      final Map<String, dynamic> roomData =
          roomDoc.data() as Map<String, dynamic>;
      final String branchId = roomData['branchId'];

      final QuerySnapshot bedSnapshot = await FirebaseFirestore.instance
          .collection('beds')
          .where('roomId', isEqualTo: id)
          .get();

      final bool hasRentedBeds = bedSnapshot.docs.any((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final String status = (data['status'] ?? 'Trống').toString().trim();

        return status != 'Trống';
      });

      if (hasRentedBeds) {
        return "Không thể xóa phòng vì có ít nhất 1 giường đang được thuê hoặc sử dụng";
      }

      final WriteBatch batch = FirebaseFirestore.instance.batch();

      for (final bedDoc in bedSnapshot.docs) {
        final toolsSnap = await FirebaseFirestore.instance
            .collection('tools')
            .where('bedId', isEqualTo: bedDoc.id)
            .get();
        for (final toolDoc in toolsSnap.docs) {
          batch.update(toolDoc.reference, {'bedId': null});
        }
        batch.delete(bedDoc.reference);
      }

      final roomToolsSnap = await FirebaseFirestore.instance
          .collection('tools')
          .where('roomId', isEqualTo: id)
          .get();
      for (final toolDoc in roomToolsSnap.docs) {
        batch.update(toolDoc.reference, {'roomId': null, 'bedId': null});
      }

      batch.delete(_roomRef.doc(id));

      await batch.commit();

      await _branchService.updateRoomQuantity(branchId);

      res = "Xóa phòng và ${bedSnapshot.docs.length} giường thành công";
    } catch (e) {
      res = "Lỗi xóa phòng: ${e.toString()}";
    }
    return res;
  }
  // ─── BED SYNC ──────────────────────────────────────────────────────────────

  Future<String> updateAvailableBeds(String roomId) async {
    String res = "Đã xảy ra lỗi";
    try {
      final QuerySnapshot availableSnapshot = await FirebaseFirestore.instance
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .where('status', isEqualTo: 'Trống')
          .get();

      final int availableBedsCount = availableSnapshot.docs.length;

      final QuerySnapshot totalSnapshot = await FirebaseFirestore.instance
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();

      final int totalBedsCount = totalSnapshot.docs.length;

      await _roomRef.doc(roomId).update({
        'availableBeds': availableBedsCount,
        'bedQuantity': totalBedsCount,
      });

      res =
          "Cập nhật số lượng giường thành công: $availableBedsCount/$totalBedsCount";
    } catch (e) {
      res = "Lỗi cập nhật số lượng giường: ${e.toString()}";
    }
    return res;
  }

  // ─── CONSTANTS ─────────────────────────────────────────────────────────────

  static const List<String> _validGenderTypes = ['Nam', 'Nữ', 'Hỗn hợp'];

  /// Danh sách giới tính dùng cho UI (dropdown, filter, v.v.)
  static const List<Map<String, String>> genderTypeOptions = [
    {'value': 'Nam', 'label': 'Phòng Nam', 'icon': 'male'},
    {'value': 'Nữ', 'label': 'Phòng Nữ', 'icon': 'female'},
    {'value': 'Hỗn hợp', 'label': 'Hỗn hợp', 'icon': 'people'},
  ];
}