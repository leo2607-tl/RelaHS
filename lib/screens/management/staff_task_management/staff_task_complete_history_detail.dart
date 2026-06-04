// lib/screens/management/staff_task_management/staff_task_complete_history_detail.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:intl/intl.dart';

class StaffTaskCompleteHistoryDetailScreen extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> taskDoc;

  const StaffTaskCompleteHistoryDetailScreen({
    super.key,
    required this.taskDoc,
  });

  @override
  State<StaffTaskCompleteHistoryDetailScreen> createState() =>
      _StaffTaskCompleteHistoryDetailScreenState();
}

class _StaffTaskCompleteHistoryDetailScreenState
    extends State<StaffTaskCompleteHistoryDetailScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _isLoading = true;

  String _branchName = 'Đang tải...';
  String _completedByName = 'Đang tải...';
  String _submittedByName = 'Đang tải...';

  List<String> _toolNames = [];
  List<String> _assigneeNames = [];

  Map<String, dynamic>? _reportData;

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp is! Timestamp) return 'N/A';
    return DateFormat('dd/MM/yyyy • HH:mm').format(timestamp.toDate());
  }

  String _taskTypeLabel(String type) {
    switch (type.trim()) {
      case 'fix_tool':
        return 'Fix tool';
      case 'free_task':
        return 'Task tự do';
      default:
        return type.trim().isEmpty ? 'Không xác định' : type;
    }
  }

  Color _taskTypeColor(String type) {
    switch (type.trim()) {
      case 'fix_tool':
        return AppColors.warning;
      case 'free_task':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _taskTypeIcon(String type) {
    switch (type.trim()) {
      case 'fix_tool':
        return Icons.build_circle_rounded;
      case 'free_task':
        return Icons.task_alt_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Future<String> _getUserName(String? userId) async {
    if (userId == null || userId.trim().isEmpty) return 'Chưa có';
    try {
      final doc = await _firestore.collection('user').doc(userId).get();
      if (!doc.exists) return 'N/A';
      return _displayValue(doc.data()?['name'], fallback: 'N/A');
    } catch (_) {
      return 'N/A';
    }
  }

  Future<void> _loadData() async {
    final taskData = widget.taskDoc.data() ?? {};

    final branchId = taskData['branchId']?.toString();
    final completedBy = taskData['completedBy']?.toString();
    final completionReportId = taskData['completionReportId']?.toString();

    final toolIds = List.from(taskData['toolIds'] ?? []);
    final assigneeIds = List.from(taskData['assigneeIds'] ?? []);

    try {
      String branchName = 'Chưa có';
      String completedByName = 'Chưa có';
      String submittedByName = 'Chưa có';

      final List<String> toolNames = [];
      final List<String> assigneeNames = [];
      Map<String, dynamic>? reportData;

      if (branchId != null && branchId.trim().isNotEmpty) {
        final branchDoc =
            await _firestore.collection('branches').doc(branchId).get();
        if (branchDoc.exists) {
          branchName = _displayValue(branchDoc.data()?['name'], fallback: 'N/A');
        }
      }

      completedByName = await _getUserName(completedBy);

      if (completionReportId != null && completionReportId.trim().isNotEmpty) {
        final reportDoc = await _firestore
            .collection('task_completion_reports')
            .doc(completionReportId)
            .get();

        if (reportDoc.exists) {
          reportData = reportDoc.data();
          submittedByName =
              await _getUserName(reportData?['staffId']?.toString());
        }
      }

      for (final toolId in toolIds) {
        try {
          final toolDoc =
              await _firestore.collection('tools').doc(toolId.toString()).get();
          if (toolDoc.exists) {
            toolNames.add(
              _displayValue(
                toolDoc.data()?['name'],
                fallback: 'Thiết bị không tên',
              ),
            );
          } else {
            toolNames.add('Tool không tồn tại');
          }
        } catch (_) {
          toolNames.add('Tool không tồn tại');
        }
      }

      for (final assigneeId in assigneeIds) {
        assigneeNames.add(await _getUserName(assigneeId.toString()));
      }

      if (!mounted) return;

      setState(() {
        _branchName = branchName;
        _completedByName = completedByName;
        _submittedByName = submittedByName;
        _toolNames = toolNames;
        _assigneeNames = assigneeNames;
        _reportData = reportData;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _branchName = 'N/A';
        _completedByName = 'N/A';
        _submittedByName = 'N/A';
        _toolNames = [];
        _assigneeNames = [];
        _reportData = null;
        _isLoading = false;
      });
    }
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

  Widget _buildChip(String text, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5.sp,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildChipList(
    List<String> values,
    Color color, {
    String empty = 'Chưa có',
  }) {
    if (values.isEmpty) {
      return Text(
        empty,
        style: TextStyle(
          fontSize: 13.sp,
          color: AppColors.textSecondary,
          height: 1.4,
        ),
      );
    }

    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: values.map((item) => _buildChip(item, color)).toList(),
    );
  }

  Widget _buildStatusBadge() {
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
          Icon(Icons.check_circle_rounded,
              size: 14.sp, color: AppColors.success),
          SizedBox(width: 6.w),
          Text(
            'Đã hoàn thành',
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

  Widget _buildTypeBadge(String type) {
    final color = _taskTypeColor(type);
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
          Icon(_taskTypeIcon(type), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _taskTypeLabel(type),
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

  Widget _buildMetricItem({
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
          borderRadius: BorderRadius.circular(16.r),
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

  Widget _buildImageCard({
    required String label,
    required String imageUrl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 10.h),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: AppColors.border),
            color: AppColors.secondaryBg,
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                color: AppColors.secondaryBg,
                child: const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              errorWidget: (_, __, ___) => Container(
                color: AppColors.secondaryBg,
                child: Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.textSecondary,
                    size: 32.sp,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderCard({
    required String title,
    required String type,
  }) {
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
                  Icons.fact_check_rounded,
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
                      'Chi tiết hoàn thành task',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      title,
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
          SizedBox(height: 14.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                _buildStatusBadge(),
                _buildTypeBadge(type),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.pageGradient,
        ),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _buildLoadingView();

    final taskData = widget.taskDoc.data() ?? {};

    final title = _displayValue(taskData['title'], fallback: 'Chưa có tiêu đề');
    final rawType = (taskData['type'] ?? '').toString();
    final description =
        _displayValue(taskData['description'], fallback: 'Không có mô tả');
    final completedAt = _formatTimestamp(taskData['completedAt']);

    final summary = _displayValue(
      _reportData?['summary'],
      fallback: 'Chưa có tóm tắt kết quả',
    );
    final note = _displayValue(
      _reportData?['note'],
      fallback: 'Không có ghi chú thêm',
    );

    final beforeImageUrl = (_reportData?['beforeImageUrl'] ?? '').toString();
    final afterImageUrl = (_reportData?['afterImageUrl'] ?? '').toString();
    final imageUrls = List<String>.from(_reportData?['imageUrls'] ?? []);

    final additionalImages = imageUrls.where((url) {
      return url.isNotEmpty && url != beforeImageUrl && url != afterImageUrl;
    }).toList();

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
                    _buildHeaderCard(
                      title: title,
                      type: rawType,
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
                                  'Kết quả hoàn thành',
                                ),
                                SizedBox(height: 14.h),
                                Row(
                                  children: [
                                    _buildMetricItem(
                                      icon: Icons.schedule_rounded,
                                      label: 'Hoàn thành',
                                      value: completedAt,
                                      color: AppColors.success,
                                    ),
                                    SizedBox(width: 10.w),
                                    _buildMetricItem(
                                      icon: Icons.verified_user_outlined,
                                      label: 'Người hoàn tất',
                                      value: _completedByName,
                                      color: AppColors.warning,
                                    ),
                                  ],
                                ),
                                SizedBox(height: 10.h),
                                Row(
                                  children: [
                                    _buildMetricItem(
                                      icon: Icons.person_outline_rounded,
                                      label: 'Người báo cáo',
                                      value: _submittedByName,
                                      color: AppColors.info,
                                    ),
                                    SizedBox(width: 10.w),
                                    _buildMetricItem(
                                      icon: Icons.business_rounded,
                                      label: 'Chi nhánh',
                                      value: _branchName,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                                SizedBox(height: 14.h),
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(16.w),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(20.r),
                                    border: Border.all(
                                      color: AppColors.success.withOpacity(0.18),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tóm tắt kết quả',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: AppColors.success,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      SizedBox(height: 8.h),
                                      Text(
                                        summary,
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          height: 1.55,
                                        ),
                                      ),
                                      SizedBox(height: 10.h),
                                      Text(
                                        note,
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          color: AppColors.textSecondary,
                                          height: 1.55,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            _buildSectionCard(
                              children: [
                                _buildSectionTitle('Thông tin task gốc'),
                                SizedBox(height: 12.h),
                                _buildInfoTile(
                                  icon: Icons.assignment_outlined,
                                  label: 'Tiêu đề task',
                                  color: AppColors.primary,
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                _buildInfoTile(
                                  icon: Icons.description_outlined,
                                  label: 'Mô tả công việc',
                                  color: AppColors.info,
                                  child: Text(
                                    description,
                                    style: TextStyle(
                                      fontSize: 13.5.sp,
                                      color: AppColors.textSecondary,
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                _buildInfoTile(
                                  icon: Icons.qr_code_rounded,
                                  label: 'Mã task',
                                  color: AppColors.textSecondary,
                                  child: Text(
                                    widget.taskDoc.id,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            _buildSectionCard(
                              children: [
                                _buildSectionTitle('Nhân sự liên quan'),
                                SizedBox(height: 12.h),
                                _buildInfoTile(
                                  icon: Icons.groups_rounded,
                                  label: 'Assignees',
                                  color: AppColors.info,
                                  child: _buildChipList(
                                    _assigneeNames,
                                    AppColors.info,
                                    empty: 'Không có nhân sự được giao',
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            _buildSectionCard(
                              children: [
                                _buildSectionTitle('Thiết bị liên quan'),
                                SizedBox(height: 12.h),
                                _buildInfoTile(
                                  icon: Icons.build_circle_outlined,
                                  label: 'Tools',
                                  color: AppColors.warning,
                                  child: _buildChipList(
                                    _toolNames,
                                    AppColors.warning,
                                    empty: 'Không có thiết bị liên quan',
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            _buildSectionCard(
                              children: [
                                _buildSectionTitle(
                                  'Ảnh xác thực',
                                  subtitle:
                                      'Ảnh trước/sau và ảnh bổ sung từ báo cáo hoàn thành.',
                                ),
                                SizedBox(height: 12.h),
                                if (beforeImageUrl.isNotEmpty) ...[
                                  _buildImageCard(
                                    label: 'Ảnh trước khi hoàn thành',
                                    imageUrl: beforeImageUrl,
                                  ),
                                  SizedBox(height: 14.h),
                                ],
                                if (afterImageUrl.isNotEmpty) ...[
                                  _buildImageCard(
                                    label: 'Ảnh sau khi hoàn thành',
                                    imageUrl: afterImageUrl,
                                  ),
                                  SizedBox(height: 14.h),
                                ],
                                if (additionalImages.isNotEmpty) ...[
                                  ...additionalImages.map(
                                    (url) => Padding(
                                      padding: EdgeInsets.only(bottom: 14.h),
                                      child: _buildImageCard(
                                        label: 'Ảnh bổ sung',
                                        imageUrl: url,
                                      ),
                                    ),
                                  ),
                                ],
                                if (beforeImageUrl.isEmpty &&
                                    afterImageUrl.isEmpty &&
                                    additionalImages.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.all(14.w),
                                    decoration: BoxDecoration(
                                      color: AppColors.secondaryBg,
                                      borderRadius: BorderRadius.circular(18.r),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      'Không có ảnh xác thực',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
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
                                      color:
                                          AppColors.primary.withOpacity(0.12),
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
                                      'Màn hình này nên ưu tiên hiển thị kết quả hoàn thành, ảnh xác thực và báo cáo của staff. Thông tin task gốc chỉ đóng vai trò đối chiếu.',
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
                            SizedBox(height: 8.h),
                          ],
                        ),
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