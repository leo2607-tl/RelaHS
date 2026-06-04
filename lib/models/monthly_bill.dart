import 'package:cloud_firestore/cloud_firestore.dart';

enum BillStatus { draft, finalized, cancelled }

enum ServiceType { shared, direct }

enum PaymentStatus { unpaid, paid }

// ─── ServiceItem ─────────────────────────────────────────────────────────────

class ServiceItem {
  final String name;
  final double amount;
  final ServiceType type;
  final List<String> appliedUserIds;
  final String note;

  const ServiceItem({
    required this.name,
    required this.amount,
    required this.type,
    required this.appliedUserIds,
    required this.note,
  });

  factory ServiceItem.fromMap(Map<String, dynamic> map) => ServiceItem(
        name: (map['name'] ?? '').toString(),
        amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
        type: map['type'] == 'direct' ? ServiceType.direct : ServiceType.shared,
        appliedUserIds: List<String>.from(map['appliedUserIds'] ?? []),
        note: (map['note'] ?? '').toString(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'amount': amount,
        'type': type == ServiceType.direct ? 'direct' : 'shared',
        'appliedUserIds': appliedUserIds,
        'note': note,
      };
}

// ─── SnapshotUser ─────────────────────────────────────────────────────────────

class SnapshotUser {
  final String userId;
  final String userName;
  final String branchId;
  final String roomId;
  final String roomName;
  final String bedId;
  final String bedCode;
  final double bedPrice;

  const SnapshotUser({
    required this.userId,
    required this.userName,
    required this.branchId,
    required this.roomId,
    required this.roomName,
    required this.bedId,
    required this.bedCode,
    this.bedPrice = 0.0,
  });

