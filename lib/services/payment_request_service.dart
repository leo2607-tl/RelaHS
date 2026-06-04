import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'package:homestay/models/payment_request.dart';
import 'package:homestay/services/monthly_billing_service.dart';

class PaymentRequestService {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  final _billing = MonthlyBillingService();
  static const _col = 'payment_requests';

  /// Tạo yêu cầu xác nhận thanh toán, upload ảnh xác thực lên Storage trước.
  Future<String> createPaymentRequest({
    required String billId,
    required String monthKey,
    required String userId,
    required String userName,
    required String branchId,
    required String branchName,
    required String roomId,
    required String roomName,
    required String bedId,
    required String bedCode,
    required double bedRentPrice,
    required double serviceAmount,
    required List<File> proofImages,
  }) async {
    if (proofImages.isEmpty) return 'Lỗi: Cần ít nhất 1 ảnh xác thực';

    try {
      // Kiểm tra đã có yêu cầu pending cho bill này chưa
      final snap = await _db
          .collection(_col)
          .where('userId', isEqualTo: userId)
          .get();
      final hasPending = snap.docs.any((d) {
        final data = d.data();
        return data['billId'] == billId && data['status'] == 'pending';
      });
      if (hasPending) {
        return 'Lỗi: Bạn đã có yêu cầu đang chờ xử lý cho bill này';
      }

      // Tạo doc reference trước để lấy ID dùng cho path Storage
      final docRef = _db.collection(_col).doc();
      final requestId = docRef.id;

      // Upload từng ảnh
      final imageUrls = <String>[];
      for (int i = 0; i < proofImages.length; i++) {
        final ref = _storage
            .ref()
            .child('payment_proofs/$requestId/image${i + 1}.jpg');
        await ref.putFile(
          proofImages[i],
          SettableMetadata(contentType: 'image/jpeg'),
        );
        imageUrls.add(await ref.getDownloadURL());
      }

      final now = FieldValue.serverTimestamp();
      await docRef.set({
        'billId': billId,
        'monthKey': monthKey,
        'userId': userId,
        'userName': userName,
        'branchId': branchId,
        'branchName': branchName,
        'roomId': roomId,
        'roomName': roomName,
        'bedId': bedId,
        'bedCode': bedCode,
        'bedRentPrice': bedRentPrice,
        'serviceAmount': serviceAmount,
        'totalAmount': serviceAmount + bedRentPrice,
        'proofImageUrls': imageUrls,
        'status': 'pending',
        'rejectionNote': '',
        'resolvedBy': null,
        'resolvedAt': null,
        'createdAt': now,
        'updatedAt': now,
      });

      return 'Đã gửi yêu cầu xác nhận thanh toán thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  /// Stream tất cả yêu cầu của một user, sắp xếp mới nhất trước (client-side).
  Stream<List<PaymentRequest>> getMyPaymentRequests(String userId) {
    return _db
        .collection(_col)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list =
          snap.docs.map((doc) => PaymentRequest.fromDoc(doc)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Stream tất cả yêu cầu (admin), có thể lọc theo status. Client-side sort.
  Stream<List<PaymentRequest>> getAllRequests({String? status}) {
    Query<Map<String, dynamic>> query = _db.collection(_col);
    if (status != null && status.isNotEmpty) {
      query = query.where('status', isEqualTo: status);
    }
    return query.snapshots().map((snap) {
      final list =
          snap.docs.map((doc) => PaymentRequest.fromDoc(doc)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Admin xác nhận thanh toán: cập nhật bill + request.
  Future<String> approveRequest(String requestId) async {
    try {
      final docRef = _db.collection(_col).doc(requestId);
      final snap = await docRef.get();
      if (!snap.exists) return 'Lỗi: Yêu cầu không tồn tại';

      final data = snap.data()!;
      if ((data['status'] ?? '') != 'pending') {
        return 'Lỗi: Yêu cầu đã được xử lý rồi';
      }

      final billId = (data['billId'] ?? '').toString();
      final userId = (data['userId'] ?? '').toString();
      final adminId = FirebaseAuth.instance.currentUser?.uid ?? '';

      // Đánh dấu paid trong monthly_bills
      final billResult =
          await _billing.markUserPayment(billId, userId, paid: true);
      if (billResult.startsWith('Lỗi')) return billResult;

      await docRef.update({
        'status': 'approved',
        'resolvedBy': adminId,
        'resolvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return 'Đã xác nhận thanh toán thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  /// Admin từ chối yêu cầu kèm lý do.
  Future<String> rejectRequest(String requestId, String note) async {
    if (note.trim().isEmpty) return 'Lỗi: Vui lòng nhập lý do từ chối';
    try {
      final docRef = _db.collection(_col).doc(requestId);
      final snap = await docRef.get();
      if (!snap.exists) return 'Lỗi: Yêu cầu không tồn tại';

      if ((snap.data()!['status'] ?? '') != 'pending') {
        return 'Lỗi: Yêu cầu đã được xử lý rồi';
      }

      final adminId = FirebaseAuth.instance.currentUser?.uid ?? '';

      await docRef.update({
        'status': 'rejected',
        'rejectionNote': note.trim(),
        'resolvedBy': adminId,
        'resolvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return 'Đã từ chối yêu cầu';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }
}
