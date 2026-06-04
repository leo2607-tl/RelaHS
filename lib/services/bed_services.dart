import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:homestay/services/room_services.dart';

class BedService {
  final CollectionReference _bedRef =
      FirebaseFirestore.instance.collection('beds');
  final RoomService _roomService = RoomService();

  Stream<QuerySnapshot> getBedsByRoom(String roomId) {
    return _bedRef
        .where('roomId', isEqualTo: roomId)
        .snapshots(); 
  }

  Future<String> createBed({
    required String roomId,
    required String branchId,
    required String name,
    required String bedCode,
    required double price,
    String imgUrl = '', 
    String status = 'Trống',
    String description = '',
    required String createdBy,
  }) async {
    String res = "Đã xảy ra lỗi";
    try {
      if (roomId.isEmpty ||
          branchId.isEmpty ||
          name.isEmpty ||
          bedCode.isEmpty ||
          createdBy.isEmpty) {
        res = "Vui lòng điền đầy đủ thông tin";
      } else {
        QuerySnapshot existingBeds = await _bedRef
            .where('roomId', isEqualTo: roomId)
            .where('bedCode', isEqualTo: bedCode)
            .get();

        if (existingBeds.docs.isNotEmpty) {
          res = "Mã giường đã tồn tại trong phòng này";
        } else {
          DocumentReference docRef = await _bedRef.add({
            'roomId': roomId,
            'branchId': branchId,
            'name': name,
            'bedCode': bedCode,
            'price': price,
            'imgUrl': imgUrl,
            'status': status,
            'description': description,
            'createdBy': createdBy,
            'createdAt': FieldValue.serverTimestamp(),
          });

          await _roomService.updateAvailableBeds(roomId);
          res = "Tạo giường thành công với ID: ${docRef.id}";
        }
      }
    } catch (e) {
      res = "Lỗi tạo giường: ${e.toString()}";
    }
    return res;
  }

  Future<String> updateBed({
    required String bedId,
    required Map<String, dynamic> bedData,
  }) async {
    String res = "Đã xảy ra lỗi";
    try {
      await _bedRef.doc(bedId).update(bedData);
      
      if (bedData.containsKey('status') || bedData.containsKey('roomId')) {
        DocumentSnapshot bedDoc = await _bedRef.doc(bedId).get();
        var data = bedDoc.data() as Map<String, dynamic>;
        await _roomService.updateAvailableBeds(data['roomId']);
      }
      
      res = "Cập nhật giường thành công";
    } catch (e) {
      res = "Lỗi cập nhật giường: ${e.toString()}";
    }
    return res;
  }

  Future<String> deleteBed(String bedId) async {
    String res = "Đã xảy ra lỗi";
    try {
      DocumentSnapshot bedDoc = await _bedRef.doc(bedId).get();
      var data = bedDoc.data() as Map<String, dynamic>;
      String roomId = data['roomId'];

      final toolsSnap = await FirebaseFirestore.instance
          .collection('tools')
          .where('bedId', isEqualTo: bedId)
          .get();

      if (toolsSnap.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (final toolDoc in toolsSnap.docs) {
          batch.update(toolDoc.reference, {'bedId': null});
        }
        await batch.commit();
      }

      await _bedRef.doc(bedId).delete();

      await _roomService.updateAvailableBeds(roomId);

      res = "Xóa giường thành công";
    } catch (e) {
      res = "Lỗi xóa giường: ${e.toString()}";
    }
    return res;
  }

  Future<DocumentSnapshot> getBedById(String bedId) async {
    return await _bedRef.doc(bedId).get();
  }

  Future<String> updateBedStatus(String bedId, String status) async {
    String res = "Đã xảy ra lỗi";
    try {
      await _bedRef.doc(bedId).update({
        'status': status,
      });
      
      DocumentSnapshot bedDoc = await _bedRef.doc(bedId).get();
      var data = bedDoc.data() as Map<String, dynamic>;
      await _roomService.updateAvailableBeds(data['roomId']);
      
      res = "Cập nhật trạng thái thành công";
    } catch (e) {
      res = "Lỗi cập nhật trạng thái: ${e.toString()}";
    }
    return res;
  }
}
