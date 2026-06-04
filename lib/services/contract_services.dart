import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ContractServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String collectionName = 'contracts';
  static const String extensionRequestCollection = 'contract_extension_requests';
  static const String branchCollection = 'branches';
  static const String userCollection = 'user';

  static const List<String> validContractTypes = [
    'rental_contract',
    'other_contract',
  ];

  static const List<String> validContractStatuses = [
    'active',
    'expired',
    'terminated',
    'pending_extension',
  ];

  static const List<String> validExtensionRequestStatuses = [
    'pending',
    'confirmed',
    'approved',
    'rejected',
  ];

  Stream<QuerySnapshot<Map<String, dynamic>>> getContractsStream() {
    return _firestore
        .collection(collectionName)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getContractsByUserStream(
    String userId,
  ) {
    return _firestore
        .collection(collectionName)
        .where('userId', isEqualTo: userId)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getContractsByTypeStream(
    String type,
  ) {
    return _firestore
        .collection(collectionName)
        .where('type', isEqualTo: type)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getContractsByBranchStream(
    String branchId,
  ) {
    return _firestore
        .collection(collectionName)
        .where('branchId', isEqualTo: branchId)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getExtensionRequestsStream() {
    return _firestore
        .collection(extensionRequestCollection)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getExtensionRequestsByUserStream(
    String userId,
  ) {
    return _firestore
        .collection(extensionRequestCollection)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getExtensionRequestsByStatusStream(
    String status,
  ) {
    return _firestore
        .collection(extensionRequestCollection)
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<String> createContract({
    required String name,
    required String description,
    required String type,
    required String userId,
    required String branchId,
    required String branchName,
    required List<String> imageUrls,
    DateTime? moveInDate,
    DateTime? endDate,
    int? durationYears,
    String status = 'active',
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final validationMessage = await validateContractCreateInput(
        name: name,
        description: description,
        type: type,
        userId: userId,
        branchId: branchId,
        branchName: branchName,
        imageUrls: imageUrls,
        moveInDate: moveInDate,
        endDate: endDate,
        durationYears: durationYears,
        status: status,
      );

      if (validationMessage != null) {
        return 'Lỗi: $validationMessage';
      }

      final currentUser = _auth.currentUser;
      final now = FieldValue.serverTimestamp();
      final userName = await _getUserName(userId);

      final data = <String, dynamic>{
        'name': name.trim(),
        'description': description.trim(),
        'type': type.trim(),
        'userId': userId.trim(),
        'userName': userName,
        'branchId': branchId.trim(),
        'branchName': branchName.trim(),
        'status': status.trim(),
        'imageUrls': imageUrls
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        'createdBy': currentUser?.uid,
        'updatedBy': currentUser?.uid,
        'createdAt': now,
        'updatedAt': now,
        'isDeleted': false,
      };

      if (type == 'rental_contract') {
        data.addAll({
          'moveInDate': Timestamp.fromDate(_normalizeDate(moveInDate!)),
          'endDate': Timestamp.fromDate(_normalizeDate(endDate!)),
          'durationYears': durationYears,
          'remainingDays': _calculateRemainingDays(endDate),
        });
      } else {
        data.addAll({
          'moveInDate': null,
          'endDate': null,
          'durationYears': null,
          'remainingDays': null,
        });
      }

      final docRef = await _firestore.collection(collectionName).add(data);
      await docRef.update({'contractId': docRef.id});

      return 'Tạo hợp đồng thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> updateContract({
    required String contractId,
    required Map<String, dynamic> data,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng không tồn tại';
      }

      final name = (data['name'] ?? '').toString();
      final description = (data['description'] ?? '').toString();
      final type = (data['type'] ?? '').toString();
      final userId = (data['userId'] ?? '').toString();
      final branchId = (data['branchId'] ?? '').toString();
      final branchName = (data['branchName'] ?? '').toString();
      final status = (data['status'] ?? 'active').toString();
      final imageUrls = List<String>.from(data['imageUrls'] ?? []);

      DateTime? moveInDate;
      DateTime? endDate;
      int? durationYears;

      if (data['moveInDate'] is Timestamp) {
        moveInDate = (data['moveInDate'] as Timestamp).toDate();
      } else if (data['moveInDate'] is DateTime) {
        moveInDate = data['moveInDate'] as DateTime;
      }

      if (data['endDate'] is Timestamp) {
        endDate = (data['endDate'] as Timestamp).toDate();
      } else if (data['endDate'] is DateTime) {
        endDate = data['endDate'] as DateTime;
      }

      if (data['durationYears'] != null) {
        durationYears = int.tryParse(data['durationYears'].toString());
      }

      final validationMessage = await validateContractCreateInput(
        name: name,
        description: description,
        type: type,
        userId: userId,
        branchId: branchId,
        branchName: branchName,
        imageUrls: imageUrls,
        moveInDate: moveInDate,
        endDate: endDate,
        durationYears: durationYears,
        status: status,
      );

      if (validationMessage != null) {
        return 'Lỗi: $validationMessage';
      }

      final currentUser = _auth.currentUser;
      final payload = Map<String, dynamic>.from(data);

      payload['name'] = name.trim();
      payload['description'] = description.trim();
      payload['type'] = type.trim();
      payload['userId'] = userId.trim();
      payload['userName'] = await _getUserName(userId);
      payload['branchId'] = branchId.trim();
      payload['branchName'] = branchName.trim();
      payload['status'] = status.trim();
      payload['imageUrls'] = imageUrls
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      payload['updatedAt'] = FieldValue.serverTimestamp();
      payload['updatedBy'] = currentUser?.uid;

      if (type == 'rental_contract') {
        payload['moveInDate'] = Timestamp.fromDate(_normalizeDate(moveInDate!));
        payload['endDate'] = Timestamp.fromDate(_normalizeDate(endDate!));
        payload['durationYears'] = durationYears;
        payload['remainingDays'] = _calculateRemainingDays(endDate);
      } else {
        payload['moveInDate'] = null;
        payload['endDate'] = null;
        payload['durationYears'] = null;
        payload['remainingDays'] = null;
      }

      await _firestore.collection(collectionName).doc(contractId).update(payload);

      return 'Cập nhật hợp đồng thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> updateContractStatus({
    required String contractId,
    required String status,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      if (!validContractStatuses.contains(status)) {
        return 'Lỗi: Trạng thái hợp đồng không hợp lệ';
      }

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng không tồn tại';
      }

      await _firestore.collection(collectionName).doc(contractId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': _auth.currentUser?.uid,
      });

      return 'Cập nhật trạng thái hợp đồng thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> softDeleteContract(String contractId) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng không tồn tại';
      }

      await _firestore.collection(collectionName).doc(contractId).update({
        'isDeleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': _auth.currentUser?.uid,
      });

      return 'Đã xóa hợp đồng';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> deleteContractForever(String contractId) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng không tồn tại';
      }

      await _firestore.collection(collectionName).doc(contractId).delete();
      return 'Đã xóa vĩnh viễn hợp đồng';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String?> validateContractCreateInput({
    required String name,
    required String description,
    required String type,
    required String userId,
    required String branchId,
    required String branchName,
    required List<String> imageUrls,
    DateTime? moveInDate,
    DateTime? endDate,
    int? durationYears,
    String status = 'active',
  }) async {
    if (name.trim().isEmpty) {
      return 'Vui lòng nhập tên hợp đồng';
    }

    if (description.trim().isEmpty) {
      return 'Vui lòng nhập mô tả hợp đồng';
    }

    if (!validContractTypes.contains(type)) {
      return 'Loại hợp đồng không hợp lệ';
    }

    if (userId.trim().isEmpty) {
      return 'Vui lòng chọn người dùng';
    }

    if (branchId.trim().isEmpty) {
      return 'Vui lòng chọn chi nhánh';
    }

    if (branchName.trim().isEmpty) {
      return 'Tên chi nhánh không hợp lệ';
    }

    if (!validContractStatuses.contains(status)) {
      return 'Trạng thái hợp đồng không hợp lệ';
    }

    if (imageUrls.isEmpty) {
      return 'Vui lòng thêm ít nhất 01 hình ảnh xác thực';
    }

    final isUserValid = await _validateUserExists(userId);
    if (!isUserValid) {
      return 'Người dùng không tồn tại hoặc không hợp lệ';
    }

    final isBranchValid = await _validateBranchExists(branchId);
    if (!isBranchValid) {
      return 'Chi nhánh không tồn tại hoặc không hợp lệ';
    }

    if (type == 'rental_contract') {
      if (moveInDate == null) {
        return 'Vui lòng chọn ngày vào ở';
      }

      if (endDate == null) {
        return 'Vui lòng chọn ngày hết hợp đồng';
      }

      if (durationYears == null || durationYears <= 0) {
        return 'Thời hạn hợp đồng phải lớn hơn 0 năm';
      }

      if (!_isEndDateAfterMoveInDate(
        moveInDate: moveInDate,
        endDate: endDate,
      )) {
        return 'Ngày hết hợp đồng phải sau ngày vào ở';
      }
    }

    return null;
  }

  Future<bool> _validateUserExists(String userId) async {
    try {
      final doc = await _firestore.collection(userCollection).doc(userId).get();
      if (!doc.exists) return false;

      final data = doc.data() ?? <String, dynamic>{};
      final isDeleted = data['isDeleted'] == true;
      return !isDeleted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _validateBranchExists(String branchId) async {
    try {
      final doc =
          await _firestore.collection(branchCollection).doc(branchId).get();
      if (!doc.exists) return false;

      final data = doc.data() ?? <String, dynamic>{};
      final isDeleted = data['isDeleted'] == true;
      return !isDeleted;
    } catch (_) {
      return false;
    }
  }

  Future<String> _getUserName(String userId) async {
    try {
      final doc = await _firestore.collection(userCollection).doc(userId).get();
      if (!doc.exists) return 'Người dùng';

      final data = doc.data() ?? <String, dynamic>{};
      final name = (data['name'] ?? '').toString().trim();
      if (name.isEmpty) return 'Người dùng';
      return name;
    } catch (_) {
      return 'Người dùng';
    }
  }

  Future<String?> _requireAdmin() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        return 'Lỗi: Không tìm thấy người dùng đăng nhập';
      }

      final userDoc =
          await _firestore.collection(userCollection).doc(currentUser.uid).get();

      if (!userDoc.exists) {
        return 'Lỗi: Không tìm thấy thông tin người dùng hiện tại';
      }

      final data = userDoc.data() ?? <String, dynamic>{};

      final role = (data['role'] ?? '').toString().trim().toLowerCase();
      final isAdminFlag = data['isAdmin'] == true;
      final isRoleAdmin = role == 'admin';

      if (!isAdminFlag && !isRoleAdmin) {
        return 'Lỗi: Bạn không có quyền thực hiện thao tác này';
      }

      final isDeleted = data['isDeleted'] == true;
      if (isDeleted) {
        return 'Lỗi: Tài khoản hiện tại không hợp lệ';
      }

      return null;
    } catch (e) {
      return 'Lỗi: Không thể xác minh quyền admin: $e';
    }
  }

  bool _isEndDateAfterMoveInDate({
    required DateTime moveInDate,
    required DateTime endDate,
  }) {
    final normalizedMoveIn = _normalizeDate(moveInDate);
    final normalizedEnd = _normalizeDate(endDate);
    return normalizedEnd.isAfter(normalizedMoveIn);
  }

  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  int calculateRemainingDaysFromData(Map<String, dynamic> data) {
    final endDateRaw = data['endDate'];
    if (endDateRaw == null) return 0;

    DateTime? endDate;
    if (endDateRaw is Timestamp) {
      endDate = endDateRaw.toDate();
    } else if (endDateRaw is DateTime) {
      endDate = endDateRaw;
    }

    if (endDate == null) return 0;
    return _calculateRemainingDays(endDate);
  }

  int _calculateRemainingDays(DateTime endDate) {
    final now = _normalizeDate(DateTime.now());
    final normalizedEnd = _normalizeDate(endDate);
    return normalizedEnd.difference(now).inDays;
  }

  int calculateTotalContractDays({
    required DateTime moveInDate,
    required DateTime endDate,
  }) {
    return _normalizeDate(endDate).difference(_normalizeDate(moveInDate)).inDays;
  }

  bool canRequestExtension(Map<String, dynamic> data) {
    final isDeleted = data['isDeleted'] == true;
    final type = (data['type'] ?? '').toString().trim();
    final status = (data['status'] ?? '').toString().trim();
    final remainingDays = calculateRemainingDaysFromData(data);

    if (isDeleted) return false;
    if (!validContractTypes.contains(type)) return false;
    if (status == 'terminated') return false;
    if (status == 'pending_extension') return false;

    if (type == 'rental_contract') {
      return remainingDays <= 60 && remainingDays >= -10;
    }

    if (type == 'other_contract') {
      return true;
    }

    return false;
  }

  Future<bool> hasOpenExtensionRequest(String contractId) async {
    try {
      final snapshot = await _firestore
          .collection(extensionRequestCollection)
          .where('contractId', isEqualTo: contractId)
          .where('status', whereIn: ['pending', 'confirmed'])
          .limit(1)
          .get();

      return snapshot.docs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<String> submitExtensionRequest({
    required String contractId,
    required String description,
    String? desiredContent,
  }) async {
    try {
      if (description.trim().isEmpty) {
        return 'Lỗi: Vui lòng nhập mô tả yêu cầu gia hạn hợp đồng';
      }

      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        return 'Lỗi: Không tìm thấy người dùng đăng nhập';
      }

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng không tồn tại';
      }

      final contractData = contractDoc.data() ?? <String, dynamic>{};
      final isDeleted = contractData['isDeleted'] == true;

      if (isDeleted) {
        return 'Lỗi: Hợp đồng không còn khả dụng';
      }

      final contractUserId = (contractData['userId'] ?? '').toString();
      final contractType = (contractData['type'] ?? '').toString();
      final contractName = (contractData['name'] ?? '').toString();
      final branchId = (contractData['branchId'] ?? '').toString();
      final branchName = (contractData['branchName'] ?? '').toString();
      final userName = (contractData['userName'] ?? '').toString();

      if (contractUserId != currentUser.uid) {
        return 'Lỗi: Bạn không có quyền yêu cầu gia hạn hợp đồng này';
      }

      if (!validContractTypes.contains(contractType)) {
        return 'Lỗi: Loại hợp đồng không hợp lệ';
      }

      if (!canRequestExtension(contractData)) {
        if (contractType == 'rental_contract') {
          return 'Lỗi: Hợp đồng thuê nhà chỉ được yêu cầu gia hạn khi còn không quá 60 ngày hoặc trễ tối đa 10 ngày';
        }
        return 'Lỗi: Hợp đồng này hiện không đủ điều kiện gia hạn';
      }

      final alreadyOpen = await hasOpenExtensionRequest(contractId);
      if (alreadyOpen) {
        return 'Lỗi: Hợp đồng này đang có yêu cầu gia hạn chưa hoàn tất';
      }

      final requestRef = _firestore.collection(extensionRequestCollection).doc();
      final now = FieldValue.serverTimestamp();
      final batch = _firestore.batch();

      batch.set(requestRef, {
        'requestId': requestRef.id,
        'contractId': contractId,
        'contractName': contractName,
        'contractType': contractType,
        'branchId': branchId,
        'branchName': branchName,
        'userId': currentUser.uid,
        'userName':
            userName.isEmpty ? await _getUserName(currentUser.uid) : userName,
        'description': description.trim(),
        'desiredContent': (desiredContent ?? '').trim(),
        'status': 'pending',
        'createdAt': now,
        'updatedAt': now,
        'requestedAt': now,
        'reviewedBy': null,
        'reviewedAt': null,
        'confirmedBy': null,
        'confirmedAt': null,
        'approvedBy': null,
        'approvedAt': null,
        'rejectedBy': null,
        'rejectedAt': null,
        'adminNote': null,
        'rejectionReason': null,
        'allowEditOldContract': false,
      });

      batch.update(_firestore.collection(collectionName).doc(contractId), {
        'status': 'pending_extension',
        'updatedAt': now,
      });

      await batch.commit();
      return 'Gửi yêu cầu gia hạn thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> confirmExtensionRequest({
    required String requestId,
    String? adminNote,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final currentUser = _auth.currentUser;
      final requestDoc = await _firestore
          .collection(extensionRequestCollection)
          .doc(requestId)
          .get();

      if (!requestDoc.exists) {
        return 'Lỗi: Yêu cầu gia hạn không tồn tại';
      }

      final data = requestDoc.data() ?? <String, dynamic>{};
      final status = (data['status'] ?? '').toString();

      if (status != 'pending') {
        return 'Lỗi: Chỉ có thể xác nhận yêu cầu đang chờ';
      }

      await requestDoc.reference.update({
        'status': 'confirmed',
        'updatedAt': FieldValue.serverTimestamp(),
        'reviewedBy': currentUser?.uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'confirmedBy': currentUser?.uid,
        'confirmedAt': FieldValue.serverTimestamp(),
        'adminNote': (adminNote ?? '').trim(),
        'allowEditOldContract': true,
      });

      return 'Đã xác nhận yêu cầu gia hạn';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> rejectExtensionRequest({
    required String requestId,
    String? rejectionReason,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final currentUser = _auth.currentUser;
      final requestDoc = await _firestore
          .collection(extensionRequestCollection)
          .doc(requestId)
          .get();

      if (!requestDoc.exists) {
        return 'Lỗi: Yêu cầu gia hạn không tồn tại';
      }

      final requestData = requestDoc.data() ?? <String, dynamic>{};
      final contractId = (requestData['contractId'] ?? '').toString();

      if (contractId.trim().isEmpty) {
        return 'Lỗi: Yêu cầu gia hạn không có contractId hợp lệ';
      }

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      final contractData = contractDoc.data() ?? <String, dynamic>{};
      final contractStatus = (contractData['status'] ?? '').toString();

      final fallbackStatus = contractStatus == 'pending_extension'
          ? _deriveContractStatusAfterRequestClosed(contractData)
          : contractStatus;

      final batch = _firestore.batch();

      batch.update(requestDoc.reference, {
        'status': 'rejected',
        'updatedAt': FieldValue.serverTimestamp(),
        'reviewedBy': currentUser?.uid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'rejectedBy': currentUser?.uid,
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectionReason': (rejectionReason ?? '').trim(),
      });

      batch.update(_firestore.collection(collectionName).doc(contractId), {
        'status': fallbackStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      return 'Đã từ chối yêu cầu gia hạn';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<String> approveExtensionRequest({
    required String requestId,
    String? adminNote,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      final currentUser = _auth.currentUser;
      final requestDoc = await _firestore
          .collection(extensionRequestCollection)
          .doc(requestId)
          .get();

      if (!requestDoc.exists) {
        return 'Lỗi: Yêu cầu gia hạn không tồn tại';
      }

      final requestData = requestDoc.data() ?? <String, dynamic>{};
      final status = (requestData['status'] ?? '').toString();
      final contractId = (requestData['contractId'] ?? '').toString();

      if (status != 'confirmed') {
        return 'Lỗi: Chỉ có thể chấp thuận yêu cầu đã xác nhận';
      }

      if (contractId.trim().isEmpty) {
        return 'Lỗi: Không tìm thấy hợp đồng liên quan';
      }

      final contractDoc =
          await _firestore.collection(collectionName).doc(contractId).get();

      if (!contractDoc.exists) {
        return 'Lỗi: Hợp đồng liên quan không tồn tại';
      }

      final contractData = contractDoc.data() ?? <String, dynamic>{};
      final resolvedStatus = _deriveContractStatusAfterApproval(contractData);

      final batch = _firestore.batch();

      batch.update(requestDoc.reference, {
        'status': 'approved',
        'updatedAt': FieldValue.serverTimestamp(),
        'approvedBy': currentUser?.uid,
        'approvedAt': FieldValue.serverTimestamp(),
        'adminNote': (adminNote ?? '').trim(),
      });

      batch.update(_firestore.collection(collectionName).doc(contractId), {
        'status': resolvedStatus,
        'updatedAt': FieldValue.serverTimestamp(),
        'lastExtendedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      return 'Đã chấp thuận yêu cầu gia hạn';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  String _deriveContractStatusAfterRequestClosed(
    Map<String, dynamic> contractData,
  ) {
    final type = (contractData['type'] ?? '').toString();
    final currentStatus = (contractData['status'] ?? '').toString();

    if (currentStatus == 'terminated') return 'terminated';

    if (type == 'rental_contract') {
      final remainingDays = calculateRemainingDaysFromData(contractData);
      return remainingDays < 0 ? 'expired' : 'active';
    }

    return 'active';
  }

  String _deriveContractStatusAfterApproval(
    Map<String, dynamic> contractData,
  ) {
    final currentStatus = (contractData['status'] ?? '').toString();
    if (currentStatus == 'terminated') return 'terminated';
    return 'active';
  }

  Future<void> refreshExpiredContracts() async {
    try {
      final snapshot = await _firestore
          .collection(collectionName)
          .where('type', isEqualTo: 'rental_contract')
          .where('isDeleted', isEqualTo: false)
          .get();

      final batch = _firestore.batch();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final endDateRaw = data['endDate'];
        if (endDateRaw == null) continue;

        DateTime? endDate;
        if (endDateRaw is Timestamp) {
          endDate = endDateRaw.toDate();
        } else if (endDateRaw is DateTime) {
          endDate = endDateRaw;
        }

        if (endDate == null) continue;

        final remainingDays = _calculateRemainingDays(endDate);
        final oldStatus = (data['status'] ?? '').toString();

        String newStatus;
        if (oldStatus == 'terminated') {
          newStatus = 'terminated';
        } else if (oldStatus == 'pending_extension') {
          newStatus = 'pending_extension';
        } else {
          newStatus = remainingDays < 0 ? 'expired' : 'active';
        }

        batch.update(doc.reference, {
          'remainingDays': remainingDays,
          'status': newStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
    } catch (_) {}
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getContractById(
    String contractId,
  ) {
    return _firestore.collection(collectionName).doc(contractId).get();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getExtensionRequestById(
    String requestId,
  ) {
    return _firestore
        .collection(extensionRequestCollection)
        .doc(requestId)
        .get();
  }

  Future<String> updateExtensionRequestStatus({
    required String requestId,
    required String status,
    int? approvedAdditionalYears,
  }) async {
    try {
      final adminError = await _requireAdmin();
      if (adminError != null) return adminError;

      if (!validExtensionRequestStatuses.contains(status)) {
        return 'Lỗi: Trạng thái yêu cầu gia hạn không hợp lệ';
      }

      final requestDoc = await _firestore
          .collection(extensionRequestCollection)
          .doc(requestId)
          .get();

      if (!requestDoc.exists) {
        return 'Lỗi: Yêu cầu gia hạn không tồn tại';
      }

      final requestData = requestDoc.data() ?? <String, dynamic>{};
      final contractId = (requestData['contractId'] ?? '').toString();

      if (contractId.trim().isEmpty) {
        return 'Lỗi: Yêu cầu gia hạn không có contractId hợp lệ';
      }

      final batch = _firestore.batch();

      batch.update(
        _firestore.collection(extensionRequestCollection).doc(requestId),
        {
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
          'reviewedBy': _auth.currentUser?.uid,
          'reviewedAt': FieldValue.serverTimestamp(),
        },
      );

      if (status == 'rejected') {
        final contractDoc =
            await _firestore.collection(collectionName).doc(contractId).get();
        final contractData = contractDoc.data() ?? <String, dynamic>{};
        final fallbackStatus =
            _deriveContractStatusAfterRequestClosed(contractData);

        batch.update(_firestore.collection(collectionName).doc(contractId), {
          'status': fallbackStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (status == 'approved') {
        final contractDoc =
            await _firestore.collection(collectionName).doc(contractId).get();

        if (!contractDoc.exists) {
          return 'Lỗi: Hợp đồng liên quan không tồn tại';
        }

        final contractData = contractDoc.data() ?? <String, dynamic>{};
        final type = (contractData['type'] ?? '').toString();

        if (type != 'rental_contract') {
          return 'Lỗi: Chỉ hợp đồng thuê nhà mới được duyệt gia hạn';
        }

        final currentEndDateRaw = contractData['endDate'];
        DateTime? currentEndDate;

        if (currentEndDateRaw is Timestamp) {
          currentEndDate = currentEndDateRaw.toDate();
        } else if (currentEndDateRaw is DateTime) {
          currentEndDate = currentEndDateRaw;
        }

        if (currentEndDate == null) {
          return 'Lỗi: Không tìm thấy ngày hết hạn hợp lệ của hợp đồng';
        }

        final currentDurationYears =
            int.tryParse((contractData['durationYears'] ?? 0).toString()) ?? 0;
        final addYears = approvedAdditionalYears ?? 1;

        if (addYears <= 0) {
          return 'Lỗi: Số năm gia hạn phải lớn hơn 0';
        }

        final newEndDate = DateTime(
          currentEndDate.year + addYears,
          currentEndDate.month,
          currentEndDate.day,
        );

        batch.update(_firestore.collection(collectionName).doc(contractId), {
          'status': 'active',
          'endDate': Timestamp.fromDate(_normalizeDate(newEndDate)),
          'durationYears': currentDurationYears + addYears,
          'remainingDays': _calculateRemainingDays(newEndDate),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastExtendedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      return 'Cập nhật yêu cầu gia hạn thành công';
    } catch (e) {
      return 'Lỗi: $e';
    }
  }

  Future<bool> hasPendingExtensionRequest(String contractId) async {
    try {
      final snapshot = await _firestore
          .collection(extensionRequestCollection)
          .where('contractId', isEqualTo: contractId)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();

      return snapshot.docs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}