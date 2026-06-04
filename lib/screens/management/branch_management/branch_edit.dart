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
import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/branch_services.dart';
import 'package:image_picker/image_picker.dart';

class BranchConstants {
  static const int maxImageSize = 1080;
  static const int imageQuality = 85;
  static const double maxImageSizeMB = 2.0;

  static const List<Map<String, String>> roomTypes = [
    {'value': 'trọ', 'label': 'Trọ', 'icon': 'hotel'},
    {'value': 'ktx', 'label': 'Ký túc xá', 'icon': 'apartment'},
  ];

  static const List<Map<String, String>> statusTypes = [
    {
      'value': 'đang hoạt động',
      'label': 'Đang hoạt động',
      'icon': 'check_circle',
    },
    {
      'value': 'ngừng hoạt động',
      'label': 'Ngừng hoạt động',
      'icon': 'cancel',
    },
    {
      'value': 'đang bảo trì',
      'label': 'Đang bảo trì',
      'icon': 'build_circle',
    },
  ];
}

class AdminOption {
  final String id;
  final String name;

  const AdminOption({
    required this.id,
    required this.name,
  });
}

class BranchEditScreen extends StatefulWidget {
  final DocumentSnapshot? branch;

  const BranchEditScreen({
    super.key,
    this.branch,
  });

  @override
  State<BranchEditScreen> createState() => _BranchEditScreenState();
}

