// lib/services/task_services.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class TaskServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  static const String collectionName = 'tasks';
  static const String reportCollectionName = 'task_completion_reports';
  static const String userCollectionName = 'user';
  static const String toolCollectionName = 'tools';

  static const List<String> validTaskTypes = [
    'free_task',
    'fix_tool',
  ];

  static const List<String> validTaskStatuses = [
    'Mới tạo',
    'Đang làm',
    'Tạm dừng',
    'Hoàn thành',
    'Hủy',
  ];

  static const List<String> brokenToolStatuses = [
    'Đang chờ sửa',
    'Hỏng',
  ];

  Stream<QuerySnapshot<Map<String, dynamic>>> getTasksStream() {
    return _firestore.collection(collectionName).snapshots();
  }

  Future<String> createTask({
    required String title,
    required String branchId,
    required String type,
    required List<String> assigneeIds,
    required List<String> toolIds,
    required String description,
  }) async {
    try {
      final normalizedTitle = title.trim();
      final normalizedBranchId = branchId.trim();
      final normalizedType = type.trim();
      final normalizedDescription = description.trim();
      final normalizedAssigneeIds =
          assigneeIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();
      final normalizedToolIds =
          toolIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();

      final validationMessage = await validateTaskCreateInput(
        title: normalizedTitle,
        branchId: normalizedBranchId,
        type: normalizedType,
        assigneeIds: normalizedAssigneeIds,
        toolIds: normalizedToolIds,
      );

      if (validationMessage != null) {
        return 'Lỗi: $validationMessage';
      }

      final currentUser = _auth.currentUser;
      final now = FieldValue.serverTimestamp();

      await _firestore.collection(collectionName).add({
        'title': normalizedTitle,
        'branchId': normalizedBranchId,
        'type': normalizedType,
        'status': 'Mới tạo',
        'assigneeIds': normalizedAssigneeIds,
        'toolIds': normalizedType == 'fix_tool' ? normalizedToolIds : <String>[],
        'description': normalizedDescription,
        'createdBy': currentUser?.uid,
        'createdAt': now,
        'updatedAt': now,
        'acceptedBy': null,
        'acceptedAt': null,
        'workStartedAt': null,
        'completedBy': null,
        'completedAt': null,
        'completionReportId': null,
        'isDeleted': false,
      });

      return 'Tạo task thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> updateTask({
    required String taskId,
    required Map<String, dynamic> data,
  }) async {
    try {
      final taskRef = _firestore.collection(collectionName).doc(taskId);
      final taskSnap = await taskRef.get();

      if (!taskSnap.exists) {
        return 'Lỗi: Task không tồn tại';
      }

      final currentData = taskSnap.data() ?? {};
      final currentStatus = (currentData['status'] ?? '').toString().trim();
      if (currentStatus == 'Hoàn thành' || currentStatus == 'Hủy') {
        return 'Lỗi: Không thể chỉnh sửa task đã hoàn thành hoặc đã hủy';
      }

      final title = (data['title'] ?? currentData['title'] ?? '').toString().trim();
      final description =
          (data['description'] ?? currentData['description'] ?? '').toString().trim();

      if (title.isEmpty) {
        return 'Lỗi: Vui lòng nhập tiêu đề task';
      }

      final payload = <String, dynamic>{
        'title': title,
        'description': description,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await taskRef.update(payload);
      return 'Cập nhật task thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> updateTaskStatus({
    required String taskId,
    required String status,
  }) async {
    try {
      if (!validTaskStatuses.contains(status)) {
        return 'Lỗi: Trạng thái task không hợp lệ';
      }

      await _firestore.collection(collectionName).doc(taskId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
        'completedAt':
            status == 'Hoàn thành' ? FieldValue.serverTimestamp() : null,
      });

      return 'Cập nhật trạng thái thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

Future<String> deleteTask(String taskId) async {
  try {
    final taskRef = _firestore.collection(collectionName).doc(taskId);
    final taskSnap = await taskRef.get();

    if (!taskSnap.exists) {
      return 'Lỗi Task không tồn tại';
    }

    final data = taskSnap.data() ?? {};
    final taskType = (data['type'] ?? '').toString().trim();
    final toolIds = List<String>.from(data['toolIds'] ?? []);
    final completionReportId =
        (data['completionReportId'] ?? '').toString().trim();

    final batch = _firestore.batch();

    if (taskType == 'fixtool' && toolIds.isNotEmpty) {
      for (final rawToolId in toolIds) {
        final toolId = rawToolId.trim();
        if (toolId.isEmpty) continue;

        final toolRef = _firestore.collection(toolCollectionName).doc(toolId);
        batch.update(toolRef, {
          'status': 'Hoạt động',
          'reportStatus': false,
          'currentReport': null,
          'reports': [],
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    if (completionReportId.isNotEmpty) {
      final reportRef =
          _firestore.collection(reportCollectionName).doc(completionReportId);
      batch.delete(reportRef);
    }

    batch.delete(taskRef);

    await batch.commit();
    return 'Đã xóa task';
  } catch (e) {
    return 'Lỗi $e';
  }
}

  Future<String?> validateTaskCreateInput({
    required String title,
    required String branchId,
    required String type,
    required List<String> assigneeIds,
    required List<String> toolIds,
    String? excludeTaskId,
  }) async {
    if (title.trim().isEmpty) {
      return 'Vui lòng nhập tiêu đề task';
    }

    if (branchId.trim().isEmpty) {
      return 'Vui lòng chọn chi nhánh';
    }

    if (!validTaskTypes.contains(type)) {
      return 'Loại task không hợp lệ';
    }

    if (assigneeIds.isEmpty) {
      return 'Vui lòng chọn ít nhất 01 người thực hiện';
    }

    final areAssigneesValid = await _validateAssigneesInBranch(
      branchId: branchId,
      assigneeIds: assigneeIds,
    );

    if (!areAssigneesValid) {
      return 'Người thực hiện phải thuộc đúng chi nhánh của task';
    }

    if (type == 'fix_tool') {
      if (toolIds.isEmpty) {
        return 'Task fix tool phải có ít nhất 01 tool đang chờ sửa hoặc hỏng';
      }

      final areToolsValid = await _validateFixTools(
        branchId: branchId,
        toolIds: toolIds,
        excludeTaskId: excludeTaskId,
      );

      if (!areToolsValid) {
        return 'Một hoặc nhiều tool đã thuộc task fix khác chưa hoàn tất, hoặc không còn hợp lệ';
      }
    }

    return null;
  }

  Future<bool> _validateAssigneesInBranch({
    required String branchId,
    required List<String> assigneeIds,
  }) async {
    try {
      for (final staffId in assigneeIds.toSet()) {
        final doc = await _firestore.collection(userCollectionName).doc(staffId).get();
        if (!doc.exists) return false;

        final data = doc.data() ?? {};
        final userBranchId = (data['branchId'] ?? '').toString().trim();
        final isStaff = data['isStaff'] == true || data['isAdmin'] == true;

        if (!isStaff || userBranchId != branchId) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

Future<bool> _validateFixTools({
  required String branchId,
  required List<String> toolIds,
  String? excludeTaskId,
}) async {
  try {
    final normalizedToolIds = toolIds.map((e) => e.trim()).toSet();

    for (final toolId in normalizedToolIds) {
      final doc = await _firestore.collection('tools').doc(toolId).get();
      if (!doc.exists) return false;

      final data = doc.data() ?? {};
      final toolBranchId = (data['branchId'] ?? '').toString();
      final status = (data['status'] ?? '').toString();

      if (toolBranchId != branchId) {
        return false;
      }

      if (!brokenToolStatuses.contains(status)) {
        return false;
      }
    }

    final tasksSnapshot = await _firestore
        .collection(collectionName)
        .where('branchId', isEqualTo: branchId)
        .where('type', isEqualTo: 'fix_tool')
        .where('isDeleted', isEqualTo: false)
        .get();

    for (final taskDoc in tasksSnapshot.docs) {
      if (excludeTaskId != null && taskDoc.id == excludeTaskId) {
        continue;
      }

      final data = taskDoc.data();
      final status = (data['status'] ?? '').toString();

      final isBlockingStatus =
          status == 'Mới tạo' ||
          status == 'Đang làm' ||
          status == 'Tạm dừng';

      if (!isBlockingStatus) continue;

      final existingToolIds = List<String>.from(data['toolIds'] ?? []);
      final hasConflict =
          existingToolIds.any((id) => normalizedToolIds.contains(id));

      if (hasConflict) {
        return false;
      }
    }

    return true;
  } catch (_) {
    return false;
  }
}
  Stream<QuerySnapshot<Map<String, dynamic>>> getTasksForStaffStream(
    String staffId,
  ) {
    return _firestore
        .collection(collectionName)
        .where('assigneeIds', arrayContains: staffId)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Future<String> confirmTask({
    required String taskId,
    required String staffId,
    required List<String> toolIds,
  }) async {
    try {
      final taskRef = _firestore.collection(collectionName).doc(taskId);
      final taskSnap = await taskRef.get();

      if (!taskSnap.exists) {
        return 'Lỗi: Task không tồn tại';
      }

      final taskData = taskSnap.data() ?? {};
      final status = (taskData['status'] ?? '').toString().trim();

      if (status != 'Mới tạo') {
        return 'Lỗi: Chỉ có thể xác nhận task ở trạng thái Mới tạo';
      }

      final batch = _firestore.batch();

      batch.update(taskRef, {
        'status': 'Đang làm',
        'acceptedBy': staffId,
        'acceptedAt': FieldValue.serverTimestamp(),
        'workStartedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (final rawToolId in toolIds) {
        final toolId = rawToolId.trim();
        if (toolId.isEmpty) continue;

        final toolRef = _firestore.collection(toolCollectionName).doc(toolId);
        batch.update(toolRef, {
          'status': 'Đang sửa',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      return 'Xác nhận task thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

Future<String> completeTaskWithReport({
  required DocumentSnapshot<Map<String, dynamic>> taskDoc,
  required String staffId,
  required String summary,
  required String note,
  required List<File> images,
  required List<String> toolIds,
}) async {
  try {
    if (images.length != 2) {
      return 'Lỗi Cần đúng 2 ảnh xác thực';
    }

    final taskData = taskDoc.data() ?? {};
    final taskId = taskDoc.id;
    final taskStatus = (taskData['status'] ?? '').toString().trim();

    if (taskStatus != 'Đang làm') {
      return 'Lỗi Chỉ có thể hoàn thành task trạng thái Đang làm';
    }

    final imageUrls = <String>[];
    for (int i = 0; i < images.length; i++) {
      final ref = _storage
          .ref()
          .child('taskcompletionreports/$taskId/$staffId/image${i + 1}.jpg');

      await ref.putFile(
        images[i],
        SettableMetadata(contentType: 'image/jpeg'),
      );

      final url = await ref.getDownloadURL();
      imageUrls.add(url);
    }

    final reportRef = _firestore.collection(reportCollectionName).doc();
    final batch = _firestore.batch();

    batch.set(reportRef, {
      'taskId': taskId,
      'taskTitle': taskData['title'],
      'taskType': taskData['type'],
      'branchId': taskData['branchId'],
      'toolIds': toolIds,
      'staffId': staffId,
      'summary': summary.trim(),
      'note': note.trim(),
      'beforeImageUrl': imageUrls[0],
      'afterImageUrl': imageUrls[1],
      'imageUrls': imageUrls,
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': FieldValue.serverTimestamp(),
    });

    batch.update(_firestore.collection(collectionName).doc(taskId), {
      'status': 'Hoàn thành',
      'completedAt': FieldValue.serverTimestamp(),
      'completedBy': staffId,
      'completionReportId': reportRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    for (final rawToolId in toolIds) {
      final toolId = rawToolId.trim();
      if (toolId.isEmpty) continue;

      final toolRef = _firestore.collection(toolCollectionName).doc(toolId);
      batch.update(toolRef, {
        'status': 'Hoạt động',
        'reportStatus': false,
        'currentReport': null,
        'reports': [],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
    return 'Đã tạo báo cáo và hoàn thành task';
  } catch (e) {
    return 'Lỗi $e';
  }
}
}