// lib/screens/management/staff_task_management/staff_task_complete.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/task_services.dart';

class StaffTaskCompleteScreen extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> taskDoc;

  const StaffTaskCompleteScreen({
    super.key,
    required this.taskDoc,
  });

  @override
  State<StaffTaskCompleteScreen> createState() =>
      _StaffTaskCompleteScreenState();
}

class _StaffTaskCompleteScreenState extends State<StaffTaskCompleteScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _summaryController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final TaskServices _taskServices = TaskServices();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  File? _image1;
  File? _image2;
  bool _isLoading = false;

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  List<String> _readToolIds(Map<String, dynamic> data) {
    return List<String>.from(
      (data['toolIds'] ?? []).map((toolId) => toolId.toString()),
    );
  }

  String _getTaskTypeLabel(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return 'Task fix tool';
      case 'free_task':
        return 'Task tự do';
      default:
        return 'Không xác định';
    }
  }

  Color _getTaskTypeColor(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return AppColors.warning;
      case 'free_task':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getTaskTypeIcon(String rawType) {
    switch (rawType.trim()) {
      case 'fix_tool':
        return Icons.build_circle_outlined;
      case 'free_task':
        return Icons.task_alt_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.trim()) {
      case 'Mới tạo':
        return AppColors.warning;
      case 'Đang làm':
        return AppColors.info;
      case 'Tạm dừng':
        return AppColors.warning;
      case 'Hoàn thành':
        return AppColors.success;
      case 'Hủy':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.trim()) {
      case 'Mới tạo':
        return Icons.fiber_new_rounded;
      case 'Đang làm':
        return Icons.autorenew_rounded;
      case 'Tạm dừng':
        return Icons.pause_circle_rounded;
      case 'Hoàn thành':
        return Icons.check_circle_rounded;
      case 'Hủy':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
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

  Future<void> _pickImage(int index) async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    _safeSetState(() {
      if (index == 1) {
        _image1 = File(image.path);
      } else {
        _image2 = File(image.path);
      }
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    if (_image1 == null || _image2 == null) {
      _showSnackBar('Vui lòng chọn đủ 2 ảnh xác thực', isError: true);
      return;
    }

    final staffId = _auth.currentUser?.uid;
    if (staffId == null) {
      _showSnackBar('Không tìm thấy tài khoản đăng nhập', isError: true);
      return;
    }

    final taskData = widget.taskDoc.data();
    if (taskData == null) {
      _showSnackBar('Không đọc được dữ liệu task', isError: true);
      return;
    }

    final currentStatus = (taskData['status'] ?? '').toString().trim();
    if (currentStatus != 'Đang làm') {
      _showSnackBar(
        'Chỉ có thể hoàn thành task khi đang ở trạng thái Đang làm',
        isError: true,
      );
      return;
    }

    _safeSetState(() => _isLoading = true);

    try {
      final toolIds = _readToolIds(taskData);

      final result = await _taskServices.completeTaskWithReport(
        taskDoc: widget.taskDoc,
        staffId: staffId,
        summary: _summaryController.text.trim(),
        note: _noteController.text.trim(),
        images: [_image1!, _image2!],
        toolIds: toolIds,
      );

      if (!mounted) return;

      final isError = result.startsWith('Lỗi:');
      _showSnackBar(result, isError: isError);

      if (!isError) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      _showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      _safeSetState(() => _isLoading = false);
    }
  }


  Widget _buildHeaderCard({
    required String title,
    required String status,
    required String taskTypeLabel,
    required Color taskTypeColor,
    required IconData taskTypeIcon,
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
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withOpacity(0.10),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.task_alt_rounded,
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
                      'Báo cáo hoàn thành',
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
                _buildStatusBadge(status),
                _buildTypeBadge(taskTypeLabel, taskTypeColor, taskTypeIcon),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final color = _getStatusColor(status);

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
          Icon(_getStatusIcon(status), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            status,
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

  Widget _buildTypeBadge(
    String label,
    Color color,
    IconData icon,
  ) {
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

  Widget _buildImagePickerCard({
    required String label,
    required String caption,
    required File? file,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    final hasImage = file != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(20.r),
        child: Container(
          width: double.infinity,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 10.h),
                child: Row(
                  children: [
                    Container(
                      width: 38.w,
                      height: 38.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accentColor.withOpacity(0.12),
                      ),
                      child: Icon(
                        Icons.photo_camera_back_outlined,
                        size: 18.sp,
                        color: accentColor,
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            caption,
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      hasImage
                          ? Icons.edit_rounded
                          : Icons.add_photo_alternate_outlined,
                      size: 18.sp,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
              Container(
                height: 180.h,
                width: double.infinity,
                margin: EdgeInsets.fromLTRB(14.w, 0, 14.w, 14.h),
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: hasImage
                    ? Image.file(file, fit: BoxFit.cover)
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            size: 34.sp,
                            color: accentColor,
                          ),
                          SizedBox(height: 10.h),
                          Text(
                            'Chạm để chọn ảnh',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            'Ảnh rõ, đúng nội dung hoàn thành',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildEditorBlock({
  required IconData icon,
  required Color accentColor,
  required String title,
  required String subtitle,
  required Widget child,
}) {
  return Container(
    width: double.infinity,
    padding: EdgeInsets.all(14.w),
    decoration: BoxDecoration(
      color: AppColors.secondaryBg.withOpacity(0.72),
      borderRadius: BorderRadius.circular(20.r),
      border: Border.all(
        color: AppColors.border.withOpacity(0.9),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34.w,
              height: 34.w,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10.r),
                color: accentColor.withOpacity(0.10),
              ),
              child: Icon(
                icon,
                size: 17.sp,
                color: accentColor,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        child,
      ],
    ),
  );
}

Widget _buildModernTextField({
  required TextEditingController controller,
  required String hint,
  required int maxLines,
  String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: controller,
    maxLines: maxLines,
    textInputAction: TextInputAction.newline,
    style: TextStyle(
      fontSize: 14.sp,
      color: AppColors.textPrimary,
      height: 1.5,
      fontWeight: FontWeight.w500,
    ),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13.sp,
        color: AppColors.textTertiary,
        height: 1.45,
      ),
      filled: true,
      fillColor: Colors.white.withOpacity(0.92),
      contentPadding: EdgeInsets.symmetric(
        horizontal: 14.w,
        vertical: 14.h,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(
          color: AppColors.border.withOpacity(0.8),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(
          color: AppColors.border.withOpacity(0.8),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(
          color: AppColors.primary.withOpacity(0.55),
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(
          color: AppColors.error.withOpacity(0.85),
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(
          color: AppColors.error,
          width: 1.4,
        ),
      ),
    ),
    validator: validator,
  );
}

  Widget _buildLoadingOverlay() {
    return Container(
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
                'Đang gửi báo cáo...',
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
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _summaryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.taskDoc.data() ?? {};
    final title = _displayValue(data['title'], fallback: 'Chưa có tiêu đề');
    _displayValue(data['description'], fallback: 'Không có mô tả');
    final status = _displayValue(data['status'], fallback: 'Chưa có trạng thái');
    final rawType = (data['type'] ?? '').toString().trim();
    final taskTypeLabel = _getTaskTypeLabel(rawType);
    final taskTypeColor = _getTaskTypeColor(rawType);
    final taskTypeIcon = _getTaskTypeIcon(rawType);
    _readToolIds(data);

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
                        _buildHeaderCard(
                          title: title,
                          status: status,
                          taskTypeLabel: taskTypeLabel,
                          taskTypeColor: taskTypeColor,
                          taskTypeIcon: taskTypeIcon,
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding:
                                EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              
                                  _buildSectionCard(
                                    padding: EdgeInsets.all(18.w),
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 42.w,
                                            height: 42.w,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.success.withOpacity(0.10),
                                            ),
                                            child: Icon(
                                              Icons.edit_note_rounded,
                                              color: AppColors.success,
                                              size: 20.sp,
                                            ),
                                          ),
                                          SizedBox(width: 12.w),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Nội dung hoàn thành',
                                                  style: TextStyle(
                                                    fontSize: 16.sp,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                                SizedBox(height: 4.h),
                                                Text(
                                                  'Điền kết quả thực hiện và ghi chú bổ sung một cách ngắn gọn, rõ ràng.',
                                                  style: TextStyle(
                                                    fontSize: 12.sp,
                                                    color: AppColors.textSecondary,
                                                    height: 1.45,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 16.h),
                                      _buildEditorBlock(
                                        icon: Icons.assignment_turned_in_outlined,
                                        accentColor: AppColors.success,
                                        title: 'Tóm tắt kết quả',
                                        subtitle: 'Phần bắt buộc, nên mô tả kết quả xử lý chính.',
                                        child: _buildModernTextField(
                                          controller: _summaryController,
                                          hint: 'Ví dụ: Đã sửa xong thiết bị, vệ sinh lại khu vực và kiểm tra hoạt động ổn định.',
                                          maxLines: 4,
                                          validator: (value) {
                                            if (value == null || value.trim().isEmpty) {
                                              return 'Vui lòng nhập tóm tắt kết quả';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                      SizedBox(height: 14.h),
                                      _buildEditorBlock(
                                        icon: Icons.sticky_note_2_outlined,
                                        accentColor: AppColors.info,
                                        title: 'Ghi chú thêm',
                                        subtitle: 'Thông tin phát sinh, lưu ý bàn giao hoặc đề xuất tiếp theo.',
                                        child: _buildModernTextField(
                                          controller: _noteController,
                                          hint: 'Ví dụ: Cần theo dõi thêm trong 1-2 ngày hoặc thay mới nếu tái lỗi.',
                                          maxLines: 5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildSectionCard(
                                    children: [
                                      _buildSectionTitle('Ảnh xác thực'),
                                      SizedBox(height: 12.h),
                                      _buildImagePickerCard(
                                        label: 'Ảnh xác thực 1',
                                        caption:
                                            'Ảnh tổng quan hoặc hiện trạng sau xử lý',
                                        file: _image1,
                                        onTap: () => _pickImage(1),
                                        accentColor: AppColors.info,
                                      ),
                                      SizedBox(height: 12.h),
                                      _buildImagePickerCard(
                                        label: 'Ảnh xác thực 2',
                                        caption:
                                            'Ảnh chi tiết chứng minh task đã hoàn thành',
                                        file: _image2,
                                        onTap: () => _pickImage(2),
                                        accentColor: AppColors.warning,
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
                                        color: AppColors.primary
                                            .withOpacity(0.16),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 42.w,
                                          height: 42.w,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppColors.primary
                                                .withOpacity(0.12),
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
                                            'Sau khi gửi, task sẽ được chuyển sang lịch sử hoàn thành kèm theo nội dung báo cáo và 2 ảnh xác thực bạn đã chọn.',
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
                                  SizedBox(height: 18.h),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52.h,
                                    child: ElevatedButton.icon(
                                      onPressed: _isLoading ? null : _submit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.success,
                                        disabledBackgroundColor:
                                            AppColors.success.withOpacity(0.55),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18.r),
                                        ),
                                      ),
                                      icon: _isLoading
                                          ? SizedBox(
                                              width: 18.w,
                                              height: 18.w,
                                              child:
                                                  const CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2.2,
                                              ),
                                            )
                                          : Icon(
                                              Icons.task_alt_rounded,
                                              color: Colors.white,
                                              size: 20.sp,
                                            ),
                                      label: Text(
                                        _isLoading
                                            ? 'Đang gửi báo cáo...'
                                            : 'Xác nhận hoàn thành',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isLoading) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }
}