class _BranchEditScreenState extends State<BranchEditScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _phoneController;

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _addressFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();

  final Map<String, dynamic> _fields = {
    'imgUrl': '',
    'roomType': 'trọ',
    'roomQuantity': 0,
    'status': 'đang hoạt động',
    'createdBy': '',
    'currentAdminId': '',
    'currentAdminName': '',
  };

  File? _pickedImage;
  bool _uploading = false;
  double _uploadProgress = 0.0;
  bool _formDirty = false;
  bool _isSaving = false;

  bool _loadingAdmins = true;
  List<AdminOption> _adminOptions = const [];

  StreamSubscription<TaskSnapshot>? _uploadSubscription;

  bool get _isEdit => widget.branch != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController();
    _addressController = TextEditingController();
    _phoneController = TextEditingController();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 420),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    if (widget.branch != null) {
      _loadBranchData();
    }

    _bindFormListeners();
    _loadCurrentUser();
    _loadAdminOptions();
    _animationController.forward();
  }

  @override
  void dispose() {
    _uploadSubscription?.cancel();

    _animationController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();

    _nameFocus.dispose();
    _addressFocus.dispose();
    _phoneFocus.dispose();

    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  void _markFormDirty() {
    if (_formDirty) return;
    _formDirty = true;
  }

  void _bindFormListeners() {
    _nameController.addListener(_markFormDirty);
    _addressController.addListener(_markFormDirty);
    _phoneController.addListener(_markFormDirty);
  }

  void _loadBranchData() {
    final data = widget.branch!.data() as Map<String, dynamic>;

    _fields['imgUrl'] = data['imgUrl'] ?? '';
    _fields['createdBy'] = data['createdBy'] ?? '';
    _fields['roomQuantity'] = data['roomQuantity'] ?? 0;
    _fields['currentAdminId'] = (data['currentAdminId'] ?? '').toString();
    _fields['currentAdminName'] = (data['currentAdminName'] ?? '').toString();

    _nameController.text = (data['name'] ?? '').toString();
    _addressController.text = (data['address'] ?? '').toString();
    _phoneController.text = (data['phone'] ?? '').toString();

    final roomType = (data['roomType'] ?? 'trọ').toString().toLowerCase().trim();
    _fields['roomType'] =
        (roomType == 'trọ' || roomType == 'tro') ? 'trọ' : 'ktx';

    final status =
        (data['status'] ?? 'đang hoạt động').toString().toLowerCase().trim();

    if (status.contains('ngừng') || status.contains('ngung')) {
      _fields['status'] = 'ngừng hoạt động';
    } else if (status.contains('bảo trì') || status.contains('bao tri')) {
      _fields['status'] = 'đang bảo trì';
    } else {
      _fields['status'] = 'đang hoạt động';
    }

    _formDirty = false;
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || !mounted) return;

      if ((_fields['createdBy'] ?? '').toString().trim().isEmpty) {
        _safeSetState(() {
          _fields['createdBy'] = user.email ?? user.uid;
        });
      }
    } catch (_) {
      _showErrorSnackBar('Không thể tải thông tin người dùng');
    }
  }

  Future<void> _loadAdminOptions() async {
    try {
      _safeSetState(() {
        _loadingAdmins = true;
      });

      final snapshot = await FirebaseFirestore.instance
          .collection('user')
          .where('isAdmin', isEqualTo: true)
          .get();

      if (!mounted) return;

      final admins = snapshot.docs
          .where((doc) {
            final data = doc.data();
            final isDisabled = data['isDisabled'] == true;
            return !isDisabled;
          })
          .map((doc) {
            final data = doc.data();

            final name = (data['fullname'] ??
                    data['fullName'] ??
                    data['name'] ??
                    data['displayName'] ??
                    doc.id)
                .toString()
                .trim();

            return AdminOption(
              id: doc.id,
              name: name.isEmpty ? doc.id : name,
            );
          })
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      _safeSetState(() {
        _adminOptions = admins;

        final currentAdminId = (_fields['currentAdminId'] ?? '').toString();
        if (currentAdminId.isNotEmpty) {
          final matched = admins.where((e) => e.id == currentAdminId);
          if (matched.isEmpty) {
            _fields['currentAdminId'] = '';
            _fields['currentAdminName'] = '';
          } else {
            _fields['currentAdminName'] = matched.first.name;
          }
        }

        _loadingAdmins = false;
      });
    } catch (_) {
      if (!mounted) return;
      _safeSetState(() {
        _loadingAdmins = false;
      });
      _showErrorSnackBar('Không thể tải danh sách admin');
    }
  }

  Future<void> _pickAndUploadImage() async {
    if (_uploading || _isSaving) return;

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: BranchConstants.maxImageSize.toDouble(),
        maxHeight: BranchConstants.maxImageSize.toDouble(),
        imageQuality: BranchConstants.imageQuality,
      );

      if (picked == null || !mounted) return;

      final file = File(picked.path);
      final fileSizeInBytes = await file.length();
      if (!mounted) return;

      final fileSizeInMB = fileSizeInBytes / (1024 * 1024);

      if (fileSizeInMB > BranchConstants.maxImageSizeMB) {
        _showErrorSnackBar(
          'Kích thước ảnh không được vượt quá ${BranchConstants.maxImageSizeMB}MB',
        );
        return;
      }

      HapticFeedback.selectionClick();

      _safeSetState(() {
        _pickedImage = file;
        _uploading = true;
        _uploadProgress = 0.0;
      });

      final compressedFile = await _compressImage(file);
      if (!mounted) return;

      final uploadFile = compressedFile ?? file;

      final storageRef = FirebaseStorage.instance.ref().child(
            'branch_avatars/${DateTime.now().millisecondsSinceEpoch}_${picked.name}',
          );

      final uploadTask = storageRef.putFile(uploadFile);

      await _uploadSubscription?.cancel();
      _uploadSubscription = uploadTask.snapshotEvents.listen((snapshot) {
        if (!mounted) return;
        final totalBytes = snapshot.totalBytes;
        if (totalBytes <= 0) return;

        _safeSetState(() {
          _uploadProgress = snapshot.bytesTransferred / totalBytes;
        });
      });

      final snapshot = await uploadTask;
      if (!mounted) return;

      final downloadUrl = await snapshot.ref.getDownloadURL();
      if (!mounted) return;

      _safeSetState(() {
        _fields['imgUrl'] = downloadUrl;
        _uploading = false;
        _uploadProgress = 1.0;
        _formDirty = true;
      });

      HapticFeedback.mediumImpact();
      _showSuccessSnackBar('Tải ảnh thành công');
    } on FirebaseException catch (e) {
      _handleFirebaseError(e, 'upload ảnh');
    } on SocketException {
      _showErrorSnackBar('Không có kết nối mạng');
    } catch (e) {
      _showErrorSnackBar('Lỗi tải ảnh: $e');
    } finally {
      if (!mounted) return;
      _safeSetState(() {
        _uploading = false;
      });
    }
  }

  Future<File?> _compressImage(File file) async {
    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        '${file.parent.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
        quality: BranchConstants.imageQuality,
        minWidth: BranchConstants.maxImageSize,
        minHeight: BranchConstants.maxImageSize,
      );

      return result != null ? File(result.path) : null;
    } catch (_) {
      return null;
    }
  }

  void _onAdminChanged(String? adminId) {
    if (adminId == null) return;

    AdminOption? selected;
    try {
      selected = _adminOptions.firstWhere((item) => item.id == adminId);
    } catch (_) {
      selected = null;
    }

    _safeSetState(() {
      _fields['currentAdminId'] = adminId;
      _fields['currentAdminName'] = selected?.name ?? '';
      _formDirty = true;
    });
  }

  Future<void> _saveBranch() async {
    if (_uploading || _isSaving) return;

    FocusScope.of(context).unfocus();

    final currentState = _formKey.currentState;
    if (currentState == null) return;

    if (!currentState.validate()) {
      _showErrorSnackBar('Vui lòng kiểm tra lại thông tin');
      return;
    }

    if ((_fields['currentAdminId'] ?? '').toString().trim().isEmpty) {
      _showErrorSnackBar('Vui lòng chọn admin phụ trách chi nhánh');
      return;
    }

    currentState.save();

    _safeSetState(() {
      _isSaving = true;
    });

    HapticFeedback.mediumImpact();

    final branchService = BranchService();

    try {
      final branchData = {
        'imgUrl': _fields['imgUrl'],
        'name': _nameController.text.trim(),
        'address': _addressController.text.trim(),
        'roomType': _fields['roomType'],
        'roomQuantity': _fields['roomQuantity'],
        'status': _fields['status'],
        'phone': _phoneController.text.trim(),
        'createdBy': _fields['createdBy'],
        'currentAdminId': _fields['currentAdminId'],
        'currentAdminName': _fields['currentAdminName'],
      };

      final String result;

      if (widget.branch == null) {
        result = await branchService.createBranch(
          imgUrl: branchData['imgUrl'],
          name: branchData['name'],
          address: branchData['address'],
          roomType: branchData['roomType'],
          roomQuantity: branchData['roomQuantity'],
          status: branchData['status'],
          phone: branchData['phone'],
          createdBy: branchData['createdBy'],
          currentAdminId: branchData['currentAdminId'],
          currentAdminName: branchData['currentAdminName'],
        );
      } else {
        result = await branchService.updateBranch(widget.branch!.id, branchData);
      }

      if (!mounted) return;

      final isSuccess = result.toLowerCase().contains('thành công');

      if (!isSuccess) {
        _showErrorSnackBar(result);
        return;
      }

      _showSuccessSnackBar(
        widget.branch == null
            ? 'Tạo chi nhánh thành công!'
            : 'Cập nhật thành công!',
      );

      _formDirty = false;

      await Future.delayed(const Duration(milliseconds: 280));
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseException catch (e) {
      _handleFirebaseError(e, widget.branch == null ? 'tạo' : 'cập nhật');
    } on SocketException {
      _showErrorSnackBar('Không có kết nối mạng');
    } catch (e) {
      _showErrorSnackBar('Lỗi: $e');
    } finally {
      if (!mounted) return;
      _safeSetState(() {
        _isSaving = false;
      });
    }
  }

  void _handleFirebaseError(FirebaseException e, String action) {
    String message;

    switch (e.code) {
      case 'permission-denied':
        message = 'Bạn không có quyền $action chi nhánh này';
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

  void _showSuccessSnackBar(String message) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.white,
                  size: 16.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          margin: EdgeInsets.all(16.w),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 16.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          margin: EdgeInsets.all(16.w),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  Future<bool> _onWillPop() async {
    if (!_formDirty && !_isSaving && !_uploading) return true;
    if (!mounted) return false;

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: !_isSaving,
      barrierLabel: 'confirm_exit_edit_branch',
      barrierColor: Colors.black.withOpacity(0.62),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      transitionBuilder: (context, animation, _, __) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );

        return FadeTransition(
          opacity: curved,
          child: Transform.scale(
            scale: Tween<double>(begin: 0.95, end: 1).evaluate(curved),
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: context.isDesktop
                      ? 440.w
                      : context.isTablet
                          ? 410.w
                          : double.infinity,
                  margin: EdgeInsets.symmetric(horizontal: 20.w),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(28.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.18),
                        blurRadius: 24.r,
                        offset: Offset(0, 12.h),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.all(22.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 70.w,
                        height: 70.w,
                        decoration: BoxDecoration(
                          color: AppColors.warning.withOpacity(0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.warning,
                          size: 30.sp,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Xác nhận thoát',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        _isSaving
                            ? 'Dữ liệu đang được lưu. Bạn nên đợi quá trình hoàn tất.'
                            : _uploading
                                ? 'Ảnh đang được tải lên. Bạn có chắc muốn thoát?'
                                : 'Bạn có thay đổi chưa được lưu. Bạn có chắc muốn thoát?',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 20.h),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48.h,
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context, false),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999.r),
                                  ),
                                ),
                                child: Text(
                                  'Ở lại',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: SizedBox(
                              height: 48.h,
                              child: ElevatedButton(
                                onPressed: _isSaving
                                    ? null
                                    : () => Navigator.pop(context, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.error,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999.r),
                                  ),
                                ),
                                child: Text(
                                  'Thoát',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final showDesktopLayout = context.isDesktop || context.isTablet;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: AppColors.primaryBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.pageGradient,
          ),
          child: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    _buildHeader(context),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => FocusScope.of(context).unfocus(),
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: SlideTransition(
                            position: _slideAnimation,
                            child: Form(
                              key: _formKey,
                              child: ListView(
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: EdgeInsets.fromLTRB(
                                  context.horizontalPadding.w,
                                  14.h,
                                  context.horizontalPadding.w,
                                  120.h,
                                ),
                                children: [
                                  if (showDesktopLayout)
                                    _buildDesktopLayout()
                                  else
                                    _buildMobileLayout(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isSaving) _buildSaveLoadingOverlay(),
            ],
          ),
        ),
        bottomNavigationBar: _buildStickyBottomBar(),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(
        context.horizontalPadding.w,
        10.h,
        context.horizontalPadding.w,
        0,
      ),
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
          _buildCircleShadowButton(
            icon: Icons.arrow_back_rounded,
            onTap: () async {
              HapticFeedback.lightImpact();
              final shouldPop = await _onWillPop();
              if (!mounted || !shouldPop) return;
              Navigator.pop(context);
            },
            backgroundColor: Colors.white,
            iconColor: AppColors.textPrimary,
            size: 46,
          ),
          SizedBox(width: 12.w),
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
              _isEdit ? Icons.edit_rounded : Icons.add_business_rounded,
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
                  _isEdit ? 'Chỉnh sửa chi nhánh' : 'Tạo chi nhánh mới',
                  style: TextStyle(
                    fontSize: 16.5.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  _isEdit
                      ? 'Cập nhật dữ liệu và người phụ trách'
                      : 'Thêm cơ sở mới vào hệ thống quản lý',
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
          if (_uploading)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999.r),
              ),
              child: Text(
                'Đang tải ảnh',
                style: TextStyle(
                  fontSize: 10.5.sp,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _ManagementImagePicker(
          imageUrl: (_fields['imgUrl'] ?? '').toString(),
          pickedImage: _pickedImage,
          uploading: _uploading,
          uploadProgress: _uploadProgress,
          onPickImage: _pickAndUploadImage,
        ),
        SizedBox(height: 14.h),
        _buildFormCard(),
      ],
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: _ManagementImagePicker(
            imageUrl: (_fields['imgUrl'] ?? '').toString(),
            pickedImage: _pickedImage,
            uploading: _uploading,
            uploadProgress: _uploadProgress,
            onPickImage: _pickAndUploadImage,
          ),
        ),
        SizedBox(width: 16.w),
        Expanded(
          flex: 6,
          child: _buildFormCard(),
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    final compactTwoColumns = context.isTablet || context.isDesktop;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(26.r),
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
        children: [
          _buildSectionTitle(
            icon: Icons.info_outline_rounded,
            title: 'Thông tin chi nhánh',
            subtitle: 'Nhập dữ liệu chính để đồng bộ toàn hệ thống',
          ),
          SizedBox(height: 16.h),
          _ManagementTextField(
            controller: _nameController,
            label: 'Tên chi nhánh',
            icon: Icons.business_rounded,
            focusNode: _nameFocus,
            nextFocus: _addressFocus,
            validator: (val) {
              final value = val?.trim() ?? '';
              if (value.isEmpty) {
                return 'Tên chi nhánh không được để trống';
              }
              if (value.length < 3) {
                return 'Tên chi nhánh phải có ít nhất 3 ký tự';
              }
              if (value.length > 30) {
                return 'Tên chi nhánh tối đa 30 ký tự';
              }
              return null;
            },
          ),
          SizedBox(height: 12.h),
          _ManagementTextField(
            controller: _addressController,
            label: 'Địa chỉ',
            icon: Icons.location_on_rounded,
            maxLines: 2,
            focusNode: _addressFocus,
            nextFocus: _phoneFocus,
            validator: (val) {
              final value = val?.trim() ?? '';
              if (value.isEmpty) {
                return 'Địa chỉ không được để trống';
              }
              return null;
            },
          ),
          SizedBox(height: 12.h),
          _ManagementTextField(
            controller: _phoneController,
            label: 'Số điện thoại',
            icon: Icons.phone_rounded,
            keyboardType: TextInputType.phone,
            focusNode: _phoneFocus,
            textInputAction: TextInputAction.done,
            validator: (val) {
              final digits = (val ?? '').replaceAll(RegExp(r'\s+'), '');
              if (digits.isEmpty) {
                return 'Số điện thoại không được để trống';
              }
              if (!RegExp(r'^\d{10}$').hasMatch(digits)) {
                return 'Số điện thoại phải gồm đúng 10 chữ số';
              }
              return null;
            },
          ),
          SizedBox(height: 12.h),
          if (compactTwoColumns)
            Row(
              children: [
                Expanded(
                  child: _ManagementDropdown(
                    label: 'Loại phòng',
                    value: (_fields['roomType'] ?? 'trọ').toString(),
                    icon: Icons.hotel_rounded,
                    items: BranchConstants.roomTypes,
                    onChanged: (val) {
                      _safeSetState(() {
                        _fields['roomType'] = val;
                        _formDirty = true;
                      });
                    },
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: _ManagementDropdown(
                    label: 'Trạng thái',
                    value: (_fields['status'] ?? 'đang hoạt động').toString(),
                    icon: Icons.tune_rounded,
                    items: BranchConstants.statusTypes,
                    onChanged: (val) {
                      _safeSetState(() {
                        _fields['status'] = val;
                        _formDirty = true;
                      });
                    },
                  ),
                ),
              ],
            )
          else ...[
            _ManagementDropdown(
              label: 'Loại phòng',
              value: (_fields['roomType'] ?? 'trọ').toString(),
              icon: Icons.hotel_rounded,
              items: BranchConstants.roomTypes,
              onChanged: (val) {
                _safeSetState(() {
                  _fields['roomType'] = val;
                  _formDirty = true;
                });
              },
            ),
            SizedBox(height: 12.h),
            _ManagementDropdown(
              label: 'Trạng thái',
              value: (_fields['status'] ?? 'đang hoạt động').toString(),
              icon: Icons.tune_rounded,
              items: BranchConstants.statusTypes,
              onChanged: (val) {
                _safeSetState(() {
                  _fields['status'] = val;
                  _formDirty = true;
                });
              },
            ),
          ],
          SizedBox(height: 12.h),
          _ManagementAdminDropdown(
            label: 'Admin phụ trách chi nhánh',
            icon: Icons.admin_panel_settings_rounded,
            isLoading: _loadingAdmins,
            value: (_fields['currentAdminId'] ?? '').toString().isEmpty
                ? null
                : (_fields['currentAdminId'] ?? '').toString(),
            items: _adminOptions,
            onChanged: _onAdminChanged,
            onReload: _loadAdminOptions,
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Vui lòng chọn admin phụ trách';
              }
              return null;
            },
          ),
          SizedBox(height: 12.h),
          _ManagementCreatedByWidget(
            createdBy: (_fields['createdBy'] ?? '').toString(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          width: 44.w,
          height: 44.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.12),
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 20.sp,
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5.sp,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStickyBottomBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 14.h),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.98),
          border: const Border(
            top: BorderSide(color: AppColors.border),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: _ManagementSubmitButton(
                isEdit: _isEdit,
                isLoading: _isSaving,
                onPressed: _saveBranch,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveLoadingOverlay() {
    return AnimatedOpacity(
      opacity: _isSaving ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: IgnorePointer(
        ignoring: !_isSaving,
        child: Container(
          color: Colors.black.withOpacity(0.42),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.96, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) {
                return Transform.scale(scale: scale, child: child);
              },
              child: Container(
                width: 228.w,
                padding: EdgeInsets.all(22.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.16),
                      blurRadius: 28,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 62.w,
                      height: 62.w,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.10),
                        shape: BoxShape.circle,
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 34.w,
                            height: 34.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.8.w,
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.primary,
                              ),
                            ),
                          ),
                          Icon(
                            _isEdit
                                ? Icons.save_rounded
                                : Icons.add_business_rounded,
                            size: 18.sp,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      _isEdit ? 'Đang lưu thay đổi' : 'Đang tạo chi nhánh',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Vui lòng chờ trong giây lát để hệ thống xử lý dữ liệu.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                      textAlign: TextAlign.center,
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

  Widget _buildCircleShadowButton({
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
            child: Icon(
              icon,
              size: 20.sp,
              color: iconColor,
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
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(26.r),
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
        children: [
          Row(
            children: [
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.image_outlined,
                  color: AppColors.primary,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ảnh đại diện chi nhánh',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Ảnh rõ ràng sẽ giúp nhận diện cơ sở tốt hơn',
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
          SizedBox(height: 16.h),
          Stack(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                width: double.infinity,
                height: context.isDesktop ? 280.h : 220.h,
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(22.r),
                  border: Border.all(
                    color: hasImage
                        ? AppColors.primary.withOpacity(0.18)
                        : AppColors.border,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22.r),
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: AppColors.secondaryBg,
                            child: Center(
                              child: SizedBox(
                                width: 28.w,
                                height: 28.w,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4.w,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) =>
                              _buildEmptyState(),
                        )
                      : pickedImage != null
                          ? Image.file(
                              pickedImage!,
                              fit: BoxFit.cover,
                            )
                          : _buildEmptyState(),
                ),
              ),
              if (uploading)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.52),
                      borderRadius: BorderRadius.circular(22.r),
                    ),
                    child: Center(
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20.w,
                          vertical: 18.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.12),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 54.w,
                              height: 54.w,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: 54.w,
                                    height: 54.w,
                                    child: CircularProgressIndicator(
                                      value: uploadProgress.clamp(0.0, 1.0),
                                      strokeWidth: 4.5.w,
                                      color: Colors.white,
                                      backgroundColor:
                                          Colors.white.withOpacity(0.18),
                                    ),
                                  ),
                                  Text(
                                    '${(uploadProgress * 100).toInt()}%',
                                    style: TextStyle(
                                      fontSize: 11.5.sp,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Text(
                              'Đang tải ảnh lên',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 16.h),
          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: ElevatedButton(
              onPressed: uploading ? null : onPickImage,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    uploading ? AppColors.secondaryBg : AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999.r),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    uploading
                        ? Icons.hourglass_top_rounded
                        : Icons.add_photo_alternate_rounded,
                    size: 18.sp,
                    color: uploading ? AppColors.textSecondary : Colors.white,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    uploading ? 'Đang tải ảnh...' : 'Chọn ảnh đại diện',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                      color:
                          uploading ? AppColors.textSecondary : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      color: AppColors.secondaryBg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apartment_rounded,
              size: 52.sp,
              color: AppColors.primary.withOpacity(0.42),
            ),
            SizedBox(height: 8.h),
            Text(
              'Chưa có ảnh đại diện',
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagementTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  final TextInputType keyboardType;
  final FocusNode? focusNode;
  final FocusNode? nextFocus;
  final TextInputAction textInputAction;
  final String? Function(String?)? validator;

  const _ManagementTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.focusNode,
    this.nextFocus,
    this.textInputAction = TextInputAction.next,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      focusNode: focusNode,
      textInputAction: textInputAction,
      onFieldSubmitted: (_) {
        if (nextFocus != null) {
          FocusScope.of(context).requestFocus(nextFocus);
        } else {
          FocusScope.of(context).unfocus();
        }
      },
      style: TextStyle(
        fontSize: 13.5.sp,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: AppColors.primary,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w700,
        ),
        prefixIcon: Container(
          margin: EdgeInsets.all(10.r),
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.10),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 18.sp,
          ),
        ),
        filled: true,
        fillColor: AppColors.secondaryBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: BorderSide(
            color: AppColors.primary,
            width: 1.5.w,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: BorderSide(
            color: AppColors.error,
            width: 1.3.w,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: BorderSide(
            color: AppColors.error,
            width: 1.5.w,
          ),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 17.h,
        ),
        errorStyle: TextStyle(
          fontSize: 11.5.sp,
          color: AppColors.error,
        ),
      ),
      validator: validator,
    );
  }
}

class _ManagementDropdown extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final List<Map<String, String>> items;
  final ValueChanged<String> onChanged;

  const _ManagementDropdown({
    required this.label,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      dropdownColor: Colors.white,
      isExpanded: true,
      style: TextStyle(
        fontSize: 13.5.sp,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: AppColors.primary,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w700,
        ),
        prefixIcon: Container(
          margin: EdgeInsets.all(10.r),
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.10),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 18.sp,
          ),
        ),
        filled: true,
        fillColor: AppColors.secondaryBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20.r),
          borderSide: BorderSide(
            color: AppColors.primary,
            width: 1.5.w,
          ),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 17.h,
        ),
      ),
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: AppColors.textSecondary,
        size: 22.sp,
      ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item['value'],
          child: Text(item['label'] ?? ''),
        );
      }).toList(),
      onChanged: (val) {
        if (val == null) return;
        onChanged(val);
      },
    );
  }
}

