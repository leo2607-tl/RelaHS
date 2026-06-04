import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/contract_management/contract_edit.dart';
import 'package:homestay/services/contract_services.dart';

class ContractExtensionDetailScreen extends StatefulWidget {
  final String requestId;
  final bool isAdmin;

  const ContractExtensionDetailScreen({
    super.key,
    required this.requestId,
    this.isAdmin = false,
  });

  @override
  State<ContractExtensionDetailScreen> createState() =>
      _ContractExtensionDetailScreenState();
}

class _ContractExtensionDetailScreenState
    extends State<ContractExtensionDetailScreen>
    with SingleTickerProviderStateMixin {
  final ContractServices _contractServices = ContractServices();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _isLoading = true;
  bool _isProcessing = false;
  bool _isRefreshing = false;

  Map<String, dynamic>? _requestData;
  DocumentSnapshot<Map<String, dynamic>>? _contractDoc;

  final Map<String, String> _userNameCache = {};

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
    _loadData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) {
      _safeSetState(() => _isLoading = true);
    }

    try {
      final requestDoc =
          await _contractServices.getExtensionRequestById(widget.requestId);

      if (!requestDoc.exists || requestDoc.data() == null) {
        _safeSetState(() {
          _requestData = null;
          _contractDoc = null;
          _isLoading = false;
        });
        return;
      }

      final requestMap = requestDoc.data()!;
      final contractId = _displayValue(requestMap['contractId'], fallback: '');

      DocumentSnapshot<Map<String, dynamic>>? loadedContract;

      if (contractId.isNotEmpty) {
        final contractSnapshot = await _contractServices.getContractById(contractId);
        if (contractSnapshot.exists) {
          loadedContract = contractSnapshot;
        }
      }

      _safeSetState(() {
        _requestData = requestMap;
        _contractDoc = loadedContract;
        _isLoading = false;
      });
    } catch (e) {
      _safeSetState(() => _isLoading = false);
      _showSnackBar('Lỗi tải chi tiết yêu cầu gia hạn: $e', isError: true);
    }
  }

  Future<void> _onRefresh() async {
    _safeSetState(() => _isRefreshing = true);
    try {
      await _loadData(silent: true);
    } finally {
      _safeSetState(() => _isRefreshing = false);
    }
  }

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String _normalizeRequestStatus(dynamic raw) {
    final status = (raw ?? '').toString().trim().toLowerCase();
    switch (status) {
      case 'pending':
        return 'pending';
      case 'confirmed':
        return 'confirmed';
      case 'approved':
        return 'approved';
      case 'rejected':
        return 'rejected';
      default:
        return 'unknown';
    }
  }

  String _requestStatusLabel(String status) {
    switch (_normalizeRequestStatus(status)) {
      case 'pending':
        return 'Chờ xử lý';
      case 'confirmed':
        return 'Đã xác nhận';
      case 'approved':
        return 'Đã duyệt';
      case 'rejected':
        return 'Từ chối';
      default:
        return 'Không rõ';
    }
  }

  Color _requestStatusColor(String status) {
    switch (_normalizeRequestStatus(status)) {
      case 'pending':
        return AppColors.warning;
      case 'confirmed':
        return AppColors.info;
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _requestStatusIcon(String status) {
    switch (_normalizeRequestStatus(status)) {
      case 'pending':
        return Icons.schedule_rounded;
      case 'confirmed':
        return Icons.task_alt_rounded;
      case 'approved':
        return Icons.verified_rounded;
      case 'rejected':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _contractStatusLabel(String status) {
    switch (status.trim()) {
      case 'active':
        return 'Đang hiệu lực';
      case 'expired':
        return 'Hết hạn';
      case 'terminated':
        return 'Chấm dứt';
      case 'pending_extension':
      case 'pendingextension':
        return 'Chờ gia hạn';
      default:
        return 'Không rõ';
    }
  }

  Color _contractStatusColor(String status) {
    switch (status.trim()) {
      case 'active':
        return AppColors.success;
      case 'expired':
        return AppColors.error;
      case 'terminated':
        return AppColors.textSecondary;
      case 'pending_extension':
      case 'pendingextension':
        return AppColors.warning;
      default:
        return AppColors.info;
    }
  }

  String _contractTypeLabel(String type) {
    switch (type.trim()) {
      case 'rental_contract':
      case 'rentalcontract':
        return 'Hợp đồng thuê nhà';
      case 'other_contract':
      case 'othercontract':
        return 'Hợp đồng khác';
      default:
        return 'Không rõ loại';
    }
  }

  Color _contractTypeColor(String type) {
    switch (type.trim()) {
      case 'rental_contract':
      case 'rentalcontract':
        return AppColors.info;
      case 'other_contract':
      case 'othercontract':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String _formatDateTime(dynamic value) {
    final date = _toDateTime(value);
    if (date == null) return 'N/A';

    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    final hh = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');

    return '$dd/$mm/$yyyy • $hh:$min';
  }

  String _formatDateOnly(dynamic value) {
    final date = _toDateTime(value);
    if (date == null) return 'Chưa có';

    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();

    return '$dd/$mm/$yyyy';
  }

  Future<String> _getUserName(String userId) async {
    final uid = userId.trim();
    if (uid.isEmpty) return 'Không xác định';
    if (_userNameCache.containsKey(uid)) return _userNameCache[uid]!;

    try {
      final doc = await _firestore.collection('user').doc(uid).get();
      if (!doc.exists) return 'Không xác định';

      final data = doc.data() ?? {};
      final name = _displayValue(data['name'], fallback: 'Không xác định');
      _userNameCache[uid] = name;
      return name;
    } catch (_) {
      return 'Không xác định';
    }
  }

  Future<void> _rejectRequest() async {
    if (_requestData == null) return;

    _safeSetState(() => _isProcessing = true);
    try {
      final result = await _contractServices.updateExtensionRequestStatus(
        requestId: widget.requestId,
        status: 'rejected',
      );

      if (!mounted) return;
      _showSnackBar(result, isError: result.startsWith('Lỗi'));
      if (!result.startsWith('Lỗi')) {
        await _loadData(silent: true);
      }
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  Future<void> _approveQuickly() async {
    if (_requestData == null) return;

    _safeSetState(() => _isProcessing = true);
    try {
      final result = await _contractServices.updateExtensionRequestStatus(
        requestId: widget.requestId,
        status: 'approved',
        approvedAdditionalYears: 1,
      );

      if (!mounted) return;
      _showSnackBar(result, isError: result.startsWith('Lỗi'));
      if (!result.startsWith('Lỗi')) {
        await _loadData(silent: true);
      }
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  Future<void> _openAdvancedApproval() async {
    if (_requestData == null) return;

    final uid = _displayValue(_requestData!['userId'], fallback: '');
    final currentStatus = _normalizeRequestStatus(_requestData!['status']);

    if (uid.isEmpty) {
      _showSnackBar('Không tìm thấy userId của yêu cầu', isError: true);
      return;
    }

    if (_contractDoc == null || !_contractDoc!.exists) {
      _showSnackBar('Không tìm thấy hợp đồng gốc để duyệt nâng cao', isError: true);
      return;
    }

    _safeSetState(() => _isProcessing = true);

    try {
      if (currentStatus == 'pending') {
        final confirmResult = await _contractServices.confirmExtensionRequest(
          requestId: widget.requestId,
          adminNote: 'Admin xác nhận chỉnh sửa và chấp thuận gia hạn',
        );

        if (!mounted) return;
        if (confirmResult.startsWith('Lỗi')) {
          _showSnackBar(confirmResult, isError: true);
          return;
        }
      }

      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ContractEditScreen(
            userId: uid,
            contractDoc: _contractDoc,
            extensionRequestId: widget.requestId,
            isFromExtensionApproval: true,
          ),
        ),
      );

      if (!mounted) return;

      if (result == true) {
        await _loadData(silent: true);
        _showSnackBar('Đã cập nhật hợp đồng và hoàn tất duyệt gia hạn');
      }
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
    double size = 46,
  }) {
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: backgroundColor == Colors.white
                ? Colors.black.withOpacity(0.10)
                : backgroundColor.withOpacity(0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(icon, size: 20.sp, color: iconColor),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    final requestStatus = _displayValue(_requestData?['status'], fallback: 'unknown');
    final requestColor = _requestStatusColor(requestStatus);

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
              Icons.assignment_late_rounded,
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
                  'Chi tiết yêu cầu gia hạn',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _requestStatusLabel(requestStatus),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: requestColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (_isRefreshing)
            Container(
              width: 46.w,
              height: 46.w,
              alignment: Alignment.center,
              child: SizedBox(
                width: 18.w,
                height: 18.w,
                child: const CircularProgressIndicator(strokeWidth: 2.2),
              ),
            )
          else
            _buildCircleActionButton(
              icon: Icons.refresh_rounded,
              onTap: _onRefresh,
              backgroundColor: AppColors.info,
              iconColor: Colors.white,
            ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required IconData icon,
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

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required Widget child,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.12),
            ),
            child: Icon(icon, size: 20.sp, color: color),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(height: 6.h),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52.h,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20.sp, color: Colors.white),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
        ),
      ),
    );
  }


  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_requestData == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Text(
            'Không tìm thấy yêu cầu gia hạn',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
    }

    final requestStatus = _displayValue(_requestData!['status'], fallback: 'unknown');
    final requestColor = _requestStatusColor(requestStatus);

    final contractData = _contractDoc?.data() ?? {};
    final contractStatus = _displayValue(contractData['status'], fallback: 'unknown');
    final contractType = _displayValue(contractData['type'], fallback: '');
    final isPendingLike = _normalizeRequestStatus(requestStatus) == 'pending' ||
        _normalizeRequestStatus(requestStatus) == 'confirmed';

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: Colors.white,
      onRefresh: _onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionCard(
              children: [
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    _buildBadge(
                      label: _requestStatusLabel(requestStatus),
                      color: requestColor,
                      icon: _requestStatusIcon(requestStatus),
                    ),
                    if (_contractDoc != null)
                      _buildBadge(
                        label: _contractStatusLabel(contractStatus),
                        color: _contractStatusColor(contractStatus),
                        icon: Icons.description_outlined,
                      ),
                    if (_contractDoc != null)
                      _buildBadge(
                        label: _contractTypeLabel(contractType),
                        color: _contractTypeColor(contractType),
                        icon: Icons.category_outlined,
                      ),
                  ],
                ),
                SizedBox(height: 14.h),
                Text(
                  _displayValue(
                    _requestData!['contractName'],
                    fallback: 'Yêu cầu gia hạn hợp đồng',
                  ),
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: 10.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    _displayValue(_requestData!['description'], fallback: 'Không có mô tả'),
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AppColors.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            _buildSectionCard(
              children: [
                _buildSectionTitle('Thông tin yêu cầu'),
                SizedBox(height: 12.h),
                FutureBuilder<String>(
                  future: _getUserName(_displayValue(_requestData!['userId'], fallback: '')),
                  builder: (context, snapshot) {
                    return _buildInfoTile(
                      icon: Icons.person_outline_rounded,
                      label: 'Người gửi yêu cầu',
                      color: AppColors.primary,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            snapshot.data ?? 'Đang tải...',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            'User ID: ${_displayValue(_requestData!['userId'])}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                SizedBox(height: 12.h),
                _buildInfoTile(
                  icon: Icons.tag_rounded,
                  label: 'Mã yêu cầu',
                  color: AppColors.info,
                  child: Text(
                    _displayValue(_requestData!['requestId'], fallback: widget.requestId),
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                _buildInfoTile(
                  icon: Icons.link_rounded,
                  label: 'Mã hợp đồng',
                  color: AppColors.warning,
                  child: Text(
                    _displayValue(_requestData!['contractId']),
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                _buildInfoTile(
                  icon: Icons.schedule_rounded,
                  label: 'Ngày tạo yêu cầu',
                  color: AppColors.success,
                  child: Text(
                    _formatDateTime(_requestData!['createdAt']),
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                _buildInfoTile(
                  icon: Icons.update_rounded,
                  label: 'Cập nhật gần nhất',
                  color: AppColors.warning,
                  child: Text(
                    _formatDateTime(_requestData!['updatedAt']),
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (_displayValue(_requestData!['reviewedBy'], fallback: '').isNotEmpty ||
                _requestData!['reviewedAt'] != null) ...[
              SizedBox(height: 14.h),
              _buildSectionCard(
                children: [
                  _buildSectionTitle('Thông tin xử lý'),
                  SizedBox(height: 12.h),
                  FutureBuilder<String>(
                    future: _getUserName(_displayValue(_requestData!['reviewedBy'], fallback: '')),
                    builder: (context, snapshot) {
                      final reviewedBy = _displayValue(_requestData!['reviewedBy'], fallback: '');
                      final displayName = reviewedBy.isEmpty
                          ? 'Chưa có'
                          : (snapshot.data ?? reviewedBy);

                      return _buildInfoTile(
                        icon: Icons.admin_panel_settings_outlined,
                        label: 'Người xử lý',
                        color: AppColors.info,
                        child: Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: 12.h),
                  _buildInfoTile(
                    icon: Icons.event_available_rounded,
                    label: 'Thời điểm xử lý',
                    color: AppColors.warning,
                    child: Text(
                      _formatDateTime(_requestData!['reviewedAt']),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: 14.h),
            _buildSectionCard(
              children: [
                _buildSectionTitle('Hợp đồng liên quan'),
                SizedBox(height: 12.h),
                if (_contractDoc == null)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBg,
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'Không tìm thấy hợp đồng gốc hoặc hợp đồng đã bị xóa.',
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  )
                else ...[
                  _buildInfoTile(
                    icon: Icons.description_outlined,
                    label: 'Tên hợp đồng',
                    color: AppColors.primary,
                    child: Text(
                      _displayValue(contractData['name'], fallback: 'Không có tên'),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  _buildInfoTile(
                    icon: Icons.category_outlined,
                    label: 'Loại hợp đồng',
                    color: AppColors.info,
                    child: Text(
                      _contractTypeLabel(contractType),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  _buildInfoTile(
                    icon: Icons.flag_outlined,
                    label: 'Trạng thái hợp đồng',
                    color: _contractStatusColor(contractStatus),
                    child: Text(
                      _contractStatusLabel(contractStatus),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (contractType.trim() == 'rental_contract' ||
                      contractType.trim() == 'rentalcontract') ...[
                    SizedBox(height: 12.h),
                    _buildInfoTile(
                      icon: Icons.login_rounded,
                      label: 'Ngày vào ở',
                      color: AppColors.success,
                      child: Text(
                        _formatDateOnly(contractData['moveInDate']),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    _buildInfoTile(
                      icon: Icons.event_busy_rounded,
                      label: 'Ngày hết hợp đồng',
                      color: AppColors.error,
                      child: Text(
                        _formatDateOnly(contractData['endDate']),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    _buildInfoTile(
                      icon: Icons.timelapse_rounded,
                      label: 'Thời hạn và ngày còn lại',
                      color: AppColors.warning,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thời hạn: ${_displayValue(contractData['durationYears'], fallback: 'Chưa có')} năm',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            'Còn lại: ${_displayValue(contractData['remainingDays'], fallback: 'Chưa có')} ngày',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
            SizedBox(height: 14.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(22.r),
                border: Border.all(
                  color: AppColors.primary.withOpacity(0.16),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withOpacity(0.12),
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 20.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      widget.isAdmin
                          ? 'Admin có thể duyệt nhanh, từ chối hoặc mở luồng chỉnh sửa hợp đồng để xử lý yêu cầu gia hạn theo quy trình nâng cao.'
                          : 'Màn hình này hiển thị thông tin chi tiết của yêu cầu gia hạn và trạng thái xử lý hiện tại của hợp đồng liên quan.',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.isAdmin && isPendingLike) ...[
              SizedBox(height: 18.h),
              _buildSectionCard(
                children: [
                  _buildSectionTitle('Thao tác quản trị'),
                  SizedBox(height: 12.h),
                  _buildActionButton(
                    label: 'Duyệt nâng cao qua màn edit',
                    icon: Icons.edit_document,
                    color: AppColors.primary,
                    onPressed: _isProcessing ? null : _openAdvancedApproval,
                  ),
                  SizedBox(height: 12.h),
                  _buildActionButton(
                    label: 'Duyệt nhanh 1 năm',
                    icon: Icons.verified_outlined,
                    color: AppColors.success,
                    onPressed: _isProcessing ? null : _approveQuickly,
                  ),
                  SizedBox(height: 12.h),
                  _buildActionButton(
                    label: 'Từ chối yêu cầu',
                    icon: Icons.close_rounded,
                    color: AppColors.error,
                    onPressed: _isProcessing ? null : _rejectRequest,
                  ),
                ],
              ),
            ],
            SizedBox(height: 8.h),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final requestStatus = _displayValue(_requestData?['status'], fallback: 'unknown');
    final requestColor = _requestStatusColor(requestStatus);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: Stack(
          children: [
            Container(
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
                        Expanded(child: _buildBody()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isProcessing)
              Container(
                color: Colors.black.withOpacity(0.18),
                child: Center(
                  child: Container(
                    margin: EdgeInsets.symmetric(horizontal: 40.w),
                    padding: EdgeInsets.all(24.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24.r),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 30.w,
                          height: 30.w,
                          child: const CircularProgressIndicator(strokeWidth: 2.6),
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          'Đang xử lý...',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Vui lòng chờ trong giây lát',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (!_isLoading && _requestData != null)
              Positioned(
                right: 16.w,
                bottom: 20.h,
                child: SafeArea(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                    decoration: BoxDecoration(
                      color: requestColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999.r),
                      border: Border.all(color: requestColor.withOpacity(0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _requestStatusIcon(requestStatus),
                          size: 14.sp,
                          color: requestColor,
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          _requestStatusLabel(requestStatus),
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w700,
                            color: requestColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}