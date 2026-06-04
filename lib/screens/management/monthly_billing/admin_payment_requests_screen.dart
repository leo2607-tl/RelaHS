import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/payment_request.dart';
import 'package:homestay/services/payment_request_service.dart';

final NumberFormat _vnd = NumberFormat('#,###', 'vi_VN');

class AdminPaymentRequestsScreen extends StatefulWidget {
  const AdminPaymentRequestsScreen({super.key});

  @override
  State<AdminPaymentRequestsScreen> createState() =>
      _AdminPaymentRequestsScreenState();
}

class _AdminPaymentRequestsScreenState extends State<AdminPaymentRequestsScreen> {
  final PaymentRequestService _service = PaymentRequestService();

  String _filterStatus = 'pending';
  List<Map<String, String>> _branches = [];
  String _selectedBranchId = 'all';
  String _selectedMonthKey = 'all';
  bool _loadingBranches = true;

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('branches')
          .orderBy('name')
          .get();

      final branches = <Map<String, String>>[
        {'id': 'all', 'name': 'Tất cả chi nhánh'},
        ...snap.docs.map(
          (d) => {
            'id': d.id,
            'name': (d.data()['name'] ?? '').toString(),
          },
        ),
      ];

      if (!mounted) return;
      setState(() {
        _branches = branches;
        _loadingBranches = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBranches = false);
    }
  }

  List<String> get _monthOptions {
    final now = DateTime.now();
    return [
      'all',
      ...List.generate(18, (i) {
        final d = DateTime(now.year, now.month - i);
        return '${d.year}-${d.month.toString().padLeft(2, '0')}';
      }),
    ];
  }

  Color _statusColor(PaymentRequestStatus s) {
    switch (s) {
      case PaymentRequestStatus.pending:
        return AppColors.warning;
      case PaymentRequestStatus.approved:
        return AppColors.success;
      case PaymentRequestStatus.rejected:
        return AppColors.error;
    }
  }

  String _statusLabel(PaymentRequestStatus s) {
    switch (s) {
      case PaymentRequestStatus.pending:
        return 'Chờ xử lý';
      case PaymentRequestStatus.approved:
        return 'Đã duyệt';
      case PaymentRequestStatus.rejected:
        return 'Đã từ chối';
    }
  }

  IconData _statusIcon(PaymentRequestStatus s) {
    switch (s) {
      case PaymentRequestStatus.pending:
        return Icons.hourglass_top_rounded;
      case PaymentRequestStatus.approved:
        return Icons.check_circle_rounded;
      case PaymentRequestStatus.rejected:
        return Icons.cancel_rounded;
    }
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

  List<PaymentRequest> _applyExtraFilters(List<PaymentRequest> requests) {
    return requests.where((req) {
      final branchOk = _selectedBranchId == 'all' ||
          ((req.branchId).isNotEmpty && req.branchId == _selectedBranchId) ||
          (_selectedBranchId != 'all' &&
              _branches.any((b) =>
                  b['id'] == _selectedBranchId &&
                  b['name'] == req.branchName));

      final monthOk =
          _selectedMonthKey == 'all' || req.monthKey == _selectedMonthKey;

      return branchOk && monthOk;
    }).toList();
  }

  void _resetFilters() {
    setState(() {
      _filterStatus = 'pending';
      _selectedBranchId = 'all';
      _selectedMonthKey = 'all';
    });
  }

  void _showDetail(PaymentRequest req) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RequestDetailSheet(
        request: req,
        service: _service,
        statusColor: _statusColor(req.status),
        statusLabel: _statusLabel(req.status),
        statusIcon: _statusIcon(req.status),
        onRefresh: () => setState(() {}),
      ),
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
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
                  child: _buildAdvancedFilterSection(),
                ),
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
              Icons.verified_user_rounded,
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
                  'Xác nhận thanh toán',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  'Lọc theo trạng thái, tháng và chi nhánh',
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

  Widget _buildAdvancedFilterSection() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bộ lọc yêu cầu',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 12.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip(
                  value: 'pending',
                  label: 'Chờ xử lý',
                  color: AppColors.warning,
                ),
                SizedBox(width: 8.w),
                _buildFilterChip(
                  value: 'approved',
                  label: 'Đã duyệt',
                  color: AppColors.success,
                ),
                SizedBox(width: 8.w),
                _buildFilterChip(
                  value: 'rejected',
                  label: 'Đã từ chối',
                  color: AppColors.error,
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: _buildDropdownField<String>(
                  label: 'Chi nhánh',
                  value: _selectedBranchId,
                  items: _branches.isEmpty
                      ? const [
                          DropdownMenuItem<String>(
                            value: 'all',
                            child: Text('Tất cả chi nhánh'),
                          ),
                        ]
                      : _branches
                          .map(
                            (b) => DropdownMenuItem<String>(
                              value: b['id'],
                              child: Text(b['name'] ?? ''),
                            ),
                          )
                          .toList(),
                  onChanged: _loadingBranches
                      ? null
                      : (v) => setState(() => _selectedBranchId = v ?? 'all'),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: _buildDropdownField<String>(
                  label: 'Tháng',
                  value: _selectedMonthKey,
                  items: _monthOptions
                      .map(
                        (m) => DropdownMenuItem<String>(
                          value: m,
                          child: Text(m == 'all' ? 'Tất cả tháng' : m),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedMonthKey = v ?? 'all'),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _resetFilters,
              icon: Icon(
                Icons.refresh_rounded,
                size: 16.sp,
                color: AppColors.textSecondary,
              ),
              label: Text(
                'Đặt lại bộ lọc',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5.sp,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 6.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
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
              items: items,
              onChanged: onChanged,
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
      onTap: () => setState(() => _filterStatus = value),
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

  Widget _buildBody() {
    return StreamBuilder<List<PaymentRequest>>(
      stream: _service.getAllRequests(status: _filterStatus),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final requests = _applyExtraFilters(snap.data ?? []);

        if (requests.isEmpty) {
          return _buildEmpty('Không có yêu cầu phù hợp với bộ lọc');
        }

        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 10.h),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${requests.length} yêu cầu phù hợp',
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 24.h),
                itemCount: requests.length,
                itemBuilder: (_, i) => _buildRequestCard(requests[i]),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRequestCard(PaymentRequest req) {
    final statusColor = _statusColor(req.status);

    return InkWell(
      borderRadius: BorderRadius.circular(24.r),
      onTap: () => _showDetail(req),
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
                  icon: _statusIcon(req.status),
                  label: _statusLabel(req.status),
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
                    req.monthKey,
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
              req.userName,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              '${req.branchName} • ${req.roomName.isNotEmpty ? req.roomName : "—"} • ${req.bedCode.isNotEmpty ? req.bedCode : "—"}',
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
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
                    icon: Icons.home_outlined,
                    label: 'Tiền phòng',
                    value: '${_vnd.format(req.bedRentPrice)} đ',
                    valueColor: AppColors.primary,
                  ),
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.miscellaneous_services_outlined,
                    label: 'Phí dịch vụ',
                    value: '${_vnd.format(req.serviceAmount)} đ',
                    valueColor: AppColors.primary,
                  ),
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Tổng cộng',
                    value: '${_vnd.format(req.totalAmount)} đ',
                  ),
                  SizedBox(height: 10.h),
                  _buildInfoRow(
                    icon: Icons.access_time_outlined,
                    label: 'Gửi lúc',
                    value: DateFormat('dd/MM/yyyy • HH:mm').format(req.createdAt),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nhấn để xem chi tiết chứng từ và xử lý yêu cầu',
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
              Icons.inbox_outlined,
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
}

class _RequestDetailSheet extends StatefulWidget {
  final PaymentRequest request;
  final PaymentRequestService service;
  final Color statusColor;
  final String statusLabel;
  final IconData statusIcon;
  final VoidCallback onRefresh;

  const _RequestDetailSheet({
    required this.request,
    required this.service,
    required this.statusColor,
    required this.statusLabel,
    required this.statusIcon,
    required this.onRefresh,
  });

  @override
  State<_RequestDetailSheet> createState() => _RequestDetailSheetState();
}

class _RequestDetailSheetState extends State<_RequestDetailSheet> {
  bool _processing = false;

  Future<void> _approve() async {
    setState(() => _processing = true);
    final result = await widget.service.approveRequest(widget.request.id);
    if (!mounted) return;
    setState(() => _processing = false);
    _snack(result, result.startsWith('Lỗi'));
    if (!result.startsWith('Lỗi')) {
      Navigator.pop(context);
      widget.onRefresh();
    }
  }

  Future<void> _showRejectDialog() async {
    final ctrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: Text(
          'Từ chối yêu cầu',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nhập lý do từ chối để gửi lại cho người dùng:',
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 10.h),
            TextField(
              controller: ctrl,
              maxLines: 3,
              maxLength: 200,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Lý do từ chối...',
                hintStyle: TextStyle(
                  fontSize: 12.sp,
                  color: AppColors.textTertiary,
                ),
                filled: true,
                fillColor: AppColors.secondaryBg,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14.w,
                  vertical: 12.h,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(color: AppColors.primary, width: 1.4),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Hủy',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
            child: Text(
              'Từ chối',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final note = ctrl.text.trim();
    if (note.isEmpty) {
      _snack('Lỗi: Vui lòng nhập lý do từ chối', true);
      return;
    }

    setState(() => _processing = true);
    final result = await widget.service.rejectRequest(widget.request.id, note);
    if (!mounted) return;
    setState(() => _processing = false);
    _snack(result, result.startsWith('Lỗi'));
    if (!result.startsWith('Lỗi')) {
      Navigator.pop(context);
      widget.onRefresh();
    }
  }

  void _snack(String msg, bool isError) {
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

  void _openImage(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: PhotoView(
            imageProvider: CachedNetworkImageProvider(url),
            minScale: PhotoViewComputedScale.contained,
          ),
        ),
      ),
    );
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
            width: 120.w,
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

  Widget _statusBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: widget.statusColor.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: widget.statusColor.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(widget.statusIcon, size: 14.sp, color: widget.statusColor),
          SizedBox(width: 6.w),
          Text(
            widget.statusLabel,
            style: TextStyle(
              fontSize: 11.5.sp,
              color: widget.statusColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final isPending = req.status == PaymentRequestStatus.pending;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.98),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
            border: Border.all(color: AppColors.border),
          ),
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
                          req.userName,
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'Tháng ${req.monthKey} • ${req.branchName}',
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
                title: 'Thông tin',
                icon: Icons.person_outline_rounded,
                children: [
                  _row('Chi nhánh', req.branchName),
                  _row('Phòng', req.roomName.isNotEmpty ? req.roomName : '—'),
                  _row('Giường', req.bedCode.isNotEmpty ? req.bedCode : '—'),
                  _row(
                    'Gửi lúc',
                    DateFormat('dd/MM/yyyy HH:mm').format(req.createdAt),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              _section(
                title: 'Chi phí',
                icon: Icons.monetization_on_outlined,
                children: [
                  _row(
                    'Tiền phòng',
                    '${_vnd.format(req.bedRentPrice)} đ',
                    valueColor: AppColors.primary,
                  ),
                  _row(
                    'Phí dịch vụ',
                    '${_vnd.format(req.serviceAmount)} đ',
                    valueColor: AppColors.primary,
                  ),
                  Divider(height: 16.h, color: AppColors.border),
                  _row(
                    'Tổng cộng',
                    '${_vnd.format(req.totalAmount)} đ',
                    valueColor: AppColors.primary,
                    valueBold: true,
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              _section(
                title: 'Ảnh xác thực (${req.proofImageUrls.length})',
                icon: Icons.photo_library_outlined,
                children: req.proofImageUrls.isEmpty
                    ? [
                        Text(
                          'Không có ảnh',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textTertiary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ]
                    : [
                        SizedBox(
                          height: 120.h,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: req.proofImageUrls.length,
                            separatorBuilder: (_, _) => SizedBox(width: 10.w),
                            itemBuilder: (_, i) {
                              final url = req.proofImageUrls[i];
                              return GestureDetector(
                                onTap: () => _openImage(url),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16.r),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16.r),
                                    child: CachedNetworkImage(
                                      imageUrl: url,
                                      width: 104.w,
                                      height: 120.h,
                                      fit: BoxFit.cover,
                                      placeholder: (_, __) => Container(
                                        width: 104.w,
                                        height: 120.h,
                                        color: AppColors.secondaryBg,
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            color: AppColors.primary,
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                      errorWidget: (_, __, ___) => Container(
                                        width: 104.w,
                                        height: 120.h,
                                        color: AppColors.secondaryBg,
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: AppColors.textTertiary,
                                          size: 22.sp,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
              ),
              if (req.status == PaymentRequestStatus.rejected &&
                  req.rejectionNote.isNotEmpty) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(18.r),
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
                              req.rejectionNote,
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
              if (isPending) ...[
                SizedBox(height: 20.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _processing ? null : _showRejectDialog,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppColors.error.withOpacity(0.7),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                        ),
                        child: Text(
                          'Từ chối',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _processing ? null : _approve,
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: AppColors.success,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                        ),
                        child: _processing
                            ? SizedBox(
                                width: 20.w,
                                height: 20.w,
                                child: const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                'Xác nhận',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}