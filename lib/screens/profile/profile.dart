import 'dart:io';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/auth/login_screen.dart';
import 'package:homestay/services/user_services.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  final _db = FirebaseFirestore.instance;
  final _picker = ImagePicker();

  bool _isEditing = false;
  bool _isSaving = false;
  bool _isUploadingAvatar = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cccdCtrl = TextEditingController();
  final _provinceCtrl = TextEditingController();
  final _birthCtrl = TextEditingController();

  String _branchName = '';
  String _roomName = '';
  String _bedCode = '';
  String _cachedBranchId = '';
  String _cachedRoomId = '';
  String _cachedBedId = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _cccdCtrl.dispose();
    _provinceCtrl.dispose();
    _birthCtrl.dispose();
    super.dispose();
  }

  void _enterEdit(Map data) {
    _nameCtrl.text = data['name'] ?? '';
    _phoneCtrl.text = data['phone'] ?? '';
    _addressCtrl.text = data['address'] ?? '';
    _cccdCtrl.text = data['cccd'] ?? '';
    _provinceCtrl.text = data['province'] ?? '';
    _birthCtrl.text = data['birthDate'] ?? '';
    setState(() => _isEditing = true);
  }

  void _cancelEdit() => setState(() => _isEditing = false);

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _snack('Họ và tên không được để trống');
      return;
    }

    setState(() => _isSaving = true);

    final result = await UserServices().updateUser(
      uid: _uid,
      data: {
        'name': name,
        'name_lowcase': name.toLowerCase(),
        'phone': _phoneCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'cccd': _cccdCtrl.text.trim(),
        'province': _provinceCtrl.text.trim(),
        'birthDate': _birthCtrl.text.trim(),
        'updateAt': FieldValue.serverTimestamp(),
      },
    );

    if (!mounted) return;

    setState(() {
      _isSaving = false;
      if (!result.startsWith('Lỗi')) _isEditing = false;
    });

    _snack(result);
  }

  Future<void> _pickAvatar() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _isUploadingAvatar = true);
    try {
      final ref = FirebaseStorage.instance.ref('avatars/$_uid.jpg');
      await ref.putFile(File(picked.path));
      final url = await ref.getDownloadURL();
      await UserServices().updateUser(uid: _uid, data: {'avatarUrl': url});
      if (!mounted) return;
      _snack('Đã cập nhật ảnh đại diện');
    } catch (e) {
      if (!mounted) return;
      _snack('Lỗi upload ảnh: $e');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _loadAssignmentNames(
    String branchId,
    String roomId,
    String bedId,
  ) async {
    if (branchId == _cachedBranchId &&
        roomId == _cachedRoomId &&
        bedId == _cachedBedId) {
      return;
    }

    _cachedBranchId = branchId;
    _cachedRoomId = roomId;
    _cachedBedId = bedId;

    String bn = '', rn = '', bc = '';

    await Future.wait([
      if (branchId.isNotEmpty)
        _db.collection('branches').doc(branchId).get().then((d) {
          if (d.exists) bn = (d.data()?['name'] ?? '').toString();
        }),
      if (roomId.isNotEmpty)
        _db.collection('rooms').doc(roomId).get().then((d) {
          if (d.exists) rn = (d.data()?['name'] ?? '').toString();
        }),
      if (bedId.isNotEmpty)
        _db.collection('beds').doc(bedId).get().then((d) {
          if (d.exists) bc = (d.data()?['bedCode'] ?? '').toString();
        }),
    ]);

    if (mounted) {
      setState(() {
        _branchName = bn;
        _roomName = rn;
        _bedCode = bc;
      });
    }
  }

  Future<void> _selectDate() async {
    DateTime initial = DateTime.now();
    if (_birthCtrl.text.isNotEmpty) {
      try {
        initial = DateFormat('dd/MM/yyyy').parse(_birthCtrl.text);
      } catch (_) {}
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      _birthCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22.r),
        ),
        title: Text(
          'Đăng xuất',
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Bạn có chắc muốn đăng xuất khỏi phiên làm việc hiện tại không?',
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Hủy',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE25757),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Đăng xuất',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (ok == true) {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        content: Text(
          msg,
          style: TextStyle(
            color: Colors.white,
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_uid.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('Chưa đăng nhập')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryBg,
              AppColors.secondaryBg,
              AppColors.primaryBg,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: StreamBuilder<DocumentSnapshot?>(
          stream: UserServices().getCurrentUserStream(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Text(
                    'Lỗi tải dữ liệu: ${snap.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }

            final data = (snap.data?.data() as Map?) ?? {};
            final branchId = (data['branchId'] ?? '').toString();
            final roomId = (data['roomId'] ?? '').toString();
            final bedId = (data['bedId'] ?? '').toString();

            _loadAssignmentNames(branchId, roomId, bedId);

            final avatarUrl = (data['avatarUrl'] ?? '').toString();
            final name = (data['name'] ?? 'Người dùng').toString();
            final email = (data['email'] ?? '').toString();
            final isAdmin = data['isAdmin'] == true;
            final isStaff = data['isStaff'] == true;
            final createdAt = data['createdAt'];
            final memberSince = createdAt is Timestamp
                ? DateFormat('dd/MM/yyyy').format(createdAt.toDate())
                : '—';

            return SafeArea(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 28.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildIdentityCard(
                            data: data,
                            avatarUrl: avatarUrl,
                            name: name,
                            email: email,
                            isAdmin: isAdmin,
                            isStaff: isStaff,
                          ),
                          SizedBox(height: 18.h),
                          _buildQuickStats(
                            isAdmin: isAdmin,
                            isStaff: isStaff,
                            memberSince: memberSince,
                          ),
                          SizedBox(height: 20.h),
                          _sectionLabel('Thông tin cá nhân'),
                          SizedBox(height: 10.h),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInOut,
                            child: _buildPersonalCard(data),
                          ),
                          SizedBox(height: 20.h),
                          _sectionLabel(isAdmin ? 'Chi nhánh' : 'Phân công ở trọ'),
                          SizedBox(height: 10.h),
                          isAdmin
                              ? _buildAdminBranchCard(branchId)
                              : _buildAssignmentCard(branchId, roomId, bedId),
                          SizedBox(height: 20.h),
                          _sectionLabel('Tài khoản'),
                          SizedBox(height: 10.h),
                          _buildAccountCard(
                            email,
                            isAdmin,
                            isStaff,
                            memberSince,
                          ),
                          SizedBox(height: 24.h),
                          _buildLogoutButton(),
                          SizedBox(height: 24.h),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

Widget _buildIdentityCard({
  required Map data,
  required String avatarUrl,
  required String name,
  required String email,
  required bool isAdmin,
  required bool isStaff,
}) {
  final role = isAdmin
      ? 'Admin'
      : isStaff
          ? 'Nhân viên'
          : 'Cư dân';

  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30.r),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withOpacity(0.10),
          blurRadius: 28.r,
          offset: Offset(0, 14.h),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(30.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30.r),
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.92),
                AppColors.elevatedCard.withOpacity(0.95),
                AppColors.tertiaryBg.withOpacity(0.98),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: AppColors.border),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -18.h,
                left: -16.w,
                child: _BlurOrb(
                  size: 110.w,
                  color: AppColors.secondary.withOpacity(0.18),
                ),
              ),
              Positioned(
                top: 48.h,
                right: -18.w,
                child: _BlurOrb(
                  size: 120.w,
                  color: AppColors.accentPink.withOpacity(0.16),
                ),
              ),
              Positioned(
                bottom: -20.h,
                right: 26.w,
                child: _BlurOrb(
                  size: 120.w,
                  color: AppColors.primary.withOpacity(0.15),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 18.h),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _RolePill(role: role),
                        const Spacer(),
                        if (!_isEditing)
                          _HeroActionButton(
                            icon: Icons.edit_outlined,
                            label: 'Chỉnh sửa',
                            onTap: () => _enterEdit(data),
                          )
                        else
                          Row(
                            children: [
                              _HeroTextButton(
                                label: 'Hủy',
                                onTap: _cancelEdit,
                              ),
                              SizedBox(width: 8.w),
                              _HeroPrimaryButton(
                                isLoading: _isSaving,
                                label: 'Lưu',
                                onTap: _isSaving ? null : _save,
                              ),
                            ],
                          ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    SizedBox(
                      height: 180.h,
                      child: Lottie.network(
                        'https://lottie.host/95a5364b-bde6-4fea-8a10-e8705f3be89e/cTcPHSxCSM.json',
                        fit: BoxFit.contain,
                        frameRate: FrameRate.max,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    GestureDetector(
                      onTap: _isUploadingAvatar ? null : _pickAvatar,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 102.w,
                            height: 102.w,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primary.withOpacity(0.22),
                                  AppColors.secondary.withOpacity(0.20),
                                  AppColors.accentPink.withOpacity(0.18),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(color: Colors.white, width: 3.w),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.18),
                                  blurRadius: 22.r,
                                  offset: Offset(0, 10.h),
                                ),
                                BoxShadow(
                                  color: AppColors.accentPink.withOpacity(0.10),
                                  blurRadius: 26.r,
                                  offset: Offset(0, 14.h),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(3.r),
                              child: ClipOval(
                                child: avatarUrl.isNotEmpty
                                    ? Image.network(
                                        avatarUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _defaultAvatar(name),
                                      )
                                    : _defaultAvatar(name),
                              ),
                            ),
                          ),
                          if (_isUploadingAvatar)
                            Container(
                              width: 102.w,
                              height: 102.w,
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.35),
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.6,
                                ),
                              ),
                            )
                          else
                            Positioned(
                              bottom: 2.h,
                              right: 2.w,
                              child: Container(
                                padding: EdgeInsets.all(7.r),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.border),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withOpacity(0.10),
                                      blurRadius: 12.r,
                                      offset: Offset(0, 4.h),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16.sp,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      email.isEmpty
                          ? 'Cập nhật thông tin để hồ sơ hoàn thiện hơn'
                          : email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withOpacity(0.55),
                            AppColors.primary.withOpacity(0.06),
                            AppColors.secondary.withOpacity(0.05),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isEditing
                                ? Icons.auto_fix_high_rounded
                                : Icons.workspace_premium_outlined,
                            size: 18.sp,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Text(
                              _isEditing
                                  ? 'Bạn đang ở chế độ chỉnh sửa. Hãy cập nhật thông tin chính xác và đầy đủ.'
                                  : 'Thông tin cá nhân.',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildQuickStats({
    required bool isAdmin,
    required bool isStaff,
    required String memberSince,
  }) {
    final roleText = isAdmin
        ? 'Admin'
        : isStaff
            ? 'Nhân viên'
            : 'Cư dân';

    return Row(
      children: [
        Expanded(
          child: _MiniLuxuryInfo(
            icon: Icons.workspace_premium_outlined,
            color: AppColors.primary,
            title: roleText,
            subtitle: 'Vai trò hiện tại',
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: _MiniLuxuryInfo(
            icon: Icons.calendar_month_outlined,
            color: AppColors.accentPink,
            title: memberSince,
            subtitle: 'Thành viên từ',
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: EdgeInsets.only(left: 4.w),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5.sp,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
          letterSpacing: 1.05,
        ),
      ),
    );
  }

  Widget _buildPersonalCard(Map data) {
    return _GlassCard(
      child: Column(
        children: [
          _isEditing
              ? _editableField(
                  label: 'Họ và tên',
                  controller: _nameCtrl,
                  icon: Icons.person_outline,
                  isFirst: true,
                )
              : _infoTile(
                  icon: Icons.person_outline,
                  label: 'Họ và tên',
                  value: (data['name'] ?? '—').toString(),
                  isFirst: true,
                ),
          _divider(),
          _isEditing
              ? _editableField(
                  label: 'Số điện thoại',
                  controller: _phoneCtrl,
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                )
              : _infoTile(
                  icon: Icons.phone_outlined,
                  label: 'Số điện thoại',
                  value: _orDash(data['phone']),
                ),
          _divider(),
          _isEditing
              ? _dateField()
              : _infoTile(
                  icon: Icons.cake_outlined,
                  label: 'Ngày sinh',
                  value: _orDash(data['birthDate']),
                ),
          _divider(),
          _isEditing
              ? _editableField(
                  label: 'Số CCCD / CMND',
                  controller: _cccdCtrl,
                  icon: Icons.badge_outlined,
                  keyboardType: TextInputType.number,
                )
              : _infoTile(
                  icon: Icons.badge_outlined,
                  label: 'Số CCCD / CMND',
                  value: _orDash(data['cccd']),
                ),
          _divider(),
          _isEditing
              ? _editableField(
                  label: 'Tỉnh / Thành phố',
                  controller: _provinceCtrl,
                  icon: Icons.location_city_outlined,
                )
              : _infoTile(
                  icon: Icons.location_city_outlined,
                  label: 'Tỉnh / Thành phố',
                  value: _orDash(data['province']),
                ),
          _divider(),
          _isEditing
              ? _editableField(
                  label: 'Địa chỉ',
                  controller: _addressCtrl,
                  icon: Icons.home_outlined,
                  isLast: true,
                  maxLines: 2,
                )
              : _infoTile(
                  icon: Icons.home_outlined,
                  label: 'Địa chỉ',
                  value: _orDash(data['address']),
                  isLast: true,
                ),
        ],
      ),
    );
  }

  Widget _buildAdminBranchCard(String branchId) {
    final hasBranch = branchId.isNotEmpty;

    if (!hasBranch) {
      return _GlassCard(
        child: Padding(
          padding: EdgeInsets.all(18.w),
          child: Row(
            children: [
              Container(
                width: 42.w,
                height: 42.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.apartment_outlined,
                  size: 20.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  'Hiện chưa gán chi nhánh cho tài khoản admin này.',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _GlassCard(
      child: Column(
        children: [
          _infoTile(
            icon: Icons.apartment_outlined,
            label: 'Chi nhánh',
            value: _branchName.isNotEmpty ? _branchName : 'Đang tải...',
            valueColor: AppColors.primary,
            isFirst: true,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(String branchId, String roomId, String bedId) {
    final hasAssignment =
        branchId.isNotEmpty || roomId.isNotEmpty || bedId.isNotEmpty;

    if (!hasAssignment) {
      return _GlassCard(
        child: Padding(
          padding: EdgeInsets.all(18.w),
          child: Row(
            children: [
              Container(
                width: 42.w,
                height: 42.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentPink.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.bed_outlined,
                  size: 20.sp,
                  color: AppColors.accentPink,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  'Hiện chưa có phân công phòng hoặc giường. Thông tin sẽ hiển thị ngay khi hệ thống cập nhật.',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _GlassCard(
      child: Column(
        children: [
          _infoTile(
            icon: Icons.apartment_outlined,
            label: 'Cơ sở',
            value: _branchName.isNotEmpty
                ? _branchName
                : (branchId.isNotEmpty ? 'Đang tải...' : '—'),
            valueColor: AppColors.primary,
            isFirst: true,
          ),
          _divider(),
          _infoTile(
            icon: Icons.door_front_door_outlined,
            label: 'Phòng',
            value: _roomName.isNotEmpty
                ? _roomName
                : (roomId.isNotEmpty ? 'Đang tải...' : '—'),
          ),
          _divider(),
          _infoTile(
            icon: Icons.king_bed_outlined,
            label: 'Giường',
            value: _bedCode.isNotEmpty
                ? _bedCode
                : (bedId.isNotEmpty ? 'Đang tải...' : '—'),
            valueColor: AppColors.secondary,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(
    String email,
    bool isAdmin,
    bool isStaff,
    String memberSince,
  ) {
    return _GlassCard(
      child: Column(
        children: [
          _infoTile(
            icon: Icons.email_outlined,
            label: 'Email',
            value: email.isNotEmpty ? email : '—',
            isFirst: true,
          ),
          _divider(),
          _infoTile(
            icon: Icons.verified_user_outlined,
            label: 'Vai trò',
            value: isAdmin
                ? 'Quản trị viên'
                : isStaff
                    ? 'Nhân viên'
                    : 'Cư dân',
            valueColor: AppColors.primary,
          ),
          _divider(),
          _infoTile(
            icon: Icons.calendar_today_outlined,
            label: 'Thành viên từ',
            value: memberSince,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: OutlinedButton.icon(
        onPressed: _confirmLogout,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.52),
          side: BorderSide(
            color: const Color(0xFFE25757).withOpacity(0.26),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
        ),
        icon: Icon(
          Icons.logout_rounded,
          size: 18.sp,
          color: const Color(0xFFE25757),
        ),
        label: Text(
          'Đăng xuất',
          style: TextStyle(
            fontSize: 14.sp,
            color: const Color(0xFFE25757),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(
          top: isFirst ? Radius.circular(28.r) : Radius.zero,
          bottom: isLast ? Radius.circular(28.r) : Radius.zero,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38.w,
            height: 38.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.10),
            ),
            child: Icon(
              icon,
              size: 18.sp,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: valueColor ?? AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _editableField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool isFirst = false,
    bool isLast = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      child: Row(
        crossAxisAlignment:
            maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: maxLines > 1 ? 14.h : 0),
            child: Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.10),
              ),
              child: Icon(
                icon,
                size: 18.sp,
                color: AppColors.primary,
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              maxLines: maxLines,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: label,
                labelStyle: TextStyle(
                  fontSize: 11.sp,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 14.w,
                  vertical: 13.h,
                ),
                filled: true,
                fillColor: Colors.white.withOpacity(0.70),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(
                    color: AppColors.primary,
                    width: 1.4.w,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.r),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      child: Row(
        children: [
          Container(
            width: 38.w,
            height: 38.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.10),
            ),
            child: Icon(
              Icons.cake_outlined,
              size: 18.sp,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: GestureDetector(
              onTap: _selectDate,
              child: AbsorbPointer(
                child: TextField(
                  controller: _birthCtrl,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Ngày sinh',
                    labelStyle: TextStyle(
                      fontSize: 11.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    isDense: true,
                    suffixIcon: Icon(
                      Icons.calendar_month_outlined,
                      size: 18.sp,
                      color: AppColors.primary,
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 13.h,
                    ),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.70),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.4.w,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: Divider(
          height: 1,
          thickness: 1,
          color: AppColors.border,
        ),
      );

  Widget _defaultAvatar(String name) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withOpacity(0.22),
            AppColors.secondary.withOpacity(0.20),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 34.sp,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }

  String _orDash(dynamic v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? '—' : s;
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.72),
            borderRadius: BorderRadius.circular(28.r),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.07),
                blurRadius: 24.r,
                offset: Offset(0, 10.h),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MiniLuxuryInfo extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _MiniLuxuryInfo({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.86),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.10),
            blurRadius: 20.r,
            offset: Offset(0, 10.h),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.14),
            ),
            child: Icon(
              icon,
              size: 20.sp,
              color: color,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  final String role;

  const _RolePill({required this.role});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.primary,
            size: 16.sp,
          ),
          SizedBox(width: 8.w),
          Text(
            role,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeroActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.glass,
      borderRadius: BorderRadius.circular(999.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(999.r),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16.sp, color: AppColors.primary),
              SizedBox(width: 8.w),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTextButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HeroTextButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HeroPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _HeroPrimaryButton({
    required this.label,
    required this.onTap,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999.r),
        ),
      ),
      child: isLoading
          ? SizedBox(
              width: 16.w,
              height: 16.w,
              child: const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

class _BlurOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurOrb({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
      ),
    );
  }
}