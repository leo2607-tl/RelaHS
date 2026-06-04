import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:homestay/models/monthly_bill.dart';

class MonthlyBillingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String _collection = 'monthly_bills';
  static const String _userCollection = 'user';
  static const String _roomCollection = 'rooms';
  static const String _bedCollection = 'beds';

  // ─── createDraftMonthlyServiceBill ─────────────────────────────────────────

  Future<String> createDraftMonthlyServiceBill({
    required String branchId,
    required String branchName,
    required String monthKey,
    required List<Map<String, dynamic>> services,
  }) async {
    if (branchId.trim().isEmpty) return 'Lỗi: Vui lòng chọn cơ sở';

    final monthRegex = RegExp(r'^\d{4}-\d{2}$');
    if (!monthRegex.hasMatch(monthKey)) {
      return 'Lỗi: monthKey không hợp lệ — định dạng phải là YYYY-MM (vd: 2026-04)';
    }

    if (services.isEmpty) return 'Lỗi: Vui lòng thêm ít nhất 1 dịch vụ';

    for (int i = 0; i < services.length; i++) {
      final s = services[i];
      final name = (s['name'] ?? '').toString().trim();
      final type = (s['type'] ?? '').toString().trim();
      final amount = (s['amount'] as num?)?.toDouble() ?? 0.0;
      final appliedUserIds = List<String>.from(s['appliedUserIds'] ?? []);

      if (name.isEmpty) return 'Lỗi: Tên dịch vụ ${i + 1} không được để trống';
      if (amount <= 0) return 'Lỗi: Số tiền dịch vụ "$name" phải lớn hơn 0';
      if (type != 'shared' && type != 'direct') {
        return 'Lỗi: Loại dịch vụ "$name" không hợp lệ (shared hoặc direct)';
      }
      if (type == 'direct' && appliedUserIds.isEmpty) {
        return 'Lỗi: Dịch vụ riêng "$name" phải có ít nhất 1 người áp dụng';
      }
    }

    try {
      // Kiểm tra trùng bill (bỏ qua cancelled)
      final existing = await _db
          .collection(_collection)
          .where('branchId', isEqualTo: branchId.trim())
          .where('monthKey', isEqualTo: monthKey)
          .get();

      final hasActive =
          existing.docs.any((d) => (d.data()['status'] ?? '') != 'cancelled');
      if (hasActive) {
        return 'Lỗi: Bill tháng $monthKey cho cơ sở này đã tồn tại';
      }

      // Snapshot user hợp lệ
      final usersSnap = await _db
          .collection(_userCollection)
          .where('branchId', isEqualTo: branchId.trim())
          .where('isDisabled', isEqualTo: false)
          .get();

      final eligibleDocs = usersSnap.docs.where((doc) {
        final d = doc.data();
        final rid = (d['roomId'] ?? '').toString().trim();
        final bid = (d['bedId'] ?? '').toString().trim();
        return rid.isNotEmpty && bid.isNotEmpty;
      }).toList();

      final roomIds = eligibleDocs
          .map((d) => (d.data()['roomId'] ?? '').toString().trim())
          .toSet();
      final bedIds = eligibleDocs
          .map((d) => (d.data()['bedId'] ?? '').toString().trim())
          .toSet();

      final roomNameMap = <String, String>{};
      final bedCodeMap = <String, String>{};
      final bedPriceMap = <String, double>{};

      // Fetch room names và bed codes + prices song song
      await Future.wait([
        ...roomIds.map((rid) async {
          final doc = await _db.collection(_roomCollection).doc(rid).get();
          if (doc.exists) {
            roomNameMap[rid] = (doc.data()?['name'] ?? '').toString();
          }
        }),
        ...bedIds.map((bid) async {
          final doc = await _db.collection(_bedCollection).doc(bid).get();
          if (doc.exists) {
            bedCodeMap[bid] = (doc.data()?['bedCode'] ?? '').toString();
            bedPriceMap[bid] =
                (doc.data()?['price'] as num?)?.toDouble() ?? 0.0;
          }
        }),
      ]);

      // Build snapshotUsers với bedPrice
      final snapshotUsers = eligibleDocs.map((doc) {
        final d = doc.data();
        final roomId = (d['roomId'] ?? '').toString().trim();
        final bedId = (d['bedId'] ?? '').toString().trim();
        return SnapshotUser(
          userId: doc.id,
          userName: (d['name'] ?? '').toString(),
          branchId: (d['branchId'] ?? '').toString().trim(),
          roomId: roomId,
          roomName: roomNameMap[roomId] ?? '',
          bedId: bedId,
          bedCode: bedCodeMap[bedId] ?? '',
          bedPrice: bedPriceMap[bedId] ?? 0.0,
        );
      }).toList();

      final snapshotUserIds = snapshotUsers.map((u) => u.userId).toList();
      final snapshotUserIdSet = snapshotUserIds.toSet();
      final eligibleUserCount = snapshotUsers.length;

      // Validate appliedUserIds của direct service
      for (final s in services) {
        final type = (s['type'] ?? '').toString().trim();
        if (type != 'direct') continue;
        final name = (s['name'] ?? '').toString().trim();
        final appliedUserIds = List<String>.from(s['appliedUserIds'] ?? []);
        for (final uid in appliedUserIds) {
          if (!snapshotUserIdSet.contains(uid)) {
            return 'Lỗi: Người dùng trong dịch vụ "$name" không thuộc danh sách user hợp lệ của cơ sở tháng này';
          }
        }
      }

      // Tính userCharges
      final chargesMap = <String, _MutableCharge>{};
      for (final u in snapshotUsers) {
        chargesMap[u.userId] = _MutableCharge(
          userId: u.userId,
          userName: u.userName,
          roomId: u.roomId,
          roomName: u.roomName,
          bedId: u.bedId,
          bedCode: u.bedCode,
          bedRentAmount: u.bedPrice,
        );
      }

      double totalSharedAmount = 0.0;
      double totalDirectAmount = 0.0;
      double totalDirectOriginal = 0.0;

      final normalizedServices = <Map<String, dynamic>>[];

      for (final s in services) {
        final name = (s['name'] ?? '').toString().trim();
        final amount = (s['amount'] as num).toDouble();
        final type = (s['type'] ?? '').toString().trim();
        final appliedUserIds = List<String>.from(s['appliedUserIds'] ?? []);
        final note = (s['note'] ?? '').toString().trim();

        normalizedServices.add({
          'name': name,
          'amount': amount,
          'type': type,
          'appliedUserIds': type == 'direct' ? appliedUserIds : <String>[],
          'note': note,
        });

        if (type == 'shared') {
          totalSharedAmount += amount;
          if (eligibleUserCount > 0) {
            final perUser = amount / eligibleUserCount;
            for (final c in chargesMap.values) {
              c.sharedTotal += perUser;
            }
          }
        } else if (type == 'direct') {
          totalDirectOriginal += amount;
          for (final uid in appliedUserIds) {
            final c = chargesMap[uid];
            if (c != null) {
              c.directTotal += amount;
              totalDirectAmount += amount;
            }
          }
        }
      }

      // finalAmount = sharedTotal + directTotal + bedRentAmount
      final userCharges = chargesMap.values.map((c) {
        final finalAmt = c.sharedTotal + c.directTotal + c.bedRentAmount;
        return {
          'userId': c.userId,
          'userName': c.userName,
          'roomId': c.roomId,
          'roomName': c.roomName,
          'bedId': c.bedId,
          'bedCode': c.bedCode,
          'sharedTotal': c.sharedTotal,
          'directTotal': c.directTotal,
          'bedRentAmount': c.bedRentAmount,
          'finalAmount': finalAmt,
          'paymentStatus': 'unpaid',
          'paidAt': null,
        };
      }).toList();

      final totalBedRentAmount = chargesMap.values
          .fold<double>(0.0, (acc, c) => acc + c.bedRentAmount);

      // totalExpectedCollection = tổng finalAmount của tất cả user (đã bao gồm rent)
      final totalExpectedCollection = chargesMap.values
          .fold<double>(0.0, (acc, c) => acc + c.sharedTotal + c.directTotal + c.bedRentAmount);

      final totalServiceAmount = totalSharedAmount + totalDirectOriginal;

      final uid = FirebaseAuth.instance.currentUser?.uid;
      final now = FieldValue.serverTimestamp();

      await _db.collection(_collection).add({
        'branchId': branchId.trim(),
        'branchName': branchName.trim(),
        'monthKey': monthKey,
        'billingDate': now,
        'status': 'draft',
        'services': normalizedServices,
        'snapshotUserIds': snapshotUserIds,
        'snapshotUsers': snapshotUsers.map((u) => u.toMap()).toList(),
        'eligibleUserCount': eligibleUserCount,
        'totalSharedAmount': totalSharedAmount,
        'totalDirectAmount': totalDirectAmount,
        'totalServiceAmount': totalServiceAmount,
        'totalBedRentAmount': totalBedRentAmount,
        'totalExpectedCollection': totalExpectedCollection,
        'userCharges': userCharges,
        'createdBy': uid,
        'createdAt': now,
        'updatedAt': now,
        'finalizedAt': null,
      });

      return 'Đã tạo bill nháp tháng $monthKey thành công (${snapshotUsers.length} người dùng hợp lệ)';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  // ─── finalizeMonthlyServiceBill ─────────────────────────────────────────────

  Future<String> finalizeMonthlyServiceBill(String billId) async {
    try {
      final billRef = _db.collection(_collection).doc(billId);

      return await _db.runTransaction<String>((txn) async {
        final snap = await txn.get(billRef);
        if (!snap.exists) return 'Lỗi: Bill không tồn tại';

        final data = snap.data() as Map<String, dynamic>;
        final status = (data['status'] ?? '').toString();

        if (status == 'finalized') return 'Lỗi: Bill đã được chốt rồi';
        if (status == 'cancelled') return 'Lỗi: Bill đã bị hủy, không thể chốt';
        if (status != 'draft') return 'Lỗi: Trạng thái bill không hợp lệ';

        final eligibleUserCount = (data['eligibleUserCount'] as num?)?.toInt() ?? 0;
        final services = List<dynamic>.from(data['services'] ?? []);

        if (eligibleUserCount == 0) {
          return 'Lỗi: Không thể chốt bill khi không có user hợp lệ';
        }
        if (services.isEmpty) {
          return 'Lỗi: Không thể chốt bill khi chưa có dịch vụ nào';
        }

        txn.update(billRef, {
          'status': 'finalized',
          'finalizedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return 'Đã chốt bill thành công';
      });
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  // ─── getMonthlyBillsByBranch ────────────────────────────────────────────────

  Stream<List<MonthlyBill>> getMonthlyBillsByBranch(
    String branchId, {
    String? status,
  }) {
    Query<Map<String, dynamic>> query =
        _db.collection(_collection).where('branchId', isEqualTo: branchId);

    if (status != null && status.isNotEmpty) {
      query = query.where('status', isEqualTo: status);
    }

    return query
        .orderBy('monthKey', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => MonthlyBill.fromDoc(doc)).toList());
  }

  // ─── getMonthlyBillDetail ───────────────────────────────────────────────────

  Future<MonthlyBill?> getMonthlyBillDetail(String billId) async {
    try {
      final doc = await _db.collection(_collection).doc(billId).get();
      if (!doc.exists) return null;
      return MonthlyBill.fromDoc(doc);
    } catch (_) {
      return null;
    }
  }

  // ─── markUserPayment ───────────────────────────────────────────────────────

  Future<String> markUserPayment(
    String billId,
    String userId, {
    required bool paid,
  }) async {
    try {
      final billRef = _db.collection(_collection).doc(billId);

      return await _db.runTransaction<String>((txn) async {
        final snap = await txn.get(billRef);
        if (!snap.exists) return 'Lỗi: Bill không tồn tại';

        final data = snap.data() as Map<String, dynamic>;
        if ((data['status'] ?? '') != 'finalized') {
          return 'Lỗi: Chỉ có thể cập nhật thanh toán cho bill đã chốt';
        }

        final charges =
            List<Map<String, dynamic>>.from(data['userCharges'] ?? []);
        final idx = charges.indexWhere((c) => c['userId'] == userId);
        if (idx == -1) return 'Lỗi: Không tìm thấy user trong bill';

        // Dùng Timestamp.now() vì FieldValue.serverTimestamp() không hỗ trợ trong array element
        charges[idx] = {
          ...charges[idx],
          'paymentStatus': paid ? 'paid' : 'unpaid',
          'paidAt': paid ? Timestamp.now() : null,
        };

        txn.update(billRef, {
          'userCharges': charges,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return paid
            ? 'Đã đánh dấu thanh toán thành công'
            : 'Đã hủy trạng thái thanh toán';
      });
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  // ─── getMyFinalizedBills ────────────────────────────────────────────────────

  Stream<List<MonthlyBill>> getMyFinalizedBills(String userId) {
    return _db
        .collection(_collection)
        .where('status', isEqualTo: 'finalized')
        .where('snapshotUserIds', arrayContains: userId)
        .snapshots()
        .map((snap) {
      final bills = snap.docs.map((doc) => MonthlyBill.fromDoc(doc)).toList();
      bills.sort((a, b) => b.monthKey.compareTo(a.monthKey));
      return bills;
    });
  }

  // ─── cancelMonthlyBill ──────────────────────────────────────────────────────

  Future<String> cancelMonthlyBill(String billId) async {
    try {
      final billRef = _db.collection(_collection).doc(billId);
      final snap = await billRef.get();

      if (!snap.exists) return 'Lỗi: Bill không tồn tại';
      final status = ((snap.data() ?? {})['status'] ?? '').toString();
      if (status == 'finalized') return 'Lỗi: Không thể hủy bill đã chốt';
      if (status == 'cancelled') return 'Lỗi: Bill đã bị hủy rồi';

      await billRef.update({
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return 'Đã hủy bill';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }
}

// ─── Helper nội bộ ──────────────────────────────────────────────────────────

class _MutableCharge {
  final String userId;
  final String userName;
  final String roomId;
  final String roomName;
  final String bedId;
  final String bedCode;
  final double bedRentAmount;
  double sharedTotal;
  double directTotal;

  _MutableCharge({
    required this.userId,
    required this.userName,
    required this.roomId,
    required this.roomName,
    required this.bedId,
    required this.bedCode,
    required this.bedRentAmount,
    this.sharedTotal = 0.0,
    this.directTotal = 0.0,
  });
}
