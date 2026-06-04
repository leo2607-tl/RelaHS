import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/room_services.dart';
import 'package:image_picker/image_picker.dart';

const Color _maleColor = Color(0xFF3498DB);
const Color _femaleColor = Color(0xFFE91E63);
const Color _mixedColor = Color(0xFF9B59B6);
const Color _fanRoomColor = Color(0xFFF39C12);
const Color _acRoomColor = Color(0xFF3498DB);

class RoomConstants {
  static const int maxImageSize = 1080;
  static const int imageQuality = 85;
  static const double maxImageSizeMB = 2.0;
}

class RoomEditScreen extends StatefulWidget {
  final DocumentSnapshot? room;
  final String branchId;

  const RoomEditScreen({
    super.key,
    this.room,
    required this.branchId,
  });

  @override
  State<RoomEditScreen> createState() => _RoomEditScreenState();
}

class _RoomEditScreenState extends State<RoomEditScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  late final TextEditingController _nameController;
  late final TextEditingController _createdByController;
  final FocusNode _nameFocusNode = FocusNode();

  String _floor = 'trệt';
  String _roomType = 'Phòng quạt';
  String _genderType = 'Nam';

  int _bedQuantity = 0;
  int _availableBeds = 0;
  String _imgUrl = '';

  File? _pickedImage;
  bool _uploading = false;
  double _uploadProgress = 0.0;

  bool _saving = false;
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  bool _formModified = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initializeAnimations();
    _loadData();
  }

  void _initializeControllers() {
    _nameController = TextEditingController();
    _createdByController = TextEditingController();
    _nameController.addListener(_onFormModified);
    _createdByController.addListener(_onFormModified);
  }

  void _initializeAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(parent: _animationController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic));
    _animationController.forward();
  }

  void _onFormModified() {
    if (!_formModified && mounted) setState(() => _formModified = true);
  }

  Future<void> _loadData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) _createdByController.text = user.email ?? user.uid;

      if (widget.room != null) {
        final data = widget.room!.data() as Map<String, dynamic>;
        _nameController.text = data['name'] ?? '';
        _floor = data['floor'] ?? 'trệt';
        _roomType = data['roomType'] ?? 'Phòng quạt';
        _genderType = data['genderType'] ?? 'Nam';
        _bedQuantity = data['bedQuantity'] ?? 0;
        _availableBeds = data['availableBeds'] ?? 0;
        _createdByController.text = data['createdBy'] ?? _createdByController.text;
        _imgUrl = data['imgUrl'] ?? '';
      }

      if (mounted) setState(() { _isLoading = false; _formModified = false; });
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; _hasError = true; _errorMessage = 'Lỗi tải dữ liệu: $e'; });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _createdByController.dispose();
    _nameFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: RoomConstants.maxImageSize.toDouble(),
        maxHeight: RoomConstants.maxImageSize.toDouble(),
        imageQuality: RoomConstants.imageQuality,
      );
      if (picked == null) return;

      final file = File(picked.path);
      final sizeMB = await file.length() / (1024 * 1024);
      if (sizeMB > RoomConstants.maxImageSizeMB) {
        _showErrorSnackBar('Kích thước ảnh không được vượt quá ${RoomConstants.maxImageSizeMB}MB');
        return;
      }

      setState(() { _pickedImage = file; _uploading = true; _uploadProgress = 0.0; });

      final compressed = await _compressImage(file);
      final storageRef = FirebaseStorage.instance.ref().child(
        'room_avatars/${DateTime.now().millisecondsSinceEpoch}_${picked.name}',
      );
      final uploadTask = storageRef.putFile(compressed ?? file);

      uploadTask.snapshotEvents.listen((snapshot) {
        if (!mounted) return;
        setState(() {
          _uploadProgress = snapshot.totalBytes == 0
              ? 0
              : snapshot.bytesTransferred / snapshot.totalBytes;
        });
      });

      final snap = await uploadTask;
      final url = await snap.ref.getDownloadURL();

      if (mounted) {
        setState(() { _imgUrl = url; _uploading = false; _formModified = true; });
        _showSuccessSnackBar('Tải ảnh thành công');
      }
    } on FirebaseException catch (e) {
      _handleFirebaseError(e, 'upload ảnh');
    } on SocketException {
      _showErrorSnackBar('Không có kết nối mạng');
    } catch (e) {
      _showErrorSnackBar('Lỗi tải ảnh: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<File?> _compressImage(File file) async {
    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        '${file.parent.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
        quality: RoomConstants.imageQuality,
        minWidth: RoomConstants.maxImageSize,
        minHeight: RoomConstants.maxImageSize,
      );
      return result != null ? File(result.path) : null;
    } catch (_) {
      return null;
    }
  }

  void _handleFirebaseError(FirebaseException e, String action) {
    String message;
    switch (e.code) {
      case 'permission-denied':
        message = 'Bạn không có quyền $action';
        break;
      case 'unavailable':
        message = 'Dịch vụ tạm thời không khả dụng';
        break;
      case 'deadline-exceeded':
        message = 'Thời gian xử lý quá lâu';
        break;
      default:
        message = 'Lỗi $action: ${e.message ?? e.code}';
    }
    _showErrorSnackBar(message);
  }

  Future<bool> _onWillPop() async {
    if (!_formModified) return true;

    final result = await showGeneralDialog<bool>(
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
      pageBuilder: (ctx, _, __) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 28, offset: const Offset(0, 14)),
            ],
          ),
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.warning.withOpacity(0.12),
                ),
                child: Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 28.sp),
              ),
              SizedBox(height: 16.h),
              Text(
                'Xác nhận thoát',
                style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              SizedBox(height: 10.h),
              Text(
                'Bạn có thay đổi chưa được lưu. Bạn có chắc muốn thoát?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.sp, color: AppColors.textSecondary, height: 1.5),
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text(
                        'Ở lại',
                        style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text('Thoát', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    return result ?? false;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Vui lòng nhập tên phòng';
    if (value.trim().length < 2) return 'Tên phòng phải có ít nhất 2 ký tự';
    if (value.trim().length > 50) return 'Tên phòng không được quá 50 ký tự';
    return null;
  }

  Color _getGenderAccentColor(String g) {
    if (g == 'Nam') return _maleColor;
    if (g == 'Nữ') return _femaleColor;
    if (g == 'Hỗn hợp') return _mixedColor;
    return AppColors.primary;
  }

  IconData _getGenderIcon(String g) {
    if (g == 'Nam') return Icons.male;
    if (g == 'Nữ') return Icons.female;
    if (g == 'Hỗn hợp') return Icons.people_alt_outlined;
    return Icons.wc;
  }

  Future<void> _saveRoom() async {
    FocusScope.of(context).unfocus();
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);

    if (_formKey.currentState == null) {
      _showErrorSnackBar('Lỗi form không hợp lệ');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
      _showErrorSnackBar('Vui lòng kiểm tra lại thông tin');
      return;
    }

    _formKey.currentState!.save();
    setState(() => _saving = true);

    try {
      final roomService = RoomService();
      String result;

      if (widget.room == null) {
        result = await roomService.createRoom(
          branchId: widget.branchId,
          name: _nameController.text.trim(),
          floor: _floor,
          roomType: _roomType,
          genderType: _genderType,
          imgUrl: _imgUrl,
          bedQuantity: _bedQuantity,
          availableBeds: _availableBeds,
          createdBy: _createdByController.text.trim(),
        );
      } else {
        result = await roomService.updateRoom(widget.room!.id, {
          'name': _nameController.text.trim(),
          'floor': _floor,
          'roomType': _roomType,
          'genderType': _genderType,
          'imgUrl': _imgUrl,
          'bedQuantity': _bedQuantity,
          'availableBeds': _availableBeds,
        });
      }

      if (!mounted) return;
      setState(() => _saving = false);

      if (result.contains('thành công')) {
        _showSuccessSnackBar(result);
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted) Navigator.pop(context, true);
      } else {
        _showErrorSnackBar(result);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showErrorSnackBar('Lỗi: ${e.toString()}');
    }
  }

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.all(16.w),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
              child: const Icon(Icons.error_outline_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.all(16.w),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  List<Map<String, String>> _getFloorItems() {
    return List.generate(11, (i) {
      final floor = i == 0 ? 'trệt' : i.toString();
      return {'value': floor, 'label': floor == 'trệt' ? 'Trệt' : 'Tầng $floor'};
    });
  }

  Widget _buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    Color backgroundColor = Colors.white,
    Color? iconColor,
    double size = 46,
  }) {
    final ic = iconColor ?? AppColors.textPrimary;
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: backgroundColor.withOpacity(backgroundColor == Colors.white ? 0.10 : 0.22),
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
          child: Center(child: Icon(icon, size: 20.sp, color: ic)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.room != null;

    if (_isLoading) return _buildLoadingScreen();
    if (_hasError) return _buildErrorScreen();

    return WillPopScope(
      onWillPop: _onWillPop,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.primaryBg,
          body: Container(
            decoration: const BoxDecoration(gradient: AppColors.pageGradient),
            child: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      _buildHeader(context, isEdit),
                      Expanded(
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: SlideTransition(
                            position: _slideAnimation,
                            child: Form(
                              key: _formKey,
                              autovalidateMode: _autovalidateMode,
                              child: ListView(
                                controller: _scrollController,
                                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
                                children: [
                                  _ManagementImagePicker(
                                    imageUrl: _imgUrl,
                                    pickedImage: _pickedImage,
                                    uploading: _uploading,
                                    uploadProgress: _uploadProgress,
                                    onPickImage: _pickAndUploadImage,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _nameController,
                                    label: 'Tên phòng',
                                    icon: Icons.meeting_room_rounded,
                                    focusNode: _nameFocusNode,
                                    hint: 'Ví dụ: P101, Phòng A1',
                                    maxLength: 50,
                                    validator: _validateName,
                                    textInputAction: TextInputAction.done,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementDropdown(
                                    label: 'Tầng',
                                    value: _floor,
                                    icon: Icons.stairs_rounded,
                                    items: _getFloorItems(),
                                    onChanged: (val) => setState(() { _floor = val; _formModified = true; }),
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementDropdown(
                                    label: 'Loại phòng',
                                    value: _roomType,
                                    icon: _roomType == 'Phòng máy lạnh' ? Icons.ac_unit : Icons.air,
                                    items: const [
                                      {'value': 'Phòng quạt', 'label': 'Phòng quạt'},
                                      {'value': 'Phòng máy lạnh', 'label': 'Phòng máy lạnh'},
                                    ],
                                    onChanged: (val) => setState(() { _roomType = val; _formModified = true; }),
                                    accentColor: _roomType == 'Phòng máy lạnh' ? _acRoomColor : _fanRoomColor,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementDropdown(
                                    label: 'Phòng dành cho',
                                    value: _genderType,
                                    icon: _getGenderIcon(_genderType),
                                    items: const [
                                      {'value': 'Nam', 'label': 'Phòng Nam'},
                                      {'value': 'Nữ', 'label': 'Phòng Nữ'},
                                      {'value': 'Hỗn hợp', 'label': 'Hỗn hợp'},
                                    ],
                                    onChanged: (val) => setState(() { _genderType = val; _formModified = true; }),
                                    accentColor: _getGenderAccentColor(_genderType),
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementBedInfoCard(
                                    bedQuantity: _bedQuantity,
                                    availableBeds: _availableBeds,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _createdByController,
                                    label: 'Người tạo',
                                    icon: Icons.person_rounded,
                                    enabled: false,
                                  ),
                                  SizedBox(height: 100.h),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      _buildStickyBottomBar(isEdit),
                    ],
                  ),
                  if (_saving) _buildLoadingOverlay(isEdit),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isEdit) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 22, offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          _buildCircleShadowButton(
            icon: Icons.arrow_back_rounded,
            onTap: () {
              if (_formModified) {
                _onWillPop().then((should) { if (should && mounted) Navigator.pop(context); });
              } else {
                Navigator.pop(context);
              }
            },
          ),
          SizedBox(width: 12.w),
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.12),
            ),
            child: Icon(
              isEdit ? Icons.edit_rounded : Icons.add_rounded,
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
                  isEdit ? 'Chỉnh sửa phòng' : 'Tạo phòng mới',
                  style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                SizedBox(height: 4.h),
                Text(
                  isEdit ? 'Cập nhật thông tin phòng' : 'Thêm phòng mới vào chi nhánh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5.sp, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar(bool isEdit) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16, offset: const Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52.h,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _saveRoom,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.inactive,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
            ),
            icon: _saving
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                : Icon(isEdit ? Icons.check_circle_rounded : Icons.add_rounded, size: 22.sp),
            label: Text(
              _saving
                  ? (isEdit ? 'Đang cập nhật...' : 'Đang tạo...')
                  : (isEdit ? 'Cập nhật phòng' : 'Tạo phòng mới'),
              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay(bool isEdit) {
    return Container(
      color: Colors.black54,
      child: Center(
        child: Container(
          padding: EdgeInsets.all(32.w),
          margin: EdgeInsets.symmetric(horizontal: 40.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(color: AppColors.primary.withOpacity(0.15), blurRadius: 32, offset: const Offset(0, 12)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withOpacity(0.12)),
                child: Center(
                  child: SizedBox(
                    width: 28.w,
                    height: 28.w,
                    child: const CircularProgressIndicator(color: AppColors.primary, strokeWidth: 3),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                isEdit ? 'Đang cập nhật...' : 'Đang tạo phòng...',
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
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
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 20.h),
              Text(
                'Đang tải dữ liệu...',
                style: TextStyle(fontSize: 15.sp, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72.w,
                  height: 72.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.error.withOpacity(0.10),
                    border: Border.all(color: AppColors.error.withOpacity(0.25), width: 2),
                  ),
                  child: Icon(Icons.error_outline_rounded, size: 32.sp, color: AppColors.error),
                ),
                SizedBox(height: 20.h),
                Text(
                  'Có lỗi xảy ra',
                  style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                SizedBox(height: 10.h),
                Text(
                  _errorMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: AppColors.textSecondary, height: 1.45),
                ),
                SizedBox(height: 24.h),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() { _isLoading = true; _hasError = false; });
                    _loadData();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                    padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 14.h),
                  ),
                  icon: Icon(Icons.refresh_rounded, size: 20.sp),
                  label: Text('Thử lại', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ManagementImagePicker extends StatelessWidget {
  final String imageUrl;
  final File? pickedImage;
  final bool uploading;
  final double uploadProgress;
  final VoidCallback onPickImage;

  const _ManagementImagePicker({
    required this.imageUrl,
    required this.pickedImage,
    required this.uploading,
    required this.uploadProgress,
    required this.onPickImage,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl.isNotEmpty || pickedImage != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: SizedBox(
          height: 180.h,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: AppColors.secondaryBg),
                  errorWidget: (_, __, ___) => _buildPlaceholder(),
                )
              else if (pickedImage != null)
                Image.file(pickedImage!, fit: BoxFit.cover)
              else
                _buildPlaceholder(),
              if (uploading)
                Container(
                  color: Colors.black54,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 56.w,
                        height: 56.w,
                        child: CircularProgressIndicator(
                          value: uploadProgress,
                          color: AppColors.primary,
                          backgroundColor: AppColors.border,
                          strokeWidth: 4,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        '${(uploadProgress * 100).toInt()}%',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              Positioned(
                right: 12.w,
                bottom: 12.h,
                child: GestureDetector(
                  onTap: uploading ? null : onPickImage,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
                    decoration: BoxDecoration(
                      color: uploading ? Colors.grey.shade500 : AppColors.primary,
                      borderRadius: BorderRadius.circular(999.r),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.30),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          uploading ? Icons.hourglass_empty : Icons.add_photo_alternate_rounded,
                          color: Colors.white,
                          size: 16.sp,
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          uploading ? 'Đang tải...' : (hasImage ? 'Đổi ảnh' : 'Chọn ảnh'),
                          style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.secondary.withOpacity(0.10), AppColors.tertiaryBg],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 54.w,
            height: 54.w,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.85)),
            child: Icon(Icons.add_photo_alternate_rounded, size: 26.sp, color: AppColors.primary),
          ),
          SizedBox(height: 10.h),
          Text(
            'Chưa có ảnh đại diện',
            style: TextStyle(fontSize: 12.sp, color: AppColors.textTertiary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ManagementTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final FocusNode? focusNode;
  final FocusNode? nextFocus;
  final String? hint;
  final String? suffix;
  final int maxLines;
  final int? maxLength;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final bool enabled;

  const _ManagementTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.focusNode,
    this.nextFocus,
    this.hint,
    this.suffix,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        maxLines: maxLines,
        maxLength: maxLength,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        inputFormatters: inputFormatters,
        enabled: enabled,
        onFieldSubmitted: (_) {
          if (nextFocus != null) {
            FocusScope.of(context).requestFocus(nextFocus);
          } else {
            FocusScope.of(context).unfocus();
          }
        },
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: enabled ? AppColors.textPrimary : AppColors.textSecondary,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13.sp, fontWeight: FontWeight.w500),
          floatingLabelStyle: TextStyle(color: AppColors.primary, fontSize: 13.sp, fontWeight: FontWeight.w600),
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.textTertiary, fontSize: 13.sp),
          suffixText: suffix,
          suffixStyle: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.sp),
          prefixIcon: Container(
            margin: EdgeInsets.all(10.w),
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withOpacity(0.12)),
            child: Icon(icon, color: AppColors.primary, size: 18.sp),
          ),
          counterText: '',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18.r), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18.r), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: const BorderSide(color: AppColors.error, width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: const BorderSide(color: AppColors.error, width: 2),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          contentPadding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 14.w),
          errorStyle: TextStyle(fontSize: 11.sp, height: 1.2, color: AppColors.error),
          filled: !enabled,
          fillColor: AppColors.secondaryBg,
        ),
        validator: validator,
      ),
    );
  }
}

class _ManagementDropdown extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final List<Map<String, String>> items;
  final ValueChanged<String> onChanged;
  final Color? accentColor;

  const _ManagementDropdown({
    required this.label,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.primary;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        dropdownColor: Colors.white,
        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13.sp, fontWeight: FontWeight.w500),
          floatingLabelStyle: TextStyle(color: accent, fontSize: 13.sp, fontWeight: FontWeight.w600),
          prefixIcon: Container(
            margin: EdgeInsets.all(10.w),
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withOpacity(0.12)),
            child: Icon(icon, color: accent, size: 18.sp),
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18.r), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18.r), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: BorderSide(color: accent, width: 2),
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 16.h),
          filled: false,
        ),
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: accent, size: 24.sp),
        items: items.map((item) => DropdownMenuItem<String>(
          value: item['value'],
          child: Text(item['label']!, style: TextStyle(fontSize: 14.sp), maxLines: 1, overflow: TextOverflow.ellipsis),
        )).toList(),
        onChanged: (val) { if (val != null) onChanged(val); },
      ),
    );
  }
}

