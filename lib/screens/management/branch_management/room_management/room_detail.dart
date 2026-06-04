import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/room_services.dart';
import 'package:homestay/screens/management/branch_management/room_management/room_edit.dart';
import 'package:share_plus/share_plus.dart';
import 'package:homestay/screens/management/branch_management/room_management/bed_management/bed_management.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';

const Color _maleColor = Color(0xFF3498DB);
const Color _femaleColor = Color(0xFFE91E63);
const Color _mixedColor = Color(0xFF9B59B6);

class RoomDetailScreen extends StatefulWidget {
  final DocumentSnapshot room;
  final String roomId;
  final String branchId;

  const RoomDetailScreen({
    super.key,
    required this.room,
    required this.roomId,
    required this.branchId,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  bool _showBasicInfo = true;
  bool _showRoomInfo = true;
  bool _showMetadata = true;

  bool _checkingPermission = true;
  bool _isAdmin = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Stream<DocumentSnapshot> _roomStream;

void _safeSetState(VoidCallback fn) {
  if (!mounted) return;
  setState(fn);
}

Future<void> _loadPermission() async {
  try {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _safeSetState(() {
        _checkingPermission = false;
        _isAdmin = false;
      });
      return;
    }

    final userDoc = await FirebaseFirestore.instance
        .collection('user')
        .doc(currentUser.uid)
        .get();

    bool isAdmin = false;

    if (userDoc.exists) {
      final data = userDoc.data() as Map<String, dynamic>;
      isAdmin = data['isAdmin'] == true;
    }

    _safeSetState(() {
      _checkingPermission = false;
      _isAdmin = isAdmin;
    });
  } catch (_) {
    _safeSetState(() {
      _checkingPermission = false;
      _isAdmin = false;
    });
  }
}

  @override
  void initState() {
    super.initState();
    _loadPermission();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();

    _roomStream = FirebaseFirestore.instance
        .collection('rooms')
        .doc(widget.roomId)
        .snapshots();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Color _getGenderColor(String? g) {
    if (g == 'Nam') return _maleColor;
    if (g == 'Nữ') return _femaleColor;
    if (g == 'Hỗn hợp') return _mixedColor;
    return AppColors.inactive;
  }

  IconData _getGenderIcon(String? g) {
    if (g == 'Nam') return Icons.male;
    if (g == 'Nữ') return Icons.female;
    if (g == 'Hỗn hợp') return Icons.people_alt_outlined;
    return Icons.wc;
  }

  String _getGenderLabel(String? g) {
    if (g == 'Nam') return 'Phòng Nam';
    if (g == 'Nữ') return 'Phòng Nữ';
    if (g == 'Hỗn hợp') return 'Phòng Hỗn hợp';
    return 'Không rõ';
  }

  void _copyToClipboard(String? text, String fieldName) {
    if (text == null || text.isEmpty) {
      _showSnackBar('Không có dữ liệu để sao chép', isError: true);
      return;
    }
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    _showSnackBar('✓ Đã sao chép $fieldName');
  }

  void _copyRoomInfo(Map<String, dynamic> data, int availableBeds, int totalBeds) {
    final text = '🚪 ${data['name'] ?? 'N/A'}\n'
        '🏢 Tầng ${data['floor'] ?? 'N/A'}\n'
        '🛏️ $totalBeds giường ($availableBeds trống)\n'
        '🏠 ${data['roomType'] ?? 'N/A'}\n'
        '🚻 ${data['genderType'] ?? 'N/A'}\n'
        '👤 ${data['createdBy'] ?? 'N/A'}';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    _showSnackBar('✓ Đã sao chép toàn bộ thông tin');
  }

  void _shareRoomInfo(Map<String, dynamic> data, int availableBeds, int totalBeds) {
    final text = '🚪 Thông tin phòng\n'
        'Tên: ${data['name'] ?? 'N/A'}\n'
        'Tầng: ${data['floor'] ?? 'N/A'}\n'
        'Số giường: $totalBeds ($availableBeds trống)\n'
        'Loại phòng: ${data['roomType'] ?? 'N/A'}\n'
        'Loại giới tính: ${data['genderType'] ?? 'N/A'}\n'
        'Người tạo: ${data['createdBy'] ?? 'N/A'}';
    Share.share(text, subject: 'Thông tin phòng - ${data['name']}');
    HapticFeedback.mediumImpact();
  }

  void _showDeleteDialog(Map<String, dynamic> data) {
    if (!_isAdmin) return;
    bool deleteConfirmed = false;

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: anim,
        child: Transform.scale(
          scale: Curves.easeOutBack.transform(anim.value),
          child: child,
        ),
      ),
      pageBuilder: (ctx, _, __) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28.r),
              boxShadow: [
                BoxShadow(
                  color: AppColors.error.withOpacity(0.18),
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.06),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 60.w,
                        height: 60.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.error.withOpacity(0.12),
                        ),
                        child: Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 30.sp),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'XÁC NHẬN XÓA',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(20.w),
                  child: Column(
                    children: [
                      Text(
                        'Bạn có chắc chắn muốn xóa phòng này không?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Container(
                        padding: EdgeInsets.all(14.w),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: AppColors.error.withOpacity(0.25)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(8.w),
                              decoration: BoxDecoration(
                                color: AppColors.error.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: Icon(Icons.meeting_room, color: AppColors.error, size: 18.sp),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PHÒNG',
                                    style: TextStyle(
                                      fontSize: 10.sp,
                                      color: AppColors.textTertiary,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    data['name'] ?? '',
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.error,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(color: AppColors.warning.withOpacity(0.25)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: AppColors.warning, size: 17.sp),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                'Hành động này không thể hoàn tác!',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AppColors.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.secondaryBg,
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(
                            color: deleteConfirmed
                                ? AppColors.error.withOpacity(0.4)
                                : AppColors.border,
                          ),
                        ),
                        child: CheckboxListTile(
                          title: Text(
                            'Tôi hiểu và muốn xóa phòng này',
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          value: deleteConfirmed,
                          onChanged: (v) {
                            setDialogState(() => deleteConfirmed = v ?? false);
                            HapticFeedback.selectionClick();
                          },
                          activeColor: AppColors.error,
                          checkColor: Colors.white,
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(ctx);
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                          ),
                          child: Text(
                            'Hủy',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: deleteConfirmed
                              ? () {
                                  Navigator.pop(ctx);
                                  _deleteRoom();
                                  HapticFeedback.heavyImpact();
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.error,
                            disabledBackgroundColor: AppColors.inactive,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                          ),
                          child: Text(
                            'Xóa',
                            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteRoom() async {
    setState(() => _isLoading = true);
    try {
      final result = await RoomService().deleteRoom(widget.room.id);
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar(result, isError: !result.contains('thành công'));
      if (result.contains('thành công')) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('Lỗi: $e', isError: true);
    }
  }

  Future<void> navigateToEdit() async {
    if (!_isAdmin) return;

    HapticFeedback.selectionClick();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomEditScreen(
          room: widget.room,
          branchId: widget.branchId,
        ),
      ),
    );

    if (result == true && mounted) {
      _showSnackBar('Đã cập nhật thông tin phòng');
    }
  }
  Future<void> _navigateToBedManagement() async {
    HapticFeedback.selectionClick();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BedManagementScreen(roomId: widget.roomId, branchId: widget.branchId),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Không rõ';
    try {
      if (timestamp is Timestamp) {
        final d = timestamp.toDate();
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
    } catch (_) {}
    return 'Không rõ';
  }

  Widget _buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    Color backgroundColor = Colors.white,
    Color? iconColor,
    double size = 42,
  }) {
    final ic = iconColor ?? AppColors.textPrimary;
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(child: Icon(icon, size: 20.sp, color: ic)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _roomStream,
      builder: (context, roomSnapshot) {
        if (roomSnapshot.connectionState == ConnectionState.waiting && !roomSnapshot.hasData) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 16.h),
                  Text(
                    'Đang tải dữ liệu...',
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (roomSnapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.primaryBg,
            body: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72.w,
                      height: 72.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.error.withOpacity(0.10),
                      ),
                      child: Icon(Icons.error_outline_rounded, size: 32.sp, color: AppColors.error),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Có lỗi xảy ra',
                      style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      '${roomSnapshot.error}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.sp, color: AppColors.textSecondary),
                    ),
                    SizedBox(height: 20.h),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999.r)),
                      ),
                      icon: const Icon(Icons.arrow_back),
                      label: Text('Quay lại', style: TextStyle(fontSize: 13.sp, color: AppColors.textPrimary)),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final data = roomSnapshot.hasData && roomSnapshot.data!.exists
            ? roomSnapshot.data!.data() as Map<String, dynamic>
            : widget.room.data() as Map<String, dynamic>;

        return Scaffold(
          backgroundColor: AppColors.primaryBg,
          body: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('beds')
                .where('roomId', isEqualTo: widget.roomId)
                .snapshots(),
            builder: (context, bedSnapshot) {
              int totalBeds = 0;
              int availableBeds = 0;
              int rentedBeds = 0;

              if (bedSnapshot.hasData) {
                final beds = bedSnapshot.data!.docs;
                totalBeds = beds.length;
                availableBeds = beds.where((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return (d['status'] ?? 'Trống') == 'Trống';
                }).length;
                rentedBeds = beds.where((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return (d['status'] ?? 'Trống') == 'Đã thuê';
                }).length;
              }

              return Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(gradient: AppColors.pageGradient),
                    child: CustomScrollView(
                      slivers: [
                        _buildSliverAppBar(data, availableBeds, totalBeds),
                        SliverToBoxAdapter(
                          child: FadeTransition(
                            opacity: _fadeAnimation,
                            child: Column(
                              children: [
                                _buildHeaderSection(data, availableBeds, totalBeds),
                                SizedBox(height: 8.h),
                                _buildAvailabilityCard(availableBeds, totalBeds, rentedBeds),
                                SizedBox(height: 8.h),
                                _buildExpandableSection(
                                  title: 'Thông tin cơ bản',
                                  icon: Icons.info_outline_rounded,
                                  iconColor: AppColors.primary,
                                  isExpanded: _showBasicInfo,
                                  onToggle: () => setState(() => _showBasicInfo = !_showBasicInfo),
                                  children: [
                                    _buildDetailRow(
                                      Icons.stairs_rounded, 'Tầng',
                                      'Tầng ${data['floor'] ?? ''}', AppColors.info,
                                      onLongPress: () => _copyToClipboard(data['floor']?.toString(), 'tầng'),
                                    ),
                                    SizedBox(height: 10.h),
                                    _buildDetailRow(
                                      data['roomType'] == 'Phòng máy lạnh' ? Icons.ac_unit : Icons.air,
                                      'Loại phòng', data['roomType'] ?? 'Không rõ', AppColors.warning,
                                      onLongPress: () => _copyToClipboard(data['roomType']?.toString(), 'loại phòng'),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8.h),
                                _buildExpandableSection(
                                  title: 'Thông tin phòng',
                                  icon: Icons.meeting_room_outlined,
                                  iconColor: _getGenderColor(data['genderType']),
                                  isExpanded: _showRoomInfo,
                                  onToggle: () => setState(() => _showRoomInfo = !_showRoomInfo),
                                  children: [
                                    _buildDetailRow(
                                      _getGenderIcon(data['genderType']),
                                      'Loại giới tính', _getGenderLabel(data['genderType']),
                                      _getGenderColor(data['genderType']),
                                      onLongPress: () => _copyToClipboard(data['genderType']?.toString(), 'loại giới tính'),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8.h),
                                _buildExpandableSection(
                                  title: 'Thông tin khác',
                                  icon: Icons.manage_accounts_rounded,
                                  iconColor: AppColors.textSecondary,
                                  isExpanded: _showMetadata,
                                  onToggle: () => setState(() => _showMetadata = !_showMetadata),
                                  children: [
                                    _buildDetailRow(
                                      Icons.person_rounded, 'Người tạo',
                                      data['createdBy'] ?? 'Không rõ', AppColors.textSecondary,
                                    ),
                                    if (data['createdAt'] != null) ...[
                                      SizedBox(height: 10.h),
                                      _buildDetailRow(
                                        Icons.calendar_today_rounded, 'Ngày tạo',
                                        _formatDate(data['createdAt']), AppColors.info,
                                      ),
                                    ],
                                  ],
                                ),
                                SizedBox(height: 120.h),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isLoading)
                    Container(
                      color: Colors.black54,
                      child: Center(
                        child: Container(
                          padding: EdgeInsets.all(32.w),
                          margin: EdgeInsets.symmetric(horizontal: 40.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24.r),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.15),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 56.w,
                                height: 56.w,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.primary.withOpacity(0.12),
                                ),
                                child: Center(
                                  child: SizedBox(
                                    width: 28.w,
                                    height: 28.w,
                                    child: const CircularProgressIndicator(
                                      color: AppColors.primary,
                                      strokeWidth: 3,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 16.h),
                              Text(
                                'Đang xử lý...',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                'Vui lòng chờ trong giây lát',
                                style: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          floatingActionButton: buildFABStack(data),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }

  Widget _buildSliverAppBar(Map<String, dynamic> data, int availableBeds, int totalBeds) {
    final imageUrl = (data['imgUrl'] ?? '').toString();
    final genderColor = _getGenderColor(data['genderType']);

    return SliverAppBar(
      expandedHeight: 260.h,
      pinned: true,
      backgroundColor: AppColors.primaryBg,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: Padding(
        padding: EdgeInsets.all(8.w),
        child: _buildCircleShadowButton(
          icon: Icons.arrow_back_rounded,
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.pop(context);
          },
        ),
      ),
      actions: [
        Padding(
          padding: EdgeInsets.all(8.w),
          child: _buildCircleShadowButton(
            icon: Icons.share_rounded,
            onTap: () => _shareRoomInfo(data, availableBeds, totalBeds),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: 8.w, top: 8.w, bottom: 8.w),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, size: 20.sp, color: AppColors.textPrimary),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
                side: const BorderSide(color: AppColors.border),
              ),
              onSelected: (value) {
                if (value == 'copy') _copyRoomInfo(data, availableBeds, totalBeds);
                if (value == 'refresh') _showSnackBar('✓ Đã làm mới dữ liệu');
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'copy',
                  child: Row(
                    children: [
                      Icon(Icons.copy_rounded, size: 18.sp, color: AppColors.primary),
                      SizedBox(width: 10.w),
                      Text('Sao chép thông tin',
                          style: TextStyle(fontSize: 13.sp, color: AppColors.textPrimary)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'refresh',
                  child: Row(
                    children: [
                      Icon(Icons.refresh_rounded, size: 18.sp, color: AppColors.info),
                      SizedBox(width: 10.w),
                      Text('Làm mới',
                          style: TextStyle(fontSize: 13.sp, color: AppColors.textPrimary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            imageUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: AppColors.secondaryBg,
                      child: const Center(
                        child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
                      ),
                    ),
                    errorWidget: (_, __, ___) => _buildFallbackImage(),
                  )
                : _buildFallbackImage(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.22),
                    Colors.black.withOpacity(0.52),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 16.h,
              right: 14.w,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildImageBadge(
                    icon: data['roomType'] == 'Phòng máy lạnh' ? Icons.ac_unit : Icons.air,
                    label: data['roomType'] ?? 'Không rõ',
                    color: data['roomType'] == 'Phòng máy lạnh'
                        ? const Color(0xFF3498DB)
                        : const Color(0xFFF39C12),
                  ),
                  SizedBox(width: 8.w),
                  _buildImageBadge(
                    icon: _getGenderIcon(data['genderType']),
                    label: data['genderType'] ?? 'Không rõ',
                    color: genderColor,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackImage() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.secondary.withOpacity(0.12),
            AppColors.tertiaryBg,
            AppColors.elevatedCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 68.w,
          height: 68.w,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.85),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.meeting_room_rounded, size: 32.sp, color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _buildImageBadge({required IconData icon, required String label, required Color color}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999.r),
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.28), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: Colors.white),
          SizedBox(width: 5.w),
          Text(label, style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w700, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildHeaderSection(Map<String, dynamic> data, int availableBeds, int totalBeds) {
    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (availableBeds == 0 && totalBeds > 0) {
      statusColor = AppColors.error;
      statusIcon = Icons.block_rounded;
      statusText = 'Đã đầy';
    } else if (availableBeds == totalBeds) {
      statusColor = AppColors.success;
      statusIcon = Icons.check_circle_rounded;
      statusText = 'Còn trống';
    } else {
      statusColor = AppColors.warning;
      statusIcon = Icons.hotel_rounded;
      statusText = 'Còn $availableBeds/$totalBeds giường';
    }

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data['name'] ?? 'Không có tên',
            style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildBadge(icon: statusIcon, label: statusText, color: statusColor),
              _buildBadge(
                icon: _getGenderIcon(data['genderType']),
                label: data['genderType'] ?? 'Không rõ',
                color: _getGenderColor(data['genderType']),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({required IconData icon, required String label, required Color color}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 6.w),
          Text(label, style: TextStyle(fontSize: 12.sp, color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildAvailabilityCard(int availableBeds, int totalBeds, int rentedBeds) {
    final pct = totalBeds > 0 ? availableBeds / totalBeds : 0.0;
    final progressColor = pct > 0.5 ? AppColors.success : pct > 0 ? AppColors.warning : AppColors.error;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TÌNH TRẠNG GIƯỜNG',
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textTertiary,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                '$availableBeds/$totalBeds trống',
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: progressColor),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(999.r),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8.h,
              backgroundColor: AppColors.secondaryBg,
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(child: _buildBedStatCard(Icons.king_bed_rounded, 'Tổng', '$totalBeds', AppColors.primary)),
              SizedBox(width: 10.w),
              Expanded(child: _buildBedStatCard(Icons.door_front_door_outlined, 'Trống', '$availableBeds', AppColors.success)),
              SizedBox(width: 10.w),
              Expanded(child: _buildBedStatCard(Icons.hotel_rounded, 'Đã thuê', '$rentedBeds', AppColors.error)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBedStatCard(IconData icon, String label, String value, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: color.withOpacity(0.20)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20.sp),
          SizedBox(height: 6.h),
          Text(value, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: color)),
          SizedBox(height: 2.h),
          Text(label, style: TextStyle(fontSize: 10.sp, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildExpandableSection({
    required String title,
    required IconData icon,
    required Color iconColor,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: isExpanded
                ? BorderRadius.vertical(top: Radius.circular(24.r))
                : BorderRadius.circular(24.r),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Container(
                    width: 38.w,
                    height: 38.w,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: iconColor.withOpacity(0.12)),
                    child: Icon(icon, size: 18.sp, color: iconColor),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                    size: 22.sp,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(height: 1, color: AppColors.divider, indent: 16.w, endIndent: 16.w),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(children: children),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value,
    Color color, {
    VoidCallback? onLongPress,
  }) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36.w,
              height: 36.w,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.12)),
              child: Icon(icon, size: 17.sp, color: color),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    value,
                    style: TextStyle(fontSize: 13.sp, color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (onLongPress != null)
              Icon(Icons.touch_app_rounded, size: 14.sp, color: color.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  Widget buildFABStack(Map<String, dynamic> data) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!_checkingPermission && _isAdmin) ...[
          FloatingActionButton(
            heroTag: 'deleteroomdetail',
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: () {
              HapticFeedback.mediumImpact();
              _showDeleteDialog(data);
            },
            child: Icon(Icons.delete_outline_rounded, size: 24.sp),
          ),
          SizedBox(height: 12.h),
          FloatingActionButton(
            heroTag: 'editroomdetail',
            backgroundColor: AppColors.warning,
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: navigateToEdit,
            child: Icon(Icons.edit_outlined, size: 24.sp),
          ),
          SizedBox(height: 12.h),
        ],
        FloatingActionButton(
          heroTag: 'bedsroomdetail',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: _navigateToBedManagement,
          child: Icon(Icons.king_bed_rounded, size: 24.sp),
        ),
      ],
    );
  }
}
