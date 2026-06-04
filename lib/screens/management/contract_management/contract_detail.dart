// lib/screens/management/contract_detail.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/contract_services.dart';
import 'contract_edit.dart';

class ContractDetailScreen extends StatefulWidget {
  final String userId;
  final DocumentSnapshot<Map<String, dynamic>> contractDoc;
  final bool isCurrentUserAdmin;

  const ContractDetailScreen({
    super.key,
    required this.userId,
    required this.contractDoc,
    this.isCurrentUserAdmin = false,
  });

  @override
  State<ContractDetailScreen> createState() => _ContractDetailScreenState();
}

class _ContractDetailScreenState extends State<ContractDetailScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ContractServices _contractServices = ContractServices();

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  final Map<String, String> _userNames = {};
  final Map<String, String> _adminNames = {};

  late final String _contractId;
  late Map<String, dynamic> _contractData;

  bool _isRefreshing = false;
  bool _isSubmittingExtension = false;
  bool _hasPendingExtensionRequest = false;

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  @override
  void initState() {
    super.initState();

    _contractId = widget.contractDoc.id;
    _contractData = Map<String, dynamic>.from(widget.contractDoc.data() ?? {});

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
    _loadExtensionState();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadExtensionState() async {
    try {
      final pending =
          await _contractServices.hasPendingExtensionRequest(_contractId);
      if (!mounted) return;
      _safeSetState(() {
        _hasPendingExtensionRequest = pending;
      });
    } catch (_) {}
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'active':
        return AppColors.success;
      case 'expired':
        return AppColors.error;
      case 'terminated':
        return AppColors.textSecondary;
      case 'pending_extension':
        return AppColors.warning;
      default:
        return AppColors.info;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'active':
        return Icons.verified_outlined;
      case 'expired':
        return Icons.event_busy;
      case 'terminated':
        return Icons.cancel_outlined;
      case 'pending_extension':
        return Icons.hourglass_bottom_rounded;
      default:
        return Icons.description_outlined;
    }
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Đang hiệu lực';
      case 'expired':
        return 'Đã hết hạn';
      case 'terminated':
        return 'Đã chấm dứt';
      case 'pending_extension':
        return 'Chờ gia hạn';
      default:
        return 'Không rõ';
    }
  }

  String _getTypeLabel(String type) {
    switch (type) {
      case 'rental_contract':
        return 'Hợp đồng thuê nhà';
      case 'other_contract':
        return 'Hợp đồng khác';
      default:
        return 'Không rõ loại';
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'rental_contract':
        return AppColors.info;
      case 'other_contract':
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'rental_contract':
        return Icons.home_work_outlined;
      case 'other_contract':
        return Icons.insert_drive_file_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _formatDateTime(dynamic timestamp) {
    if (timestamp == null) return 'N/A';

    try {
      DateTime dt;
      if (timestamp is Timestamp) {
        dt = timestamp.toDate();
      } else if (timestamp is DateTime) {
        dt = timestamp;
      } else if (timestamp is String) {
        dt = DateTime.parse(timestamp);
      } else {
        return 'N/A';
      }

      final dd = dt.day.toString().padLeft(2, '0');
      final mm = dt.month.toString().padLeft(2, '0');
      final yyyy = dt.year.toString();
      final hh = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$dd/$mm/$yyyy • $hh:$min';
    } catch (_) {
      return 'N/A';
    }
  }

  String _formatDateOnly(dynamic timestamp) {
    if (timestamp == null) return 'Chưa có';

    try {
      DateTime dt;
      if (timestamp is Timestamp) {
        dt = timestamp.toDate();
      } else if (timestamp is DateTime) {
        dt = timestamp;
      } else if (timestamp is String) {
        dt = DateTime.parse(timestamp);
      } else {
        return 'Chưa có';
      }

      final dd = dt.day.toString().padLeft(2, '0');
      final mm = dt.month.toString().padLeft(2, '0');
      final yyyy = dt.year.toString();
      return '$dd/$mm/$yyyy';
    } catch (_) {
      return 'Chưa có';
    }
  }

  Future<String> _getUserName(String userId) async {
    if (userId.trim().isEmpty) return 'Người dùng';
    if (_userNames.containsKey(userId)) return _userNames[userId]!;

    try {
      final doc = await _firestore.collection('user').doc(userId).get();
      if (!doc.exists) return 'Người dùng';

      final data = doc.data() ?? {};
      final name = _displayValue(data['name'], fallback: 'Người dùng');
      _userNames[userId] = name;
      return name;
    } catch (_) {
      return 'Người dùng';
    }
  }

  Future<String> _getAdminName(String adminId) async {
    if (adminId.trim().isEmpty) return 'Quản trị viên';
    if (_adminNames.containsKey(adminId)) return _adminNames[adminId]!;

    try {
      final doc = await _firestore.collection('user').doc(adminId).get();
      if (!doc.exists) return 'Quản trị viên';

      final data = doc.data() ?? {};
      final name = _displayValue(data['name'], fallback: 'Quản trị viên');
      _adminNames[adminId] = name;
      return name;
    } catch (_) {
      return 'Quản trị viên';
    }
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
            _getStatusLabel(status),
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

  Widget _buildTypeBadge(String type) {
    final color = _getTypeColor(type);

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
          Icon(_getTypeIcon(type), size: 14.sp, color: color),
          SizedBox(width: 6.w),
          Text(
            _getTypeLabel(type),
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

  Widget _buildPendingBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.warning.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 14.sp,
            color: AppColors.warning,
          ),
          SizedBox(width: 6.w),
          Text(
            'Có yêu cầu chờ xử lý',
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.warning,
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

  Future<void> _reloadContract() async {
    final freshDoc = await _contractServices.getContractById(_contractId);
    if (!mounted) return;

    if (freshDoc.exists && freshDoc.data() != null) {
      _safeSetState(() {
        _contractData = Map<String, dynamic>.from(freshDoc.data()!);
      });

      await _loadExtensionState();
    }
  }

  Future<void> _onRefresh() async {
    _safeSetState(() => _isRefreshing = true);
    try {
      await _reloadContract();
    } catch (_) {
    } finally {
      if (mounted) {
        _safeSetState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _openEditScreen() async {
    if (!widget.isCurrentUserAdmin) {
      _showSnackBar('Bạn không có quyền chỉnh sửa hợp đồng', isError: true);
      return;
    }

    final freshDoc = await _contractServices.getContractById(_contractId);
    if (!mounted) return;

    if (!freshDoc.exists || freshDoc.data() == null) {
      _showSnackBar('Không tìm thấy dữ liệu hợp đồng mới nhất', isError: true);
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractEditScreen(
          userId: widget.userId,
          contractDoc: freshDoc,
        ),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      await _reloadContract();
    }
  }

  Future<void> _showExtensionRequestDialog() async {
    final formKey = GlobalKey<FormState>();
    String description = '';
    bool isSubmittingInDialog = false;
    bool dialogAlive = true;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void safeDialogSetState(VoidCallback fn) {
              if (!dialogAlive) return;
              if (!(context as Element).mounted) return;
              setDialogState(fn);
            }

            Future<void> submit() async {
              FocusScope.of(dialogContext).unfocus();

              final isValid = formKey.currentState?.validate() ?? false;
              if (!isValid) return;

              formKey.currentState?.save();
              final trimmedDescription = description.trim();

              if (trimmedDescription.isEmpty) {
                _showSnackBar(
                  'Vui lòng nhập mô tả hoặc lý do gia hạn',
                  isError: true,
                );
                return;
              }

              safeDialogSetState(() => isSubmittingInDialog = true);
              _safeSetState(() => _isSubmittingExtension = true);

              try {
                final result = await _contractServices.submitExtensionRequest(
                  contractId: _contractId,
                  description: trimmedDescription,
                );

                if (!mounted) return;

                if (result.startsWith('Lỗi:')) {
                  _showSnackBar(result, isError: true);
                  safeDialogSetState(() => isSubmittingInDialog = false);
                  return;
                }

                dialogAlive = false;
                if (Navigator.of(dialogContext).canPop()) {
                  Navigator.of(dialogContext).pop();
                }

                if (!mounted) return;
                _showSnackBar(result);
                await _reloadContract();
              } catch (e) {
                if (!mounted) return;
                _showSnackBar(
                  'Có lỗi khi gửi yêu cầu gia hạn: $e',
                  isError: true,
                );
                safeDialogSetState(() => isSubmittingInDialog = false);
              } finally {
                if (mounted) {
                  _safeSetState(() => _isSubmittingExtension = false);
                }
              }
            }

            return PopScope(
              canPop: !isSubmittingInDialog,
              onPopInvoked: (didPop) {
                if (didPop) dialogAlive = false;
              },
              child: AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24.r),
                ),
                titlePadding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 8.h),
                contentPadding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 8.h),
                actionsPadding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                title: Row(
                  children: [
                    Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.warning.withOpacity(0.12),
                      ),
                      child: Icon(
                        Icons.send_outlined,
                        color: AppColors.warning,
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Text(
                        'Yêu cầu gia hạn hợp đồng',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: 420.w,
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Vui lòng nhập lý do hoặc mô tả cho yêu cầu gia hạn. Yêu cầu sẽ được gửi tới quản trị viên để xét duyệt.',
                          style: TextStyle(
                            fontSize: 13.sp,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        SizedBox(height: 14.h),
                        TextFormField(
                          initialValue: '',
                          enabled: !isSubmittingInDialog,
                          maxLines: 5,
                          minLines: 4,
                          onChanged: (value) => description = value,
                          onSaved: (value) => description = value ?? '',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Vui lòng nhập mô tả hoặc lý do gia hạn';
                            }
                            return null;
                          },
                          decoration: InputDecoration(
                            hintText:
                                'Ví dụ: Tôi muốn tiếp tục gia hạn thêm 1 năm...',
                            hintStyle: TextStyle(
                              fontSize: 13.sp,
                              color: AppColors.textTertiary,
                            ),
                            filled: true,
                            fillColor: AppColors.secondaryBg,
                            contentPadding: EdgeInsets.all(14.w),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16.r),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16.r),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16.r),
                              borderSide: const BorderSide(
                                color: AppColors.warning,
                                width: 1.4,
                              ),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16.r),
                              borderSide: const BorderSide(
                                color: AppColors.error,
                                width: 1.2,
                              ),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16.r),
                              borderSide: const BorderSide(
                                color: AppColors.error,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  OutlinedButton(
                    onPressed: isSubmittingInDialog
                        ? null
                        : () {
                            dialogAlive = false;
                            FocusScope.of(dialogContext).unfocus();
                            Navigator.of(dialogContext).pop();
                          },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: Text(
                      'Đóng',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: isSubmittingInDialog ? null : submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.warning,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: isSubmittingInDialog
                        ? SizedBox(
                            width: 18.w,
                            height: 18.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Gửi yêu cầu',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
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

  void _openImageViewer(List<String> imageUrls, int initialIndex) {
    if (imageUrls.isEmpty) return;

    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, __, ___) {
          return _ContractImageViewer(
            imageUrls: imageUrls,
            initialIndex: initialIndex,
          );
        },
      ),
    );
  }


  Widget _buildHeaderCard({
    required String title,
    required String status,
    required String type,
    required bool canEdit,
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
                  Icons.description_rounded,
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
                      'Chi tiết hợp đồng',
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
              if (_isRefreshing)
                Padding(
                  padding: EdgeInsets.only(right: 8.w),
                  child: SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
          SizedBox(height: 14.h),

        ],
      ),
    );
  }

  Widget _buildImageTile({
    required List<String> imageUrls,
    required int index,
  }) {
    final url = imageUrls[index];

    return GestureDetector(
      onTap: () => _openImageViewer(imageUrls, index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              color: AppColors.secondaryBg,
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.textTertiary,
                    size: 28.sp,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8.w,
              bottom: 8.h,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 8.w,
                  vertical: 5.h,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(999.r),
                ),
                child: Text(
                  '${index + 1}/${imageUrls.length}',
                  style: TextStyle(
                    fontSize: 10.sp,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _contractData;
    final name = _displayValue(data['name'], fallback: 'Hợp đồng');
    final description = _displayValue(
      data['description'],
      fallback: 'Không có mô tả cho hợp đồng này',
    );
    final status = (data['status'] ?? '').toString();
    final type = (data['type'] ?? '').toString();
    final userId = (data['userId'] ?? '').toString();
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    final moveInDate = data['moveInDate'];
    final endDate = data['endDate'];
    final reviewedBy = (data['reviewedBy'] ?? '').toString();
    final branchId = (data['branchId'] ?? '').toString();
    final branchName =
        _displayValue(data['branchName'], fallback: 'Chưa có chi nhánh');
    final durationYearsRaw = data['durationYears'];
    final remainingDaysRaw = data['remainingDays'];

    final durationYears = durationYearsRaw == null
        ? null
        : int.tryParse(durationYearsRaw.toString());
    final remainingDays = remainingDaysRaw == null
        ? null
        : int.tryParse(remainingDaysRaw.toString());

    final imageUrls = List<String>.from(data['imageUrls'] ?? []);

    final canExtension = _contractServices.canRequestExtension(data);
    final canShowExtensionButton = !widget.isCurrentUserAdmin &&
        type == 'rental_contract' &&
        canExtension &&
        !_hasPendingExtensionRequest &&
        status != 'pending_extension';

    final canEdit = widget.isCurrentUserAdmin;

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
                          title: name,
                          status: status,
                          type: type,
                          canEdit: canEdit,
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: AppColors.primary,
                            backgroundColor: Colors.white,
                            onRefresh: _onRefresh,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding:
                                  EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildSectionCard(
                                    children: [
                                      Wrap(
                                        spacing: 8.w,
                                        runSpacing: 8.h,
                                        children: [
                                          _buildStatusBadge(status),
                                          _buildTypeBadge(type),
                                          if (_hasPendingExtensionRequest ||
                                              status == 'pending_extension')
                                            _buildPendingBadge(),
                                        ],
                                      ),
                                      SizedBox(height: 14.h),
                                      Text(
                                        name,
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
                                          borderRadius:
                                              BorderRadius.circular(18.r),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          description,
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
                                      _buildSectionTitle('Thông tin chung'),
                                      SizedBox(height: 12.h),
                                      FutureBuilder<String>(
                                        future: _getUserName(userId),
                                        builder: (context, snapshot) {
                                          return _buildInfoTile(
                                            icon: Icons.person_outline_rounded,
                                            label: 'Người sử dụng',
                                            color: AppColors.primary,
                                            child: Text(
                                              snapshot.data ?? 'Đang tải...',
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
                                        icon: Icons.apartment_rounded,
                                        label: 'Chi nhánh',
                                        color: AppColors.info,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              branchName,
                                              style: TextStyle(
                                                fontSize: 14.sp,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            if (branchId.trim().isNotEmpty) ...[
                                              SizedBox(height: 4.h),
                                              Text(
                                                'Branch ID: $branchId',
                                                style: TextStyle(
                                                  fontSize: 12.sp,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      SizedBox(height: 12.h),
                                      _buildInfoTile(
                                        icon: Icons.event_note_rounded,
                                        label: 'Ngày tạo',
                                        color: AppColors.info,
                                        child: Text(
                                          _formatDateTime(createdAt),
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
                                          _formatDateTime(updatedAt),
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (reviewedBy.isNotEmpty) ...[
                                        SizedBox(height: 12.h),
                                        FutureBuilder<String>(
                                          future: _getAdminName(reviewedBy),
                                          builder: (context, snapshot) {
                                            return _buildInfoTile(
                                              icon: Icons
                                                  .admin_panel_settings_outlined,
                                              label: 'Người xử lý gần nhất',
                                              color: AppColors.warning,
                                              child: Text(
                                                snapshot.data ?? 'Đang tải...',
                                                style: TextStyle(
                                                  fontSize: 14.sp,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.textPrimary,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (type == 'rental_contract') ...[
                                    SizedBox(height: 14.h),
                                    _buildSectionCard(
                                      children: [
                                        _buildSectionTitle(
                                            'Thông tin thuê nhà'),
                                        SizedBox(height: 12.h),
                                        _buildInfoTile(
                                          icon: Icons.login_rounded,
                                          label: 'Ngày vào ở',
                                          color: AppColors.success,
                                          child: Text(
                                            _formatDateOnly(moveInDate),
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        SizedBox(height: 12.h),
                                        _buildInfoTile(
                                          icon: Icons.logout_rounded,
                                          label: 'Ngày hết hợp đồng',
                                          color: AppColors.error,
                                          child: Text(
                                            _formatDateOnly(endDate),
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        SizedBox(height: 12.h),
                                        _buildInfoTile(
                                          icon: Icons.timelapse_outlined,
                                          label: 'Thời hạn & ngày còn lại',
                                          color: AppColors.info,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                durationYears == null
                                                    ? 'Thời hạn: Chưa xác định'
                                                    : 'Thời hạn: $durationYears năm',
                                                style: TextStyle(
                                                  fontSize: 14.sp,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.textPrimary,
                                                ),
                                              ),
                                              SizedBox(height: 4.h),
                                              Text(
                                                remainingDays == null
                                                    ? 'Số ngày còn lại: Chưa xác định'
                                                    : 'Số ngày còn lại: $remainingDays ngày',
                                                style: TextStyle(
                                                  fontSize: 13.sp,
                                                  color: remainingDays != null &&
                                                          remainingDays <= 0
                                                      ? AppColors.error
                                                      : AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  SizedBox(height: 14.h),
                                  _buildSectionCard(
                                    children: [
                                      _buildSectionTitle('Hình ảnh hợp đồng'),
                                      SizedBox(height: 12.h),
                                      if (imageUrls.isEmpty)
                                        Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.all(16.w),
                                          decoration: BoxDecoration(
                                            color: AppColors.secondaryBg,
                                            borderRadius:
                                                BorderRadius.circular(18.r),
                                            border: Border.all(
                                              color: AppColors.border,
                                            ),
                                          ),
                                          child: Text(
                                            'Chưa có hình ảnh cho hợp đồng này',
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        )
                                      else
                                        GridView.builder(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          gridDelegate:
                                              SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 3,
                                            crossAxisSpacing: 10.w,
                                            mainAxisSpacing: 10.h,
                                            childAspectRatio: 0.80,
                                          ),
                                          itemCount: imageUrls.length,
                                          itemBuilder: (context, index) {
                                            return _buildImageTile(
                                              imageUrls: imageUrls,
                                              index: index,
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                  if (type == 'rental_contract') ...[
                                    SizedBox(height: 14.h),
                                    Container(
                                      width: double.infinity,
                                      padding: EdgeInsets.all(16.w),
                                      decoration: BoxDecoration(
                                        color:
                                            AppColors.primary.withOpacity(0.08),
                                        borderRadius:
                                            BorderRadius.circular(22.r),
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
                                              _hasPendingExtensionRequest ||
                                                      status ==
                                                          'pending_extension'
                                                  ? 'Hợp đồng này đang có yêu cầu gia hạn chờ xử lý.'
                                                  : canExtension
                                                      ? 'Hợp đồng này đủ điều kiện gửi yêu cầu gia hạn vì còn dưới 30 ngày và chưa bị chấm dứt.'
                                                      : 'Hợp đồng này hiện không đủ điều kiện gia hạn.',
                                              style: TextStyle(
                                                fontSize: 13.sp,
                                                color:
                                                    AppColors.textSecondary,
                                                height: 1.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (canShowExtensionButton) ...[
                                    SizedBox(height: 18.h),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52.h,
                                      child: ElevatedButton.icon(
                                        onPressed: _isSubmittingExtension
                                            ? null
                                            : _showExtensionRequestDialog,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.warning,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(18.r),
                                          ),
                                        ),
                                        icon: _isSubmittingExtension
                                            ? SizedBox(
                                                width: 18.w,
                                                height: 18.w,
                                                child:
                                                    const CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : Icon(
                                                Icons.send_outlined,
                                                color: Colors.white,
                                                size: 20.sp,
                                              ),
                                        label: Text(
                                          _isSubmittingExtension
                                              ? 'Đang gửi yêu cầu...'
                                              : 'Gửi yêu cầu gia hạn',
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (canEdit) ...[
                                    SizedBox(height: 12.h),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52.h,
                                      child: ElevatedButton.icon(
                                        onPressed: _openEditScreen,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(18.r),
                                          ),
                                        ),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          color: Colors.white,
                                          size: 20.sp,
                                        ),
                                        label: Text(
                                          'Chỉnh sửa hợp đồng',
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
            if (_isSubmittingExtension) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }
}

class _ContractImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  const _ContractImageViewer({
    required this.imageUrls,
    required this.initialIndex,
  });

  @override
  State<_ContractImageViewer> createState() => _ContractImageViewerState();
}

class _ContractImageViewerState extends State<_ContractImageViewer> {
  late PageController _pageController;
  late int _currentIndex;
  bool _showUi = true;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.imageUrls.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleUi() {
    setState(() {
      _showUi = !_showUi;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.imageUrls.length;

    return GestureDetector(
      onTap: _toggleUi,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.imageUrls.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (context, index) {
                final url = widget.imageUrls[index];
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 40.sp,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_showUi) ...[
              SafeArea(
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
              Positioned(
                bottom: 30.h,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / $total',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}