  factory SnapshotUser.fromMap(Map<String, dynamic> map) => SnapshotUser(
        userId: (map['userId'] ?? '').toString(),
        userName: (map['userName'] ?? '').toString(),
        branchId: (map['branchId'] ?? '').toString(),
        roomId: (map['roomId'] ?? '').toString(),
        roomName: (map['roomName'] ?? '').toString(),
        bedId: (map['bedId'] ?? '').toString(),
        bedCode: (map['bedCode'] ?? '').toString(),
        bedPrice: (map['bedPrice'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'userName': userName,
        'branchId': branchId,
        'roomId': roomId,
        'roomName': roomName,
        'bedId': bedId,
        'bedCode': bedCode,
        'bedPrice': bedPrice,
      };
}

// ─── UserCharge ───────────────────────────────────────────────────────────────

class UserCharge {
  final String userId;
  final String userName;
  final String roomId;
  final String roomName;
  final String bedId;
  final String bedCode;
  final double sharedTotal;
  final double directTotal;
  final double bedRentAmount;
  final double finalAmount;
  final PaymentStatus paymentStatus;
  final DateTime? paidAt;

  const UserCharge({
    required this.userId,
    required this.userName,
    required this.roomId,
    required this.roomName,
    required this.bedId,
    required this.bedCode,
    required this.sharedTotal,
    required this.directTotal,
    this.bedRentAmount = 0.0,
    required this.finalAmount,
    required this.paymentStatus,
    this.paidAt,
  });

  double get serviceTotal => sharedTotal + directTotal;

  factory UserCharge.fromMap(Map<String, dynamic> map) => UserCharge(
        userId: (map['userId'] ?? '').toString(),
        userName: (map['userName'] ?? '').toString(),
        roomId: (map['roomId'] ?? '').toString(),
        roomName: (map['roomName'] ?? '').toString(),
        bedId: (map['bedId'] ?? '').toString(),
        bedCode: (map['bedCode'] ?? '').toString(),
        sharedTotal: (map['sharedTotal'] as num?)?.toDouble() ?? 0.0,
        directTotal: (map['directTotal'] as num?)?.toDouble() ?? 0.0,
        bedRentAmount: (map['bedRentAmount'] as num?)?.toDouble() ?? 0.0,
        finalAmount: (map['finalAmount'] as num?)?.toDouble() ?? 0.0,
        paymentStatus:
            map['paymentStatus'] == 'paid' ? PaymentStatus.paid : PaymentStatus.unpaid,
        paidAt: map['paidAt'] is Timestamp
            ? (map['paidAt'] as Timestamp).toDate()
            : null,
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'userName': userName,
        'roomId': roomId,
        'roomName': roomName,
        'bedId': bedId,
        'bedCode': bedCode,
        'sharedTotal': sharedTotal,
        'directTotal': directTotal,
        'bedRentAmount': bedRentAmount,
        'finalAmount': finalAmount,
        'paymentStatus': paymentStatus == PaymentStatus.paid ? 'paid' : 'unpaid',
        'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
      };
}

// ─── MonthlyBill ──────────────────────────────────────────────────────────────

class MonthlyBill {
  final String id;
  final String branchId;
  final String branchName;
  final String monthKey;
  final DateTime billingDate;
  final BillStatus status;
  final List<ServiceItem> services;
  final List<String> snapshotUserIds;
  final List<SnapshotUser> snapshotUsers;
  final int eligibleUserCount;
  final double totalSharedAmount;
  final double totalDirectAmount;
  final double totalServiceAmount;
  final double totalBedRentAmount;
  final double totalExpectedCollection;
  final List<UserCharge> userCharges;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? finalizedAt;

  const MonthlyBill({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.monthKey,
    required this.billingDate,
    required this.status,
    required this.services,
    required this.snapshotUserIds,
    required this.snapshotUsers,
    required this.eligibleUserCount,
    required this.totalSharedAmount,
    required this.totalDirectAmount,
    required this.totalServiceAmount,
    this.totalBedRentAmount = 0.0,
    required this.totalExpectedCollection,
    required this.userCharges,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.finalizedAt,
  });

  factory MonthlyBill.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    BillStatus parseStatus(String s) {
      switch (s) {
        case 'finalized':
          return BillStatus.finalized;
        case 'cancelled':
          return BillStatus.cancelled;
        default:
          return BillStatus.draft;
      }
    }

    DateTime parseTs(dynamic ts) =>
        ts is Timestamp ? ts.toDate() : DateTime.now();

    return MonthlyBill(
      id: doc.id,
      branchId: (data['branchId'] ?? '').toString(),
      branchName: (data['branchName'] ?? '').toString(),
      monthKey: (data['monthKey'] ?? '').toString(),
      billingDate: parseTs(data['billingDate']),
      status: parseStatus((data['status'] ?? '').toString()),
      services: List<Map<String, dynamic>>.from(data['services'] ?? [])
          .map(ServiceItem.fromMap)
          .toList(),
      snapshotUserIds: List<String>.from(data['snapshotUserIds'] ?? []),
      snapshotUsers: List<Map<String, dynamic>>.from(data['snapshotUsers'] ?? [])
          .map(SnapshotUser.fromMap)
          .toList(),
      eligibleUserCount: (data['eligibleUserCount'] as num?)?.toInt() ?? 0,
      totalSharedAmount: (data['totalSharedAmount'] as num?)?.toDouble() ?? 0.0,
      totalDirectAmount: (data['totalDirectAmount'] as num?)?.toDouble() ?? 0.0,
      totalServiceAmount: (data['totalServiceAmount'] as num?)?.toDouble() ?? 0.0,
      totalBedRentAmount: (data['totalBedRentAmount'] as num?)?.toDouble() ?? 0.0,
      totalExpectedCollection:
          (data['totalExpectedCollection'] as num?)?.toDouble() ?? 0.0,
      userCharges: List<Map<String, dynamic>>.from(data['userCharges'] ?? [])
          .map(UserCharge.fromMap)
          .toList(),
      createdBy: (data['createdBy'] ?? '').toString(),
      createdAt: parseTs(data['createdAt']),
      updatedAt: parseTs(data['updatedAt']),
      finalizedAt:
          data['finalizedAt'] is Timestamp ? (data['finalizedAt'] as Timestamp).toDate() : null,
    );
  }

  bool get isDraft => status == BillStatus.draft;
  bool get isFinalized => status == BillStatus.finalized;
  bool get isCancelled => status == BillStatus.cancelled;
}
