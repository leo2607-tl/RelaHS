import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shimmer/shimmer.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/contract_management/contract_edit.dart';
import 'package:homestay/screens/management/contract_management/contract_extension_detail.dart';
import 'package:homestay/services/contract_services.dart';

class ContractExtensionManagementScreen extends StatefulWidget {
  const ContractExtensionManagementScreen({super.key});

  @override
  State<ContractExtensionManagementScreen> createState() =>
      _ContractExtensionManagementScreenState();
}

class _ContractExtensionManagementScreenState
    extends State<ContractExtensionManagementScreen>
    with SingleTickerProviderStateMixin {
  final ContractServices _contractServices = ContractServices();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  final Map<String, String> _userNameCache = {};

  Timer? _debounce;

  bool _isProcessing = false;
  String _searchQuery = '';
  String _filterStatus = 'all';
  bool _sortNewestFirst = true;
  String _filterContractType = 'all';
  String _sortBy = 'createdAt';

  int get _activeFilterCount {
    int n = 0;
    if (_filterStatus != 'all') n++;
    if (_filterContractType != 'all') n++;
    if (_sortBy != 'createdAt' || !_sortNewestFirst) n++;
    return n;
  }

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
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _animationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> get _requestStream {
    return _contractServices.getExtensionRequestsStream();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _safeSetState(() {
        _searchQuery = value.trim().toLowerCase();
      });
    });
  }

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String _normalizeStatus(dynamic raw) {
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

  String _getStatusLabel(String status) {
    switch (_normalizeStatus(status)) {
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

  Color _getStatusColor(String status) {
    switch (_normalizeStatus(status)) {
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

  IconData _getStatusIcon(String status) {
    switch (_normalizeStatus(status)) {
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

  String _getContractTypeLabel(String type) {
    switch ((type).toString()) {
      case 'rental_contract':
        return 'Thuê nhà';
      case 'other_contract':
        return 'Hợp đồng khác';
      default:
        return 'Không rõ loại';
    }
  }

  Color _getContractTypeColor(String type) {
    switch ((type).toString()) {
      case 'rental_contract':
        return AppColors.info;
      case 'other_contract':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getContractTypeIcon(String type) {
    switch ((type).toString()) {
      case 'rental_contract':
        return Icons.home_work_outlined;
      case 'other_contract':
        return Icons.description_outlined;
      default:
        return Icons.help_outline_rounded;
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

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterAndSortRequests(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final filtered = docs.where((doc) {
      final data = doc.data();
      final contractName =
          _displayValue(data['contractName'], fallback: '').toLowerCase();
      final description =
          _displayValue(data['description'], fallback: '').toLowerCase();
      final userId = _displayValue(data['userId'], fallback: '').toLowerCase();
      final requestId =
          _displayValue(data['requestId'], fallback: doc.id).toLowerCase();
      final status = _normalizeStatus(data['status']);
      final contractType = (data['contractType'] ?? '').toString();

      final matchedSearch = _searchQuery.isEmpty ||
          contractName.contains(_searchQuery) ||
          description.contains(_searchQuery) ||
          userId.contains(_searchQuery) ||
          requestId.contains(_searchQuery);

      if (!matchedSearch) return false;
      if (_filterStatus != 'all' && status != _filterStatus) return false;
      if (_filterContractType != 'all' &&
          contractType != _filterContractType) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      int cmp;
      switch (_sortBy) {
        case 'updatedAt':
          final aT = _toDateTime(a.data()['updatedAt'])?.millisecondsSinceEpoch ?? 0;
          final bT = _toDateTime(b.data()['updatedAt'])?.millisecondsSinceEpoch ?? 0;
          cmp = aT.compareTo(bT);
          break;
        case 'contractName':
          final aN = (a.data()['contractName'] ?? '').toString().toLowerCase();
          final bN = (b.data()['contractName'] ?? '').toString().toLowerCase();
          cmp = aN.compareTo(bN);
          break;
        default:
          final aT = _toDateTime(a.data()['createdAt'])?.millisecondsSinceEpoch ?? 0;
          final bT = _toDateTime(b.data()['createdAt'])?.millisecondsSinceEpoch ?? 0;
          cmp = aT.compareTo(bT);
      }
      return _sortNewestFirst ? -cmp : cmp;
    });

    return filtered;
  }

  Map<String, int> _calculateStats(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    int pending = 0;
    int confirmed = 0;
    int approved = 0;
    int rejected = 0;

    for (final doc in docs) {
      final status = _normalizeStatus(doc.data()['status']);
      if (status == 'pending') pending++;
      if (status == 'confirmed') confirmed++;
      if (status == 'approved') approved++;
      if (status == 'rejected') rejected++;
    }

    return {
      'total': docs.length,
      'pending': pending,
      'confirmed': confirmed,
      'approved': approved,
      'rejected': rejected,
    };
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

  Future<void> _rejectRequest(String requestId) async {
    _safeSetState(() => _isProcessing = true);
    try {
      final result = await _contractServices.updateExtensionRequestStatus(
        requestId: requestId,
        status: 'rejected',
      );
      if (!mounted) return;
      _showSnackBar(result, isError: result.startsWith('Lỗi'));
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  Future<void> _approveQuickly(String requestId) async {
    _safeSetState(() => _isProcessing = true);
    try {
      final result = await _contractServices.updateExtensionRequestStatus(
        requestId: requestId,
        status: 'approved',
        approvedAdditionalYears: 1,
      );
      if (!mounted) return;
      _showSnackBar(result, isError: result.startsWith('Lỗi'));
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  Future<void> _openAdvancedApproval(
    QueryDocumentSnapshot<Map<String, dynamic>> requestDoc,
  ) async {
    final requestData = requestDoc.data();
    final contractId =
        _displayValue(requestData['contractId'], fallback: '');
    final userId = _displayValue(requestData['userId'], fallback: '');
    final currentStatus = _normalizeStatus(requestData['status']);

    if (contractId.isEmpty) {
      _showSnackBar('Request không có contractId hợp lệ', isError: true);
      return;
    }
    if (userId.isEmpty) {
      _showSnackBar('Request không có userId hợp lệ', isError: true);
      return;
    }

    _safeSetState(() => _isProcessing = true);

    try {
      if (currentStatus == 'pending') {
        final confirmResult = await _contractServices.confirmExtensionRequest(
          requestId: requestDoc.id,
          adminNote: 'Admin xác nhận chỉnh sửa và chấp thuận gia hạn',
        );

        if (!mounted) return;
        if (confirmResult.startsWith('Lỗi')) {
          _showSnackBar(confirmResult, isError: true);
          return;
        }
      }

      final contractDoc = await _contractServices.getContractById(contractId);
      if (!mounted) return;

      if (!contractDoc.exists || contractDoc.data() == null) {
        _showSnackBar('Không tìm thấy hợp đồng gốc để gia hạn', isError: true);
        return;
      }

      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ContractEditScreen(
            userId: userId,
            contractDoc: contractDoc,
            extensionRequestId: requestDoc.id,
            isFromExtensionApproval: true,
          ),
        ),
      );

      if (!mounted) return;
      if (result == true) {
        _showSnackBar('Đã cập nhật hợp đồng và chấp thuận yêu cầu gia hạn');
      }
    } finally {
      _safeSetState(() => _isProcessing = false);
    }
  }

  Future<void> _openRequestDetail(
    QueryDocumentSnapshot<Map<String, dynamic>> requestDoc,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractExtensionDetailScreen(
          requestId: requestDoc.id,
          isAdmin: true,
        ),
      ),
    );
  }

  Future<void> _showActionSheet(
    QueryDocumentSnapshot<Map<String, dynamic>> requestDoc,
  ) async {
    final data = requestDoc.data();
    final status = _normalizeStatus(data['status']);

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
          ),
          padding: EdgeInsets.all(20.w),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 54.w,
                    height: 5.h,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                ),
                SizedBox(height: 18.h),
                Text(
                  'Xử lý yêu cầu gia hạn',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  _displayValue(data['contractName']),
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 18.h),
                _buildBottomActionButton(
                  label: 'Xem chi tiết yêu cầu',
                  icon: Icons.visibility_outlined,
                  color: AppColors.info,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _openRequestDetail(requestDoc);
                  },
                ),
                if (status == 'pending' || status == 'confirmed') ...[
                  SizedBox(height: 10.h),
                  _buildBottomActionButton(
                    label: 'Duyệt nâng cao qua màn edit',
                    icon: Icons.edit_document,
                    color: AppColors.primary,
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await _openAdvancedApproval(requestDoc);
                    },
                  ),
                  SizedBox(height: 10.h),
                  _buildBottomActionButton(
                    label: 'Duyệt nhanh 1 năm',
                    icon: Icons.verified_outlined,
                    color: AppColors.success,
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await _approveQuickly(requestDoc.id);
                    },
                  ),
                  SizedBox(height: 10.h),
                  _buildBottomActionButton(
                    label: 'Từ chối yêu cầu',
                    icon: Icons.close_rounded,
                    color: AppColors.error,
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await _rejectRequest(requestDoc.id);
                    },
                  ),
                ] else ...[
                  SizedBox(height: 10.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(14.w),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBg,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'Yêu cầu này đã được xử lý.',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52.h,
      child: ElevatedButton.icon(
        onPressed: _isProcessing ? null : onTap,
        icon: Icon(icon, size: 20.sp, color: Colors.white),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
        ),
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
                  'Yêu cầu gia hạn hợp đồng',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  'Quản lý, lọc và xử lý toàn bộ request gia hạn',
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

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.96),
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.12),
              ),
              child: Icon(icon, color: color, size: 20.sp),
            ),
            SizedBox(height: 8.h),
            Text(
              value,
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChips(Map<String, int> stats) {
    final chipItems = [
      {
        'value': 'all',
        'label': 'Tất cả',
        'count': stats['total'] ?? 0,
        'color': AppColors.primary,
      },
      {
        'value': 'pending',
        'label': 'Chờ xử lý',
        'count': stats['pending'] ?? 0,
        'color': AppColors.warning,
      },
      {
        'value': 'confirmed',
        'label': 'Đã xác nhận',
        'count': stats['confirmed'] ?? 0,
        'color': AppColors.info,
      },
      {
        'value': 'approved',
        'label': 'Đã duyệt',
        'count': stats['approved'] ?? 0,
        'color': AppColors.success,
      },
      {
        'value': 'rejected',
        'label': 'Từ chối',
        'count': stats['rejected'] ?? 0,
        'color': AppColors.error,
      },
    ];

    return SizedBox(
      height: 38.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chipItems.length,
        separatorBuilder: (_, __) => SizedBox(width: 8.w),
        itemBuilder: (_, index) {
          final item = chipItems[index];
          final value = item['value'] as String;
          final label = item['label'] as String;
          final count = item['count'] as int;
          final color = item['color'] as Color;
          final selected = _filterStatus == value;

          return GestureDetector(
            onTap: () => _safeSetState(() => _filterStatus = value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: selected ? color.withOpacity(0.12) : Colors.white,
                borderRadius: BorderRadius.circular(999.r),
                border: Border.all(
                  color: selected
                      ? color.withOpacity(0.28)
                      : count > 0
                          ? color.withOpacity(0.18)
                          : AppColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: selected
                          ? color.withOpacity(0.16)
                          : color.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.96),
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _onSearchChanged,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Tìm tên hợp đồng, mô tả, user ID...',
                hintStyle: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textTertiary,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: AppColors.primary,
                  size: 20.sp,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                          _safeSetState(() {});
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 18.sp,
                        ),
                      ),
                filled: true,
                fillColor: Colors.transparent,
                contentPadding:
                    EdgeInsets.symmetric(vertical: 14.h, horizontal: 14.w),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18.r),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18.r),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18.r),
                  borderSide: BorderSide(
                    color: AppColors.primary.withOpacity(0.20),
                    width: 1.2,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 10.w),
        GestureDetector(
          onTap: _showFilterBottomSheet,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 52.w,
                height: 52.w,
                decoration: BoxDecoration(
                  color: _activeFilterCount > 0
                      ? AppColors.primary.withOpacity(0.12)
                      : Colors.white.withOpacity(0.96),
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(
                    color: _activeFilterCount > 0
                        ? AppColors.primary.withOpacity(0.28)
                        : AppColors.border,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: _activeFilterCount > 0
                      ? AppColors.primary
                      : AppColors.textPrimary,
                  size: 20.sp,
                ),
              ),
              if (_activeFilterCount > 0)
                Positioned(
                  top: -4.h,
                  right: -4.w,
                  child: Container(
                    width: 18.w,
                    height: 18.w,
                    decoration: const BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '$_activeFilterCount',
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showFilterBottomSheet() {
    String tempContractType = _filterContractType;
    String tempSortBy = _sortBy;
    bool tempSortDesc = _sortNewestFirst;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            void applyBoth(VoidCallback fn) {
              setSheet(fn);
            }

            Widget sectionTitle(String title) {
              return Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textTertiary,
                    letterSpacing: 0.8,
                  ),
                ),
              );
            }

            Widget typeChip(String value, String label, IconData icon) {
              final selected = tempContractType == value;
              final color = value == 'rental_contract'
                  ? AppColors.info
                  : value == 'other_contract'
                      ? AppColors.primary
                      : AppColors.textSecondary;

              return InkWell(
                onTap: () => applyBoth(() => tempContractType = value),
                borderRadius: BorderRadius.circular(999.r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: selected ? color.withOpacity(0.12) : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: selected ? color.withOpacity(0.28) : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16.sp, color: selected ? color : AppColors.textSecondary),
                      SizedBox(width: 8.w),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w700,
                          color: selected ? color : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            Widget sortOption(String value, String label, IconData icon) {
              final selected = tempSortBy == value;
              return InkWell(
                onTap: () => applyBoth(() => tempSortBy = value),
                borderRadius: BorderRadius.circular(16.r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primary.withOpacity(0.10)
                        : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: selected
                          ? AppColors.primary.withOpacity(0.24)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 18.sp,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textTertiary,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          size: 18.sp,
                          color: AppColors.primary,
                        ),
                    ],
                  ),
                ),
              );
            }

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.84,
              ),
              decoration: BoxDecoration(
                color: AppColors.primaryBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 12.h, bottom: 4.h),
                    child: Container(
                      width: 44.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 14.h),
                    child: Row(
                      children: [
                        Container(
                          width: 40.w,
                          height: 40.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary.withOpacity(0.12),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            color: AppColors.primary,
                            size: 18.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          'Bộ lọc & sắp xếp',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(20.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          sectionTitle('LOẠI HỢP ĐỒNG'),
                          Wrap(
                            spacing: 10.w,
                            runSpacing: 10.h,
                            children: [
                              typeChip('all', 'Tất cả', Icons.apps_rounded),
                              typeChip(
                                'rental_contract',
                                'Thuê nhà',
                                Icons.home_work_outlined,
                              ),
                              typeChip(
                                'other_contract',
                                'Hợp đồng khác',
                                Icons.description_outlined,
                              ),
                            ],
                          ),
                          SizedBox(height: 24.h),
                          sectionTitle('SẮP XẾP THEO'),
                          Column(
                            children: [
                              sortOption(
                                'createdAt',
                                'Ngày tạo yêu cầu',
                                Icons.calendar_month_outlined,
                              ),
                              SizedBox(height: 8.h),
                              sortOption(
                                'updatedAt',
                                'Cập nhật gần nhất',
                                Icons.update_outlined,
                              ),
                              SizedBox(height: 8.h),
                              sortOption(
                                'contractName',
                                'Tên hợp đồng A-Z',
                                Icons.sort_by_alpha_outlined,
                              ),
                            ],
                          ),
                          SizedBox(height: 24.h),
                          sectionTitle('THỨ TỰ'),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: SwitchListTile(
                              title: Text(
                                tempSortDesc ? 'Mới nhất trước' : 'Cũ nhất trước',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              secondary: Icon(
                                tempSortDesc
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                                color: AppColors.primary,
                                size: 20.sp,
                              ),
                              value: tempSortDesc,
                              onChanged: (v) => applyBoth(() => tempSortDesc = v),
                              activeThumbColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 24.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              applyBoth(() {
                                tempContractType = 'all';
                                tempSortBy = 'createdAt';
                                tempSortDesc = true;
                              });
                            },
                            icon: Icon(
                              Icons.refresh_rounded,
                              size: 18.sp,
                              color: AppColors.textSecondary,
                            ),
                            label: Text(
                              'Đặt lại',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size(0, 50.h),
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 50.h,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                _safeSetState(() {
                                  _filterContractType = tempContractType;
                                  _sortBy = tempSortBy;
                                  _sortNewestFirst = tempSortDesc;
                                });
                                Navigator.pop(ctx);
                              },
                              icon: Icon(
                                Icons.check_rounded,
                                size: 18.sp,
                                color: Colors.white,
                              ),
                              label: Text(
                                'Áp dụng',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSkeleton() {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 16.h),
      itemCount: 6,
      itemBuilder: (_, __) {
        return Padding(
          padding: EdgeInsets.only(bottom: 14.h),
          child: Shimmer.fromColors(
            baseColor: AppColors.secondaryBg,
            highlightColor: Colors.white,
            child: Container(
              height: 148.h,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.r),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState({required bool hasAnyData}) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 78.w,
              height: 78.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.10),
              ),
              child: Icon(
                hasAnyData ? Icons.search_off_rounded : Icons.inbox_outlined,
                size: 36.sp,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              hasAnyData
                  ? 'Không có yêu cầu phù hợp bộ lọc'
                  : 'Chưa có yêu cầu gia hạn nào',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              hasAnyData
                  ? 'Hãy đổi từ khóa tìm kiếm hoặc trạng thái lọc.'
                  : 'Khi người dùng gửi yêu cầu gia hạn, danh sách sẽ hiển thị tại đây.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15.sp, color: AppColors.textTertiary),
        SizedBox(width: 5.w),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequestCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final status = _displayValue(data['status'], fallback: 'unknown');
    final statusColor = _getStatusColor(status);
    final contractType = (data['contractType'] ?? '').toString();
    final typeColor = _getContractTypeColor(contractType);

    return InkWell(
      onTap: () => _showActionSheet(doc),
      borderRadius: BorderRadius.circular(24.r),
      child: Container(
        margin: EdgeInsets.only(bottom: 14.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.96),
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46.w,
                  height: 46.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statusColor.withOpacity(0.12),
                  ),
                  child: Icon(
                    _getStatusIcon(status),
                    color: statusColor,
                    size: 22.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(999.r),
                              border: Border.all(
                                color: statusColor.withOpacity(0.22),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _getStatusIcon(status),
                                  size: 13.sp,
                                  color: statusColor,
                                ),
                                SizedBox(width: 5.w),
                                Text(
                                  _getStatusLabel(status),
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: typeColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(999.r),
                              border: Border.all(
                                color: typeColor.withOpacity(0.22),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _getContractTypeIcon(contractType),
                                  size: 13.sp,
                                  color: typeColor,
                                ),
                                SizedBox(width: 5.w),
                                Text(
                                  _getContractTypeLabel(contractType),
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.w700,
                                    color: typeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryBg,
                              borderRadius: BorderRadius.circular(999.r),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              _displayValue(data['requestId'], fallback: doc.id),
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        _displayValue(
                          data['contractName'],
                          fallback: 'Yêu cầu gia hạn không tên',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textTertiary,
                  size: 22.sp,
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
              child: Text(
                _displayValue(
                  data['description'],
                  fallback: 'Không có mô tả gia hạn',
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            SizedBox(height: 14.h),
            FutureBuilder<String>(
              future: _getUserName(_displayValue(data['userId'], fallback: '')),
              builder: (context, snapshot) {
                return Wrap(
                  spacing: 14.w,
                  runSpacing: 10.h,
                  children: [
                    _buildMetaItem(
                      Icons.person_outline_rounded,
                      snapshot.data ?? _displayValue(data['userId']),
                    ),
                    _buildMetaItem(
                      Icons.schedule_rounded,
                      _formatDateTime(data['createdAt']),
                    ),
                  ],
                );
              },
            ),
            if (_normalizeStatus(status) == 'pending' ||
                _normalizeStatus(status) == 'confirmed') ...[
              SizedBox(height: 14.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _openAdvancedApproval(doc),
                      icon: Icon(
                        Icons.edit_document,
                        size: 18.sp,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        'Duyệt nâng cao',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _approveQuickly(doc.id),
                      icon: Icon(
                        Icons.verified_outlined,
                        size: 18.sp,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Duyệt nhanh',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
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
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  children: [
                    _buildHeaderCard(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                      child: _buildSearchBar(),
                    ),
                    Expanded(
                      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _requestStream,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return Column(
                              children: [
                                Padding(
                                  padding:
                                      EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
                                  child: _buildStatusFilterChips(const {}),
                                ),
                                Expanded(child: _buildSkeleton()),
                              ],
                            );
                          }

                          if (snapshot.hasError) {
                            return Center(
                              child: Padding(
                                padding: EdgeInsets.all(24.w),
                                child: Text(
                                  'Lỗi tải danh sách request: ${snapshot.error}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            );
                          }

                          final docs = snapshot.data?.docs ?? [];
                          final stats = _calculateStats(docs);
                          final filteredDocs = _filterAndSortRequests(docs);

                          return Column(
                            children: [
                              Padding(
                                padding:
                                    EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
                                child: _buildStatusFilterChips(stats),
                              ),
                              Padding(
                                padding:
                                    EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 4.h),
                                child: Row(
                                  children: [
                                    _buildStatCard(
                                      label: 'Tổng',
                                      value: '${stats['total'] ?? 0}',
                                      icon: Icons.list_alt_rounded,
                                      color: AppColors.info,
                                    ),
                                    SizedBox(width: 8.w),
                                    _buildStatCard(
                                      label: 'Chờ xử lý',
                                      value: '${stats['pending'] ?? 0}',
                                      icon: Icons.schedule_rounded,
                                      color: AppColors.warning,
                                    ),
                                    SizedBox(width: 8.w),
                                    _buildStatCard(
                                      label: 'Đã duyệt',
                                      value: '${stats['approved'] ?? 0}',
                                      icon: Icons.verified_rounded,
                                      color: AppColors.success,
                                    ),
                                    SizedBox(width: 8.w),
                                    _buildStatCard(
                                      label: 'Từ chối',
                                      value: '${stats['rejected'] ?? 0}',
                                      icon: Icons.cancel_rounded,
                                      color: AppColors.error,
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: docs.isEmpty
                                    ? _buildEmptyState(hasAnyData: false)
                                    : filteredDocs.isEmpty
                                        ? _buildEmptyState(hasAnyData: true)
                                        : ListView.builder(
                                            padding: EdgeInsets.fromLTRB(
                                              16.w,
                                              6.h,
                                              16.w,
                                              16.h,
                                            ),
                                            itemCount: filteredDocs.length,
                                            itemBuilder: (_, index) =>
                                                _buildRequestCard(
                                              filteredDocs[index],
                                            ),
                                          ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}