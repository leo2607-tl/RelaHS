import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/monthly_bill.dart';
import 'package:homestay/services/monthly_billing_service.dart';

class MonthlyBillDetailScreen extends StatefulWidget {
  final MonthlyBill bill;

  const MonthlyBillDetailScreen({super.key, required this.bill});

  @override
  State<MonthlyBillDetailScreen> createState() =>
      _MonthlyBillDetailScreenState();
}

class _MonthlyBillDetailScreenState extends State<MonthlyBillDetailScreen>
    with SingleTickerProviderStateMixin {
  final MonthlyBillingService _service = MonthlyBillingService();
  final NumberFormat _vnd =
      NumberFormat.currency(locale: 'vi_VN', symbol: '₫', decimalDigits: 0);

  late TabController _tabController;
  late MonthlyBill _bill;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _bill = widget.bill;
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refreshBill() async {
    final updated = await _service.getMonthlyBillDetail(_bill.id);
    if (!mounted || updated == null) return;
    setState(() => _bill = updated);
  }

  Future<void> _finalize() async {
    final confirmed = await _showConfirmDialog(
      title: 'Chốt bill?',
      body:
          'Sau khi chốt, bill sẽ không thể chỉnh sửa. Hành động này không thể hoàn tác.',
      confirmLabel: 'Chốt bill',
      confirmColor: AppColors.primary,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    final result = await _service.finalizeMonthlyServiceBill(_bill.id);
    if (!mounted) return;

    setState(() => _processing = false);
    _showSnack(result);

    if (!result.startsWith('Lỗi')) {
      await _refreshBill();
    }
  }

  Future<void> _cancel() async {
    final confirmed = await _showConfirmDialog(
      title: 'Hủy bill?',
      body: 'Bill sẽ bị đánh dấu là đã hủy. Không thể hoàn tác.',
      confirmLabel: 'Hủy bill',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    final result = await _service.cancelMonthlyBill(_bill.id);
    if (!mounted) return;

    setState(() => _processing = false);
    _showSnack(result);

    if (!result.startsWith('Lỗi')) {
      await _refreshBill();
    }
  }

  Future<void> _markUserPaid(UserCharge charge) async {
    if (!_bill.isFinalized) return;
    if (charge.paymentStatus == PaymentStatus.paid) return;

    final confirmed = await _showConfirmDialog(
      title: 'Xác nhận thanh toán?',
      body:
          '${charge.userName} đã thanh toán ${_vnd.format(charge.finalAmount)} (bao gồm tiền phòng)?',
      confirmLabel: 'Xác nhận',
      confirmColor: AppColors.success,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    final result =
        await _service.markUserPayment(_bill.id, charge.userId, paid: true);
    if (!mounted) return;

    setState(() => _processing = false);
    _showSnack(result);

    if (!result.startsWith('Lỗi')) {
      await _refreshBill();
    }
  }

  Future<void> _markUserUnpaid(UserCharge charge) async {
    if (!_bill.isFinalized) return;
    if (charge.paymentStatus == PaymentStatus.unpaid) return;

    final confirmed = await _showConfirmDialog(
      title: 'Đánh dấu chưa thanh toán?',
      body: 'Hoàn tác trạng thái thanh toán của ${charge.userName}?',
      confirmLabel: 'Xác nhận',
      confirmColor: AppColors.warning,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);
    final result =
        await _service.markUserPayment(_bill.id, charge.userId, paid: false);
    if (!mounted) return;

    setState(() => _processing = false);
    _showSnack(result);

    if (!result.startsWith('Lỗi')) {
      await _refreshBill();
    }
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String body,
    required String confirmLabel,
    required Color confirmColor,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        titlePadding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 8.h),
        contentPadding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 8.h),
        actionsPadding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          body,
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textSecondary,
            height: 1.55,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Đóng',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: confirmColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              confirmLabel,
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSnack(String msg) {
    if (!mounted) return;

    final isError = msg.startsWith('Lỗi');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? AppColors.error : AppColors.success,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
      ),
    );
  }

  Color _billStatusColor(BillStatus s) {
    switch (s) {
      case BillStatus.draft:
        return AppColors.warning;
      case BillStatus.finalized:
        return AppColors.success;
      case BillStatus.cancelled:
        return AppColors.error;
    }
  }

  String _billStatusLabel(BillStatus s) {
    switch (s) {
      case BillStatus.draft:
        return 'Nháp';
      case BillStatus.finalized:
        return 'Đã chốt';
      case BillStatus.cancelled:
        return 'Đã hủy';
    }
  }

  IconData _billStatusIcon(BillStatus s) {
    switch (s) {
      case BillStatus.draft:
        return Icons.edit_note_rounded;
      case BillStatus.finalized:
        return Icons.check_circle_rounded;
      case BillStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }

  BoxDecoration _panelDecoration({
    double radius = 24,
    EdgeInsetsGeometry? padding,
  }) {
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
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.pageGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _buildHeader(),
                  SizedBox(height: 14.h),
                  _buildSummaryCard(),
                  SizedBox(height: 14.h),
                  _buildTabBar(),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildOverviewTab(),
                        _buildServicesTab(),
                        _buildUsersTab(),
                      ],
                    ),
                  ),
                ],
              ),
              if (_processing)
                Positioned.fill(
                  child: ColoredBox(
                    color: const Color(0x33000000),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _bill.isDraft ? _buildActionBar() : null,
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
      decoration: _panelDecoration(radius: 28),
      child: Row(
        children: [
          SizedBox(width: 12.w),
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
                  'Bill tháng ${_bill.monthKey}',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _bill.branchName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          _statusBadge(_bill.status),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    final paidCount = _bill.userCharges
        .where((u) => u.paymentStatus == PaymentStatus.paid)
        .length;
    final totalUsers = _bill.userCharges.length;
    final paidAmount = _bill.userCharges
        .where((u) => u.paymentStatus == PaymentStatus.paid)
        .fold(0.0, (acc, u) => acc + u.finalAmount);

    final collectionColor = _bill.isFinalized
        ? (paidCount == totalUsers ? AppColors.success : AppColors.warning)
        : AppColors.primary;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Row(
        children: [
          _summaryTile(
            icon: Icons.miscellaneous_services_outlined,
            label: 'Dịch vụ',
            value: _vnd.format(_bill.totalServiceAmount),
            color: AppColors.primary,
          ),
          _vDivider(),
          _summaryTile(
            icon: Icons.home_outlined,
            label: 'Tiền phòng',
            value: _vnd.format(_bill.totalBedRentAmount),
            color: AppColors.warning,
          ),
          _vDivider(),
          _summaryTile(
            icon: Icons.account_balance_wallet_outlined,
            label: _bill.isFinalized ? 'Thu được' : 'Dự thu',
            value: _bill.isFinalized
                ? _vnd.format(paidAmount)
                : _vnd.format(_bill.totalExpectedCollection),
            color: collectionColor,
          ),
        ],
      ),
    );
  }

  Widget _summaryTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19.sp, color: color),
          ),
          SizedBox(height: 8.h),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5.sp,
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5.sp,
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vDivider() {
    return Container(
      width: 1,
      height: 52.h,
      margin: EdgeInsets.symmetric(horizontal: 8.w),
      color: AppColors.border,
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(5.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: AppColors.primary.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: AppColors.primary.withOpacity(0.16),
          ),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w700,
        ),
        tabs: const [
          Tab(text: 'Tổng quan'),
          Tab(text: 'Dịch vụ'),
          Tab(text: 'Users'),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    final paidAmt = _bill.userCharges
        .where((u) => u.paymentStatus == PaymentStatus.paid)
        .fold(0.0, (a, u) => a + u.finalAmount);
    final unpaidAmt = _bill.totalExpectedCollection - paidAmt;
    final paidCount = _bill.userCharges
        .where((u) => u.paymentStatus == PaymentStatus.paid)
        .length;

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 24.h),
      children: [
        _card(
          title: 'Thông tin bill',
          icon: Icons.receipt_long_outlined,
          children: [
            _row('Cơ sở', _bill.branchName),
            _row('Tháng', _bill.monthKey),
            _row('Trạng thái', _billStatusLabel(_bill.status),
                valueColor: _billStatusColor(_bill.status)),
            _row('Số dịch vụ', '${_bill.services.length} dịch vụ'),
            _row('User hợp lệ', '${_bill.eligibleUserCount} người'),
            _row(
              'Tạo lúc',
              DateFormat('dd/MM/yyyy • HH:mm').format(_bill.createdAt),
            ),
            if (_bill.finalizedAt != null)
              _row(
                'Chốt lúc',
                DateFormat('dd/MM/yyyy • HH:mm').format(_bill.finalizedAt!),
                valueColor: AppColors.success,
              ),
          ],
        ),
        SizedBox(height: 14.h),
        _card(
          title: 'Thống kê tài chính',
          icon: Icons.bar_chart_rounded,
          children: [
            _row(
              'Phí chung (shared)',
              _vnd.format(_bill.totalSharedAmount),
            ),
            _row(
              'Phí riêng (direct)',
              _vnd.format(_bill.totalDirectAmount),
            ),
            _row(
              'Tổng phí dịch vụ',
              _vnd.format(_bill.totalServiceAmount),
              valueColor: AppColors.primary,
            ),
            _row(
              'Tổng tiền phòng',
              _vnd.format(_bill.totalBedRentAmount),
              valueColor: AppColors.warning,
            ),
            Divider(height: 18.h, color: AppColors.border),
            _row(
              'Dự thu tổng cộng',
              _vnd.format(_bill.totalExpectedCollection),
              valueColor: AppColors.textPrimary,
            ),
            if (_bill.isFinalized) ...[
              Divider(height: 18.h, color: AppColors.border),
              _row(
                'Đã thu',
                '${_vnd.format(paidAmt)} ($paidCount người)',
                valueColor: AppColors.success,
              ),
              _row(
                'Còn nợ',
                '${_vnd.format(unpaidAmt)} '
                    '(${_bill.userCharges.length - paidCount} người)',
                valueColor:
                    unpaidAmt > 0 ? AppColors.error : AppColors.success,
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildServicesTab() {
    if (_bill.services.isEmpty) {
      return _empty('Không có dịch vụ nào');
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 24.h),
      itemCount: _bill.services.length,
      itemBuilder: (_, i) => _buildServiceTile(_bill.services[i], i),
    );
  }

  Widget _buildServiceTile(ServiceItem svc, int index) {
    final isDirect = svc.type == ServiceType.direct;
    final color = isDirect ? AppColors.warning : AppColors.primary;

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8.h,
            spacing: 8.w,
            children: [
              Text(
                '${index + 1}. ${svc.name}',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(999.r),
                  border: Border.all(color: color.withOpacity(0.22)),
                ),
                child: Text(
                  isDirect ? 'Riêng' : 'Chia đều',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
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
                _infoRow(
                  icon: Icons.monetization_on_outlined,
                  label: 'Số tiền',
                  value: _vnd.format(svc.amount),
                  valueColor: color,
                ),
                if (isDirect) ...[
                  SizedBox(height: 10.h),
                  _infoRow(
                    icon: Icons.people_outline_rounded,
                    label: 'Áp dụng cho',
                    value: '${svc.appliedUserIds.length} người',
                  ),
                ],
                if (svc.note.isNotEmpty) ...[
                  SizedBox(height: 10.h),
                  _infoRow(
                    icon: Icons.notes_rounded,
                    label: 'Ghi chú',
                    value: svc.note,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsersTab() {
    if (_bill.userCharges.isEmpty) {
      return _empty('Không có user nào trong bill này');
    }

    final charges = List<UserCharge>.from(_bill.userCharges);
    if (_bill.isFinalized) {
      charges.sort((a, b) {
        if (a.paymentStatus == b.paymentStatus) return 0;
        return a.paymentStatus == PaymentStatus.unpaid ? -1 : 1;
      });
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 24.h),
      itemCount: charges.length,
      itemBuilder: (_, i) => _buildUserChargeTile(charges[i]),
    );
  }

  Widget _buildUserChargeTile(UserCharge charge) {
    final isPaid = charge.paymentStatus == PaymentStatus.paid;
    final statusColor = isPaid ? AppColors.success : AppColors.warning;

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      charge.userName,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '${charge.roomName} · ${charge.bedCode}',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AppColors.textTertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_bill.isFinalized)
                InkWell(
                  borderRadius: BorderRadius.circular(999.r),
                  onTap: () =>
                      isPaid ? _markUserUnpaid(charge) : _markUserPaid(charge),
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(999.r),
                      border: Border.all(color: statusColor.withOpacity(0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPaid
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 14.sp,
                          color: statusColor,
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          isPaid ? 'Đã TT' : 'Chưa TT',
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: AppColors.warning.withOpacity(0.22),
                    ),
                  ),
                  child: Text(
                    'Nháp',
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: AppColors.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 12.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _amountChip('Phòng', charge.bedRentAmount, AppColors.warning),
                SizedBox(width: 8.w),
                _amountChip('Shared', charge.sharedTotal, AppColors.primary),
                SizedBox(width: 8.w),
                _amountChip('Direct', charge.directTotal, AppColors.error),
                SizedBox(width: 12.w),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Tổng phải trả',
                        style: TextStyle(
                          fontSize: 10.sp,
                          color: AppColors.textTertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        _vnd.format(charge.finalAmount),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isPaid && charge.paidAt != null) ...[
            SizedBox(height: 10.h),
            Text(
              'Thanh toán lúc: ${DateFormat('dd/MM/yyyy • HH:mm').format(charge.paidAt!)}',
              style: TextStyle(
                fontSize: 11.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _amountChip(String label, double amount, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5.sp,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            _vnd.format(amount),
            style: TextStyle(
              fontSize: 11.sp,
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar() {
    return SafeArea(
      child: Container(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.98),
          border: Border(
            top: BorderSide(color: AppColors.border),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _processing ? null : _cancel,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                icon: Icon(
                  Icons.cancel_outlined,
                  size: 18.sp,
                  color: AppColors.error,
                ),
                label: Text(
                  'Hủy bill',
                  style: TextStyle(
                    color: AppColors.error,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _processing ? null : _finalize,
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                icon: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18.sp,
                  color: Colors.white,
                ),
                label: Text(
                  'Chốt bill',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(BillStatus s) {
    final color = _billStatusColor(s);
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
          Icon(_billStatusIcon(s), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _billStatusLabel(s),
            style: TextStyle(
              fontSize: 11.5.sp,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.10),
                ),
                child: Icon(
                  icon,
                  color: AppColors.primary,
                  size: 17.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          ...children,
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: valueColor ?? AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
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

  Widget _empty(String msg) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 54.sp,
              color: AppColors.textTertiary,
            ),
            SizedBox(height: 12.h),
            Text(
              msg,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}