class _ManagementBedInfoCard extends StatelessWidget {
  final int bedQuantity;
  final int availableBeds;

  const _ManagementBedInfoCard({
    required this.bedQuantity,
    required this.availableBeds,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.info.withOpacity(0.12)),
                child: Icon(Icons.info_outline_rounded, color: AppColors.info, size: 16.sp),
              ),
              SizedBox(width: 10.w),
              Text(
                'THÔNG TIN GIƯỜNG',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(child: _buildBedCard(Icons.king_bed_rounded, 'Tổng số giường', bedQuantity.toString(), AppColors.primary)),
              SizedBox(width: 12.w),
              Expanded(child: _buildBedCard(Icons.door_front_door_outlined, 'Giường trống', availableBeds.toString(), AppColors.success)),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: AppColors.warning.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: AppColors.warning.withOpacity(0.20)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.warning, size: 14.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Số giường được quản lý tự động qua mục Quản lý giường.',
                    style: TextStyle(fontSize: 11.sp, color: AppColors.warning, fontWeight: FontWeight.w500, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBedCard(IconData icon, String label, String value, Color color) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: color.withOpacity(0.20)),
      ),
      child: Column(
        children: [
          Container(
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.14)),
            child: Icon(icon, color: color, size: 17.sp),
          ),
          SizedBox(height: 8.h),
          Text(value, style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800, color: color)),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(fontSize: 10.sp, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
