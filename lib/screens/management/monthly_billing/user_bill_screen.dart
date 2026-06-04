import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/monthly_bill.dart';
import 'package:homestay/models/payment_request.dart';
import 'package:homestay/screens/management/monthly_billing/user_payment_screen.dart';
import 'package:homestay/services/monthly_billing_service.dart';
import 'package:homestay/services/payment_request_service.dart';
import 'package:homestay/services/user_services.dart';

final NumberFormat _vnd = NumberFormat('#,###', 'vi_VN');

class UserBillScreen extends StatefulWidget {
  const UserBillScreen({super.key});

  @override
  State<UserBillScreen> createState() => _UserBillScreenState();
}

class _UserBillScreenState extends State<UserBillScreen> {
  final MonthlyBillingService _service = MonthlyBillingService();
  final PaymentRequestService _prService = PaymentRequestService();

  String? _userId;
  bool _loadingUser = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final doc = await UserServices().getUserDoc();
    if (!mounted) return;
    setState(() {
      _userId = doc?.id;
      _loadingUser = false;
    });
  }

  Map<String, PaymentRequest> _mapRequests(List<PaymentRequest> requests) {
    final map = <String, PaymentRequest>{};

    for (final r in requests) {
      final existing = map[r.billId];
      if (existing == null) {
        map[r.billId] = r;
      } else if (r.status == PaymentRequestStatus.pending) {
        map[r.billId] = r;
      } else if (existing.status != PaymentRequestStatus.pending &&
          r.createdAt.isAfter(existing.createdAt)) {
        map[r.billId] = r;
      }
    }

    return map;
  }

  Color _statusColor(bool isPaid, PaymentRequest? req) {
    if (isPaid) return AppColors.success;
    if (req?.status == PaymentRequestStatus.pending) return AppColors.warning;
    if (req?.status == PaymentRequestStatus.rejected) return AppColors.error;
    return AppColors.warning;
  }

  String _statusLabel(bool isPaid, PaymentRequest? req) {
    if (isPaid) return 'Đã thanh toán';
    if (req?.status == PaymentRequestStatus.pending) return 'Chờ xác nhận';
    if (req?.status == PaymentRequestStatus.rejected) return 'Bị từ chối';
    return 'Chưa thanh toán';
  }

  IconData _statusIcon(bool isPaid, PaymentRequest? req) {
    if (isPaid) return Icons.check_circle_rounded;
    if (req?.status == PaymentRequestStatus.pending) {
      return Icons.hourglass_top_rounded;
    }
    if (req?.status == PaymentRequestStatus.rejected) {
      return Icons.cancel_rounded;
    }
    return Icons.radio_button_unchecked_rounded;
  }

  BoxDecoration _panelDecoration({double radius = 24}) {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.96),
      borderRadius: BorderRadius.circular(radius.r),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.pageGradient,
          ),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      decoration: _panelDecoration(radius: 28),
      child: Row(
        children: [
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              color: AppColors.primary,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bill của tôi',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  'Dịch vụ và tiền phòng hàng tháng',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingUser) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_userId == null || _userId!.isEmpty) {
      return _buildEmpty('Không thể tải thông tin người dùng');
    }

    return StreamBuilder<List<MonthlyBill>>(
      stream: _service.getMyFinalizedBills(_userId!),
      builder: (context, billSnap) {
        if (billSnap.connectionState == ConnectionState.waiting &&
            !billSnap.hasData) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final bills = billSnap.data ?? [];
        if (bills.isEmpty) {
          return _buildEmpty('Chưa có bill nào được chốt cho bạn');
        }

        return StreamBuilder<List<PaymentRequest>>(
          stream: _prService.getMyPaymentRequests(_userId!),
          builder: (context, prSnap) {
            final requestMap = _mapRequests(prSnap.data ?? []);
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
              itemCount: bills.length,
              itemBuilder: (_, i) {
                final bill = bills[i];
                return _buildBillCard(bill, requestMap[bill.id]);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBillCard(MonthlyBill bill, PaymentRequest? req) {
    final UserCharge? charge = bill.userCharges
        .cast<UserCharge?>()
        .firstWhere(
          (c) => c?.userId == _userId,
          orElse: () => null,
        );

    final isPaid = charge?.paymentStatus == PaymentStatus.paid;
    final statusColor = _statusColor(isPaid, req);

    return InkWell(
      borderRadius: BorderRadius.circular(24.r),
      onTap: () => _showDetail(bill, charge, req),
      child: Container(
        margin: EdgeInsets.only(bottom: 14.h),
        padding: EdgeInsets.all(16.w),
        decoration: _panelDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                _buildStatusBadge(
                  color: statusColor,
                  icon: _statusIcon(isPaid, req),
                  label: _statusLabel(isPaid, req),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    bill.monthKey,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Text(
              'Bill tháng ${bill.monthKey}',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              bill.branchName,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (charge != null) ...[
              SizedBox(height: 12.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildInfoRow(
                      icon: Icons.home_outlined,
                      label: 'Tiền phòng',
                      value: '${_vnd.format(charge.bedRentAmount)} đ',
                      valueColor: AppColors.secondary,
                    ),
                    SizedBox(height: 10.h),
                    _buildInfoRow(
                      icon: Icons.miscellaneous_services_outlined,
                      label: 'Tiền dịch vụ',
                      value: '${_vnd.format(charge.serviceTotal)} đ',
                      valueColor: AppColors.primary,
                    ),
                    SizedBox(height: 10.h),
                    _buildInfoRow(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'Tổng phải đóng',
                      value: '${_vnd.format(charge.finalAmount)} đ',
                    ),
                    if (isPaid && charge.paidAt != null) ...[
                      SizedBox(height: 10.h),
                      _buildInfoRow(
                        icon: Icons.check_circle_outline_rounded,
                        label: 'Đã thanh toán lúc',
                        value:
                            DateFormat('dd/MM/yyyy • HH:mm').format(charge.paidAt!),
                        valueColor: AppColors.success,
                      ),
                    ],
                    if (req?.status == PaymentRequestStatus.rejected &&
                        (req?.rejectionNote ?? '').isNotEmpty) ...[
                      SizedBox(height: 10.h),
                      _buildInfoRow(
                        icon: Icons.info_outline_rounded,
                        label: 'Lý do từ chối',
                        value: req!.rejectionNote,
                        valueColor: AppColors.error,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nhấn để xem chi tiết bill và gửi xác thực thanh toán',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textTertiary,
                  size: 20.sp,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge({
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28.w,
          height: 28.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.10),
          ),
          child: Icon(
            icon,
            size: 14.sp,
            color: AppColors.primary,
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: valueColor ?? AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty(String msg) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 56.sp,
              color: AppColors.textTertiary,
            ),
            SizedBox(height: 16.h),
            Text(
              msg,
              style: TextStyle(
                fontSize: 15.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(
    MonthlyBill bill,
    UserCharge? charge,
    PaymentRequest? req,
  ) {
    if (charge == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BillDetailSheet(
        bill: bill,
        charge: charge,
        paymentRequest: req,
        onPayTap: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserPaymentScreen(
                bill: bill,
                charge: charge,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BillDetailSheet extends StatelessWidget {
  final MonthlyBill bill;
  final UserCharge charge;
  final PaymentRequest? paymentRequest;
  final VoidCallback onPayTap;

  const _BillDetailSheet({
    required this.bill,
    required this.charge,
    required this.paymentRequest,
    required this.onPayTap,
  });

  bool get _isPaid => charge.paymentStatus == PaymentStatus.paid;
  bool get _isPending =>
      paymentRequest?.status == PaymentRequestStatus.pending;
  bool get _isRejected =>
      paymentRequest?.status == PaymentRequestStatus.rejected;

  Color get _statusColor {
    if (_isPaid) return AppColors.success;
    if (_isPending) return AppColors.warning;
    if (_isRejected) return AppColors.error;
    return AppColors.warning;
  }

  String get _statusLabel {
    if (_isPaid) return 'Đã thanh toán';
    if (_isPending) return 'Chờ xác nhận';
    if (_isRejected) return 'Bị từ chối';
    return 'Chưa thanh toán';
  }

  IconData get _statusIcon {
    if (_isPaid) return Icons.check_circle_rounded;
    if (_isPending) return Icons.hourglass_top_rounded;
    if (_isRejected) return Icons.cancel_rounded;
    return Icons.radio_button_unchecked_rounded;
  }

  BoxDecoration _panelDecoration({double radius = 24}) {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.98),
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius.r)),
      border: Border.all(color: AppColors.border),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.48,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, ctrl) {
        return Container(
          decoration: _panelDecoration(radius: 28),
          child: ListView(
            controller: ctrl,
            padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 32.h),
            children: [
              Center(
                child: Container(
                  width: 38.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bill tháng ${bill.monthKey}',
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          bill.branchName,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _statusBadge(),
                ],
              ),
              SizedBox(height: 16.h),
              _section(
                title: 'Thông tin của bạn',
                icon: Icons.person_outline_rounded,
                children: [
                  _row(
                    'Phòng',
                    charge.roomName.isNotEmpty ? charge.roomName : '—',
                  ),
                  _row(
                    'Giường',
                    charge.bedCode.isNotEmpty ? charge.bedCode : '—',
                  ),
                ],
              ),
              SizedBox(height: 14.h),
              _section(
                title: 'Chi tiết phí',
                icon: Icons.monetization_on_outlined,
                children: [
                  _row(
                    'Tiền phòng tháng',
                    '${_vnd.format(charge.bedRentAmount)} đ',
                    valueColor: AppColors.secondary,
                  ),
                  _row(
                    'Phí chung (chia đều)',
                    '${_vnd.format(charge.sharedTotal)} đ',
                  ),
                  _row(
                    'Phí riêng (trực tiếp)',
                    '${_vnd.format(charge.directTotal)} đ',
                  ),
                  Divider(height: 16.h, color: AppColors.border),
                  _row(
                    'Tổng phải đóng',
                    '${_vnd.format(charge.finalAmount)} đ',
                    valueColor: AppColors.primary,
                    valueBold: true,
                  ),
                  if (_isPaid && charge.paidAt != null)
                    _row(
                      'Thanh toán lúc',
                      DateFormat('dd/MM/yyyy HH:mm').format(charge.paidAt!),
                      valueColor: AppColors.success,
                    ),
                ],
              ),
              SizedBox(height: 14.h),
              _section(
                title: 'Dịch vụ áp dụng',
                icon: Icons.list_alt_rounded,
                children: _buildAppliedServices(),
              ),
              if (_isRejected &&
                  (paymentRequest?.rejectionNote ?? '').isNotEmpty) ...[
                SizedBox(height: 14.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: AppColors.error.withOpacity(0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16.sp,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lý do từ chối',
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              paymentRequest!.rejectionNote,
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: AppColors.error,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (!_isPaid) ...[
                SizedBox(height: 20.h),
                if (_isPending)
                  _pendingBanner()
                else
                  SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton.icon(
                      onPressed: onPayTap,
                      icon: Icon(
                        _isRejected
                            ? Icons.refresh_rounded
                            : Icons.payment_rounded,
                        color: Colors.white,
                        size: 18.sp,
                      ),
                      label: Text(
                        _isRejected ? 'Gửi lại xác thực' : 'Thanh toán',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor:
                            _isRejected ? AppColors.error : AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18.r),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _statusBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: _statusColor.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: _statusColor.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon, size: 14.sp, color: _statusColor),
          SizedBox(width: 6.w),
          Text(
            _statusLabel,
            style: TextStyle(
              fontSize: 11.5.sp,
              color: _statusColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingBanner() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.warning.withOpacity(0.30)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 16.sp,
            color: AppColors.warning,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              'Yêu cầu đang chờ admin xác nhận. Bạn sẽ nhận được phản hồi sau khi được kiểm tra.',
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.warning,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAppliedServices() {
    final myId = charge.userId;
    final applicable = bill.services.where((s) {
      if (s.type == ServiceType.shared) return true;
      return s.appliedUserIds.contains(myId);
    }).toList();

    if (applicable.isEmpty) {
      return [
        Text(
          'Không có dịch vụ nào',
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ];
    }

    return applicable.map((s) {
      final isDirect = s.type == ServiceType.direct;
      final color = isDirect ? AppColors.secondary : AppColors.primary;

      return Padding(
        padding: EdgeInsets.only(bottom: 8.h),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999.r),
                border: Border.all(color: color.withOpacity(0.18)),
              ),
              child: Text(
                isDirect ? 'Riêng' : 'Chung',
                style: TextStyle(
                  fontSize: 10.5.sp,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                s.name,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '${_vnd.format(s.amount)} đ',
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30.w,
                height: 30.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.10),
                ),
                child: Icon(
                  icon,
                  size: 15.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          ...children,
        ],
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    Color? valueColor,
    bool valueBold = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 138.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: valueColor ?? AppColors.textPrimary,
                fontWeight: valueBold ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}