// lib/screens/management/staff_task_management/staff_task_complete_history.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:intl/intl.dart';

import 'staff_task_complete_history_detail.dart';

class StaffTaskCompleteHistoryScreen extends StatefulWidget {
  final bool onlyCurrentStaff;
  final String? staffId;

  const StaffTaskCompleteHistoryScreen({
    super.key,
    this.onlyCurrentStaff = false,
    this.staffId,
  });

  @override
  State<StaffTaskCompleteHistoryScreen> createState() =>
      _StaffTaskCompleteHistoryScreenState();
}

class _StaffTaskCompleteHistoryScreenState
    extends State<StaffTaskCompleteHistoryScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  final Map<String, String> _branchNameCache = {};
  final Map<String, String> _userNameCache = {};

  String _selectedTypeFilter = 'all';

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
    _animationController.dispose();
    super.dispose();
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp is! Timestamp) return 'N/A';
    return DateFormat('dd/MM/yyyy • HH:mm').format(timestamp.toDate());
  }

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String _taskTypeLabel(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return 'Fix tool';
      case 'free_task':
        return 'Task tự do';
      default:
        return rawType.trim().isEmpty ? 'Không xác định' : rawType;
    }
  }

  Color _taskTypeColor(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return AppColors.warning;
      case 'free_task':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _taskTypeIcon(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return Icons.build_circle_rounded;
      case 'free_task':
        return Icons.task_alt_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Query<Map<String, dynamic>> _buildQuery() {
    Query<Map<String, dynamic>> query = _firestore.collection('tasks');

    query = query
        .where('status', isEqualTo: 'Hoàn thành')
        .where('isDeleted', isEqualTo: false);

    if (widget.onlyCurrentStaff &&
        widget.staffId != null &&
        widget.staffId!.trim().isNotEmpty) {
      query = query.where('assigneeIds', arrayContains: widget.staffId);
    }

    query = query.orderBy('completedAt', descending: true);
    return query;
  }

  Future<String> _getBranchName(String branchId) async {
    final normalized = branchId.trim();
    if (normalized.isEmpty) return 'Chưa có chi nhánh';

    if (_branchNameCache.containsKey(normalized)) {
      return _branchNameCache[normalized]!;
    }

    try {
      final doc = await _firestore.collection('branches').doc(normalized).get();
      final name = doc.exists
          ? _displayValue(doc.data()?['name'], fallback: 'N/A')
          : 'N/A';

      _branchNameCache[normalized] = name;
      return name;
    } catch (_) {
      return 'N/A';
    }
  }

  Future<String> _getUserName(String userId) async {
    final normalized = userId.trim();
    if (normalized.isEmpty) return 'Chưa có';

    if (_userNameCache.containsKey(normalized)) {
      return _userNameCache[normalized]!;
    }

    try {
      final doc = await _firestore.collection('user').doc(normalized).get();
      final name = doc.exists
          ? _displayValue(doc.data()?['name'], fallback: normalized)
          : normalized;

      _userNameCache[normalized] = name;
      return name;
    } catch (_) {
      return normalized;
    }
  }

  List<DocumentSnapshot<Map<String, dynamic>>> _applyTypeFilter(
    List<DocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    if (_selectedTypeFilter == 'all') return docs;

    return docs.where((doc) {
      final type = (doc.data()?['type'] ?? '').toString().trim();
      return type == _selectedTypeFilter;
    }).toList();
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

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: 4.h),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCountChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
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

  Widget _buildFilterChip({
    required String label,
    required String value,
    required Color color,
  }) {
    final selected = _selectedTypeFilter == value;

    return GestureDetector(
      onTap: () => setState(() => _selectedTypeFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.14) : AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: selected ? color.withOpacity(0.26) : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            color: selected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildTypeBadge(String rawType) {
    final color = _taskTypeColor(rawType);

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
          Icon(_taskTypeIcon(rawType), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _taskTypeLabel(rawType),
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

  Widget _buildSuccessBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.success.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 14.sp,
            color: AppColors.success,
          ),
          SizedBox(width: 6.w),
          Text(
            'Hoàn thành',
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16.sp, color: color),
            SizedBox(height: 8.h),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.sp,
                color: AppColors.textTertiary,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard({
    required int totalCount,
    required int fixToolCount,
    required int freeTaskCount,
  }) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 16.h),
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
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.success.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.history_rounded,
                  color: AppColors.success,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lịch sử hoàn thành',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Danh sách task đã hoàn tất, sắp xếp mới nhất lên đầu.',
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
          SizedBox(height: 14.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildCountChip(
                icon: Icons.checklist_rounded,
                label: '$totalCount task',
                color: AppColors.success,
              ),
              _buildCountChip(
                icon: Icons.build_circle_rounded,
                label: '$fixToolCount fix tool',
                color: AppColors.warning,
              ),
              _buildCountChip(
                icon: Icons.task_alt_rounded,
                label: '$freeTaskCount task tự do',
                color: AppColors.info,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    DocumentSnapshot<Map<String, dynamic>> taskDoc,
  ) {
    final data = taskDoc.data() ?? {};

    final title = _displayValue(data['title'], fallback: 'Chưa có tiêu đề');
    final taskType = (data['type'] ?? '').toString();
    final branchId = (data['branchId'] ?? '').toString().trim();
    final description = (data['description'] ?? '').toString().trim();
    final completedBy = (data['completedBy'] ?? '').toString().trim();
    final assigneeIds = List.from(data['assigneeIds'] ?? []);
    final toolIds = List.from(data['toolIds'] ?? []);

    return InkWell(
      borderRadius: BorderRadius.circular(24.r),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StaffTaskCompleteHistoryDetailScreen(
              taskDoc: taskDoc,
            ),
          ),
        );
      },
      child: Container(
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
        child: FutureBuilder<List<String>>(
          future: Future.wait([
            _getBranchName(branchId),
            _getUserName(completedBy),
          ]),
          builder: (context, snapshot) {
            final branchName =
                snapshot.hasData ? snapshot.data![0] : 'Đang tải chi nhánh...';
            final completedByName =
                snapshot.hasData ? snapshot.data![1] : 'Đang tải người submit...';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    _buildSuccessBadge(),
                    if (taskType.trim().isNotEmpty) _buildTypeBadge(taskType),
                  ],
                ),
                SizedBox(height: 12.h),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: 8.h),
                if (description.isNotEmpty)
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                if (description.isNotEmpty) SizedBox(height: 14.h),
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
                      Row(
                        children: [
                          _buildMetaTile(
                            icon: Icons.business_rounded,
                            label: 'Chi nhánh',
                            value: branchName,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 10.w),
                          _buildMetaTile(
                            icon: Icons.schedule_rounded,
                            label: 'Hoàn thành',
                            value: _formatTimestamp(data['completedAt']),
                            color: AppColors.success,
                          ),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        children: [
                          _buildMetaTile(
                            icon: Icons.person_rounded,
                            label: 'Submit',
                            value: completedByName,
                            color: AppColors.info,
                          ),
                          SizedBox(width: 10.w),
                          _buildMetaTile(
                            icon: Icons.build_circle_outlined,
                            label: 'Liên quan',
                            value: toolIds.isNotEmpty
                                ? '${toolIds.length} thiết bị • ${assigneeIds.length} người'
                                : '${assigneeIds.length} người được giao',
                            color: AppColors.warning,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Xem chi tiết',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12.sp,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72.w,
              height: 72.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.textSecondary.withOpacity(0.08),
              ),
              child: Icon(
                Icons.history_toggle_off_rounded,
                size: 32.sp,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Chưa có task hoàn thành nào',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'Các task đã hoàn thành sẽ xuất hiện tại đây để bạn tra cứu lại nội dung và báo cáo.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(Object? error) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72.w,
              height: 72.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.error.withOpacity(0.10),
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 32.sp,
                color: AppColors.error,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Không thể tải lịch sử hoàn thành',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              'Nếu lỗi liên quan đến Firestore index, hãy tạo composite index cho assigneeIds + status + isDeleted + completedAt.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppColors.textTertiary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _buildQuery();

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.pageGradient,
        ),
        child: SafeArea(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: query.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _buildErrorState(snapshot.error);
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final rawDocs = snapshot.data?.docs ?? [];
              final docs = _applyTypeFilter(rawDocs);

              int fixToolCount = 0;
              int freeTaskCount = 0;

              for (final doc in rawDocs) {
                final type = (doc.data()['type'] ?? '').toString().trim();
                if (type == 'fix_tool') fixToolCount++;
                if (type == 'free_task') freeTaskCount++;
              }

              return FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    children: [
                      _buildHeaderCard(
                        totalCount: rawDocs.length,
                        fixToolCount: fixToolCount,
                        freeTaskCount: freeTaskCount,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Bộ lọc lịch sử',
                                    subtitle:
                                        'Lọc nhanh theo loại task để dễ kiểm tra lại các báo cáo đã hoàn thành.',
                                  ),
                                  SizedBox(height: 12.h),
                                  Wrap(
                                    spacing: 8.w,
                                    runSpacing: 8.h,
                                    children: [
                                      _buildFilterChip(
                                        label: 'Tất cả',
                                        value: 'all',
                                        color: AppColors.primary,
                                      ),
                                      _buildFilterChip(
                                        label: 'Fix tool',
                                        value: 'fix_tool',
                                        color: AppColors.warning,
                                      ),
                                      _buildFilterChip(
                                        label: 'Task tự do',
                                        value: 'free_task',
                                        color: AppColors.info,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              if (docs.isEmpty)
                                _buildEmptyState()
                              else
                                ...docs.map((taskDoc) {
                                  return Padding(
                                    padding: EdgeInsets.only(bottom: 12.h),
                                    child: _buildHistoryCard(context, taskDoc),
                                  );
                                }).toList(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}