import 'package:cloud_firestore/cloud_firestore.dart';

class ToolServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String collectionName = 'tools';

  String? _normalizeNullableId(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed;
  }

  Map<String, dynamic> _sanitizeToolData(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);

    sanitized['branchId'] = _normalizeNullableId(
      sanitized['branchId']?.toString(),
    );

    sanitized['roomId'] = _normalizeNullableId(
      sanitized['roomId']?.toString(),
    );

    sanitized['bedId'] = _normalizeNullableId(
      sanitized['bedId']?.toString(),
    );

    if (sanitized['roomId'] == null) {
      sanitized['bedId'] = null;
    }

    sanitized['name'] = (sanitized['name'] ?? '').toString().trim();
    sanitized['description'] =
        (sanitized['description'] ?? '').toString().trim();
    sanitized['imgUrl'] = (sanitized['imgUrl'] ?? '').toString().trim();

    if (sanitized['price'] != null) {
      if (sanitized['price'] is int) {
        sanitized['price'] = (sanitized['price'] as int).toDouble();
      } else if (sanitized['price'] is String) {
        sanitized['price'] =
            double.tryParse((sanitized['price'] as String).trim()) ?? 0.0;
      }
    }

    return sanitized;
  }

  CollectionReference<Map<String, dynamic>> get _toolsRef =>
      _firestore.collection(collectionName);

  Stream<QuerySnapshot<Map<String, dynamic>>> getAllTools() {
    return _toolsRef.snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getToolsByBranch(String branchId) {
    return _toolsRef.where('branchId', isEqualTo: branchId).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getToolsByRoom(String roomId) {
    return _toolsRef.where('roomId', isEqualTo: roomId).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getToolsByBed(String bedId) {
    return _toolsRef.where('bedId', isEqualTo: bedId).snapshots();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getToolById(String toolId) async {
    return await _toolsRef.doc(toolId).get();
  }

  Future<String> createTool({
    required String name,
    required String branchId,
    String? roomId,
    String? bedId,
    required double price,
    String? description,
    String? imgUrl,
    String status = 'Hoạt động',
  }) async {
    try {
      final normalizedBranchId = _normalizeNullableId(branchId);
      final normalizedRoomId = _normalizeNullableId(roomId);
      final normalizedBedId = _normalizeNullableId(bedId);

      if (normalizedBranchId == null) {
        return 'Lỗi: branchId là bắt buộc';
      }

      await _toolsRef.add({
        'name': name.trim(),
        'branchId': normalizedBranchId,
        'roomId': normalizedRoomId,
        'bedId': normalizedRoomId == null ? null : normalizedBedId,
        'price': price,
        'status': status,
        'reportStatus': false,
        'description': (description ?? '').trim(),
        'historyFix': <Map<String, dynamic>>[],
        'reports': <Map<String, dynamic>>[],
        'imgUrl': (imgUrl ?? '').trim(),
        'adminCheck': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updateAt': FieldValue.serverTimestamp(),
      });

      return 'Tạo thiết bị thành công';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<String> updateTool({
    required String toolId,
    required Map<String, dynamic> data,
  }) async {
    try {
      final sanitized = _sanitizeToolData(data);

      if ((sanitized['branchId'] ?? '').toString().trim().isEmpty) {
        return 'Lỗi: branchId là bắt buộc';
      }

      sanitized['updateAt'] = FieldValue.serverTimestamp();

      await _toolsRef.doc(toolId).update(sanitized);
      return 'Cập nhật thiết bị thành công';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

Future<String> reportTool({
  required String toolId,
  required String userId,
  required String userName,
  required String reportDescription,
}) async {
  try {
    final toolRef = _toolsRef.doc(toolId);
    final toolDoc = await toolRef.get();
    final toolData = toolDoc.data() ?? {};

    final List<dynamic> reports = List<dynamic>.from(toolData['reports'] ?? []);

    final reportData = {
      'userId': userId,
      'userName': userName,
      'description': reportDescription.trim(),
      'reportedAt': Timestamp.now(),
      'status': 'Chưa xử lý',
    };

    reports.add(reportData);

    await toolRef.update({
      'reportStatus': true,
      'status': 'Hỏng',
      'currentReport': reportData,
      'reports': reports,
      'updateAt': FieldValue.serverTimestamp(),
    });

    return 'Báo cáo thiết bị thành công';
  } catch (e) {
    return 'Lỗi: ${e.toString()}';
  }
}

Future<String> adminCheckTool({
  required String toolId,
  required String adminId,
  required String adminName,
  required String fixDescription,
  required String newStatus,
}) async {
  try {
    final toolRef = _toolsRef.doc(toolId);
    final toolDoc = await toolRef.get();
    final data = toolDoc.data() ?? {};

    final List<dynamic> historyFix =
        List<dynamic>.from(data['historyFix'] ?? []);

    historyFix.add({
      'adminId': adminId,
      'adminName': adminName,
      'fixDescription': fixDescription.trim(),
      'previousStatus': data['status'] ?? 'N/A',
      'newStatus': newStatus,
      'fixedAt': Timestamp.now(),
    });

    final currentReport = data['currentReport'];
    final List<dynamic> reports = List<dynamic>.from(data['reports'] ?? []);

    if (currentReport != null) {
      for (int i = reports.length - 1; i >= 0; i--) {
        final r = reports[i] as Map<String, dynamic>;
        if (r['userId'] == currentReport['userId'] &&
            r['reportedAt'] == currentReport['reportedAt']) {
          reports[i] = Map<String, dynamic>.from(r)
            ..['status'] = 'Đã xử lý'
            ..['resolvedAt'] = Timestamp.now()
            ..['resolvedBy'] = adminId;
          break;
        }
      }
    }

    await toolRef.update({
      'adminCheck': true,
      'reportStatus': false,
      'status': newStatus,
      'historyFix': historyFix,
      'currentReport': null,
      'reports': reports,
      'updateAt': FieldValue.serverTimestamp(),
    });

    return 'Xác nhận kiểm tra thành công';
  } catch (e) {
    return 'Lỗi: ${e.toString()}';
  }
}

  Future<String> deleteTool(String toolId) async {
    try {
      await _toolsRef.doc(toolId).delete();
      return 'Xóa thiết bị thành công';
    } catch (e) {
      return 'Lỗi: ${e.toString()}';
    }
  }

  Future<List<DocumentSnapshot<Map<String, dynamic>>>> searchTools(
    String query,
  ) async {
    try {
      final queryLower = query.toLowerCase().trim();
      final snapshot = await _toolsRef.get();

      return snapshot.docs.where((doc) {
        final data = doc.data();
        final name = (data['name'] ?? '').toString().toLowerCase();
        final description =
            (data['description'] ?? '').toString().toLowerCase();
        return name.contains(queryLower) || description.contains(queryLower);
      }).toList();
    } catch (e) {
      return [];
    }
  }
}