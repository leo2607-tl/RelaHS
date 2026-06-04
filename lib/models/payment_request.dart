import 'package:cloud_firestore/cloud_firestore.dart';

enum PaymentRequestStatus { pending, approved, rejected }

class PaymentRequest {
  final String id;
  final String billId;
  final String monthKey;
  final String userId;
  final String userName;
  final String branchId;
  final String branchName;
  final String roomId;
  final String roomName;
  final String bedId;
  final String bedCode;
  final double bedRentPrice;
  final double serviceAmount;
  final double totalAmount;
  final List<String> proofImageUrls;
  final PaymentRequestStatus status;
  final String rejectionNote;
  final String? resolvedBy;
  final DateTime? resolvedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PaymentRequest({
    required this.id,
    required this.billId,
    required this.monthKey,
    required this.userId,
    required this.userName,
    required this.branchId,
    required this.branchName,
    required this.roomId,
    required this.roomName,
    required this.bedId,
    required this.bedCode,
    required this.bedRentPrice,
    required this.serviceAmount,
    required this.totalAmount,
    required this.proofImageUrls,
    required this.status,
    required this.rejectionNote,
    this.resolvedBy,
    this.resolvedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PaymentRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    PaymentRequestStatus parseStatus(String s) {
      switch (s) {
        case 'approved':
          return PaymentRequestStatus.approved;
        case 'rejected':
          return PaymentRequestStatus.rejected;
        default:
          return PaymentRequestStatus.pending;
      }
    }

    DateTime parseTs(dynamic ts) =>
        ts is Timestamp ? ts.toDate() : DateTime.now();

    return PaymentRequest(
      id: doc.id,
      billId: (data['billId'] ?? '').toString(),
      monthKey: (data['monthKey'] ?? '').toString(),
      userId: (data['userId'] ?? '').toString(),
      userName: (data['userName'] ?? '').toString(),
      branchId: (data['branchId'] ?? '').toString(),
      branchName: (data['branchName'] ?? '').toString(),
      roomId: (data['roomId'] ?? '').toString(),
      roomName: (data['roomName'] ?? '').toString(),
      bedId: (data['bedId'] ?? '').toString(),
      bedCode: (data['bedCode'] ?? '').toString(),
      bedRentPrice: (data['bedRentPrice'] as num?)?.toDouble() ?? 0.0,
      serviceAmount: (data['serviceAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      proofImageUrls: List<String>.from(data['proofImageUrls'] ?? []),
      status: parseStatus((data['status'] ?? '').toString()),
      rejectionNote: (data['rejectionNote'] ?? '').toString(),
      resolvedBy: data['resolvedBy'] as String?,
      resolvedAt: data['resolvedAt'] is Timestamp
          ? (data['resolvedAt'] as Timestamp).toDate()
          : null,
      createdAt: parseTs(data['createdAt']),
      updatedAt: parseTs(data['updatedAt']),
    );
  }
}
