import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/monthly_bill.dart';
import 'package:homestay/screens/management/monthly_billing/create_monthly_bill_screen.dart';
import 'package:homestay/screens/management/monthly_billing/monthly_bill_detail_screen.dart';
import 'package:homestay/services/monthly_billing_service.dart';

class MonthlyBillingManagementScreen extends StatefulWidget {
  const MonthlyBillingManagementScreen({super.key});

  @override
  State<MonthlyBillingManagementScreen> createState() =>
      _MonthlyBillingManagementScreenState();
}

class _MonthlyBillingManagementScreenState
    extends State<MonthlyBillingManagementScreen>
    with SingleTickerProviderStateMixin {
  final MonthlyBillingService _service = MonthlyBillingService();
  final NumberFormat _vnd = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  List<Map<String, dynamic>> _branches = [];
  String? _selectedBranchId;
  String? _selectedBranchName;
  String _filterStatus = 'all';
  bool _loadingBranches = true;

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animationController.forward();
    _loadBranches();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('branches')
          .orderBy('name')
          .get();

      if (!mounted) return;

      final branches = snap.docs
          .map(
            (d) => {
              'id': d.id,
              'name': (d.data()['name'] ?? '').toString(),
            },
          )
          .toList();

      _safeSetState(() {
        _branches = branches;
        _loadingBranches = false;
        if (branches.isNotEmpty) {
          _selectedBranchId = branches.first['id'];
          _selectedBranchName = branches.first['name'];
        }
      });
    } catch (_) {
      _safeSetState(() => _loadingBranches = false);
    }
  }

  Stream<List<MonthlyBill>> get _stream {
    if (_selectedBranchId == null) return const Stream.empty();

    return _service.getMonthlyBillsByBranch(
      _selectedBranchId!,
      status: _filterStatus == 'all' ? null : _filterStatus,
    );
  }

  Color _statusColor(BillStatus status) {
    switch (status) {
      case BillStatus.draft:
        return AppColors.warning;
      case BillStatus.finalized:
        return AppColors.success;
      case BillStatus.cancelled:
        return AppColors.error;
    }
  }

  IconData _statusIcon(BillStatus status) {
    switch (status) {
      case BillStatus.draft:
        return Icons.edit_note_rounded;
      case BillStatus.finalized:
        return Icons.check_circle_rounded;
      case BillStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }

  String _statusLabel(BillStatus status) {
    switch (status) {
      case BillStatus.draft:
        return 'Nháp';
      case BillStatus.finalized:
        return 'Đã chốt';
      case BillStatus.cancelled:
        return 'Đã hủy';
    }
  }

  void _openCreate() {
    if (_selectedBranchId == null || _selectedBranchName == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateMonthlyBillScreen(
          branchId: _selectedBranchId!,
          branchName: _selectedBranchName!,
        ),
      ),
    );
  }

  void _openDetail(MonthlyBill bill) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MonthlyBillDetailScreen(bill: bill),
      ),
    );
  }


  Widget _buildHeaderCard() {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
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
                  'Quản lý bill tháng',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _selectedBranchName == null
                      ? 'Theo dõi hóa đơn dịch vụ theo chi nhánh'
                      : 'Chi nhánh: $_selectedBranchName',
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
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required List<Widget> children,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildDropdownSection() {
    if (_branches.isEmpty) {
      return _buildSectionCard(
        children: [
          _buildSectionTitle('Chi nhánh'),
          SizedBox(height: 12.h),
          Text(
            'Không có chi nhánh nào để hiển thị',
            style: TextStyle(
              fontSize: 13.sp,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      );
    }

    return _buildSectionCard(
      children: [
        _buildSectionTitle('Chi nhánh'),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedBranchId,
              isExpanded: true,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.primary,
                size: 22.sp,
              ),
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              items: _branches
                  .map(
                    (b) => DropdownMenuItem<String>(
                      value: b['id'] as String,
                      child: Text(
                        (b['name'] ?? '').toString(),
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id == null) return;
                final branch = _branches.firstWhere((b) => b['id'] == id);
                _safeSetState(() {
                  _selectedBranchId = id;
                  _selectedBranchName = branch['name']?.toString();
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required String value,
    required String label,
    required Color color,
  }) {
    final selected = _filterStatus == value;

    return GestureDetector(
      onTap: () => _safeSetState(() => _filterStatus = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: selected ? color : AppColors.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterSection() {
    return _buildSectionCard(
      children: [
        _buildSectionTitle('Trạng thái bill'),
        SizedBox(height: 12.h),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip(
                value: 'all',
                label: 'Tất cả',
                color: AppColors.primary,
              ),
              SizedBox(width: 8.w),
              _buildFilterChip(
                value: 'draft',
                label: 'Nháp',
                color: AppColors.warning,
              ),
              SizedBox(width: 8.w),
              _buildFilterChip(
                value: 'finalized',
                label: 'Đã chốt',
                color: AppColors.success,
              ),
              SizedBox(width: 8.w),
              _buildFilterChip(
                value: 'cancelled',
                label: 'Đã hủy',
                color: AppColors.error,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(BillStatus status) {
    final color = _statusColor(status);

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
          Icon(_statusIcon(status), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _statusLabel(status),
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

  Widget _buildBillCard(MonthlyBill bill) {
    final paidCount = bill.userCharges
        .where((u) => u.paymentStatus == PaymentStatus.paid)
        .length;
    final total = bill.userCharges.length;
    final paidLabel = '$paidCount/$total người';

    return InkWell(
      borderRadius: BorderRadius.circular(24.r),
      onTap: () => _openDetail(bill),
      child: Container(
        margin: EdgeInsets.only(bottom: 14.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.96),
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8.h,
              spacing: 8.w,
              children: [
                _buildStatusBadge(bill.status),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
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
                    icon: Icons.monetization_on_outlined,
                    label: 'Tổng dịch vụ',
                    value: _vnd.format(bill.totalServiceAmount),
                  ),
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.people_outline_rounded,
                    label: 'Người dùng hợp lệ',
                    value: '${bill.eligibleUserCount} người',
                  ),
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Tổng cần thu',
                    value: _vnd.format(bill.totalExpectedCollection),
                  ),
                  if (bill.isFinalized) ...[
                    SizedBox(height: 10.h),
                    _buildInfoRow(
                      icon: Icons.payments_outlined,
                      label: 'Thanh toán',
                      value: paidLabel,
                      valueColor: paidCount == total
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                  ],
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.access_time_outlined,
                    label: 'Tạo lúc',
                    value: DateFormat('dd/MM/yyyy • HH:mm').format(bill.createdAt),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nhấn để xem chi tiết bill và trạng thái thu tiền',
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

  Widget _buildEmpty(String message) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 58.sp,
              color: AppColors.textTertiary,
            ),
            SizedBox(height: 14.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingBranches) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_selectedBranchId == null) {
      return _buildEmpty('Chưa có chi nhánh nào để hiển thị');
    }

    return StreamBuilder<List<MonthlyBill>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final bills = snap.data ?? [];

        if (bills.isEmpty) {
          return _buildEmpty('Chưa có bill nào cho chi nhánh này');
        }

        return ListView.builder(
          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 110.h),
          itemCount: bills.length,
          itemBuilder: (_, i) => _buildBillCard(bills[i]),
        );
      },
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
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  children: [
                    _buildHeaderCard(),
                    Expanded(
                      child: Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                            child: _buildDropdownSection(),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
                            child: _buildFilterSection(),
                          ),
                          Expanded(child: _buildBody()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        floatingActionButton: _selectedBranchId == null
            ? null
            : SizedBox(
                height: 54.h,
                child: FloatingActionButton.extended(
                  onPressed: _openCreate,
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                  icon: Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 20.sp,
                  ),
                  label: Text(
                    'Tạo bill',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}