class _ManagementAdminDropdown extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isLoading;
  final String? value;
  final List<AdminOption> items;
  final ValueChanged<String?> onChanged;
  final VoidCallback onReload;
  final String? Function(String?)? validator;

  const _ManagementAdminDropdown({
    required this.label,
    required this.icon,
    required this.isLoading,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.onReload,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    AdminOption? selectedAdmin;

    if (value != null && value!.trim().isNotEmpty) {
      try {
        selectedAdmin = items.firstWhere((e) => e.id == value);
      } catch (_) {
        selectedAdmin = null;
      }
    }

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: AppColors.primary,
                  size: 18.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: isLoading ? null : onReload,
                    child: Center(
                      child: isLoading
                          ? SizedBox(
                              width: 16.w,
                              height: 16.w,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.1.w,
                                color: AppColors.primary,
                              ),
                            )
                          : Icon(
                              Icons.refresh_rounded,
                              color: AppColors.primary,
                              size: 18.sp,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          DropdownButtonFormField<String>(
            value: value,
            dropdownColor: Colors.white,
            isExpanded: true,
            itemHeight: 56.h,
            decoration: InputDecoration(
              hintText: isLoading
                  ? 'Đang tải danh sách admin...'
                  : items.isEmpty
                      ? 'Không có admin khả dụng'
                      : 'Chọn admin phụ trách',
              hintStyle: TextStyle(
                color: AppColors.textTertiary,
                fontSize: 13.sp,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18.r),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18.r),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18.r),
                borderSide: BorderSide(
                  color: AppColors.primary,
                  width: 1.5.w,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18.r),
                borderSide: BorderSide(
                  color: AppColors.error,
                  width: 1.3.w,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18.r),
                borderSide: BorderSide(
                  color: AppColors.error,
                  width: 1.5.w,
                ),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 16.h,
              ),
              errorStyle: TextStyle(
                fontSize: 11.5.sp,
                color: AppColors.error,
              ),
            ),
            style: TextStyle(
              fontSize: 13.5.sp,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
              size: 22.sp,
            ),
            selectedItemBuilder: (context) {
              return items.map((admin) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    admin.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }).toList();
            },
            items: items.map((admin) {
              return DropdownMenuItem<String>(
                value: admin.id,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    admin.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            }).toList(),
            onChanged: items.isEmpty || isLoading ? null : onChanged,
            validator: validator,
          ),
          if (selectedAdmin != null) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28.w,
                    height: 28.w,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 15.sp,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'Đã chọn: ${selectedAdmin.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ManagementCreatedByWidget extends StatelessWidget {
  final String createdBy;

  const _ManagementCreatedByWidget({
    required this.createdBy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(22.r),
      ),
      child: Row(
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_rounded,
              color: AppColors.primary,
              size: 18.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Người tạo',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  createdBy.isEmpty ? 'Đang tải...' : createdBy,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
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

class _ManagementSubmitButton extends StatelessWidget {
  final bool isEdit;
  final bool isLoading;
  final VoidCallback onPressed;

  const _ManagementSubmitButton({
    required this.isEdit,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54.h,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.45),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999.r),
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: isLoading
              ? Row(
                  key: const ValueKey('loading'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4.w,
                        valueColor: const AlwaysStoppedAnimation(
                          Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Text(
                      'ĐANG XỬ LÝ...',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                )
              : Row(
                  key: const ValueKey('idle'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isEdit
                          ? Icons.check_circle_rounded
                          : Icons.add_business_rounded,
                      color: Colors.white,
                      size: 19.sp,
                    ),
                    SizedBox(width: 10.w),
                    Flexible(
                      child: Text(
                        isEdit
                            ? 'CẬP NHẬT CHI NHÁNH'
                            : 'TẠO CHI NHÁNH MỚI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}