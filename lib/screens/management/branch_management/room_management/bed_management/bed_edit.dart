import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/bed_services.dart';
import 'package:image_picker/image_picker.dart';

class BedEditScreen extends StatefulWidget {
  final DocumentSnapshot? bed;
  final String roomId;
  final String branchId;

  const BedEditScreen({
    super.key,
    this.bed,
    required this.roomId,
    required this.branchId,
  });

  @override
  State<BedEditScreen> createState() => _BedEditScreenState();
}

class _BedEditScreenState extends State<BedEditScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  late final TextEditingController _nameController;
  late final TextEditingController _bedCodeController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _createdByController;

  final FocusNode _nameFocusNode = FocusNode();
  final FocusNode _bedCodeFocusNode = FocusNode();
  final FocusNode _priceFocusNode = FocusNode();
  final FocusNode _descriptionFocusNode = FocusNode();

  String _status = 'Trống';

  bool _saving = false;
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  bool _formModified = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  File? _selectedImage;
  String? _existingImageUrl;
  bool _imageChanged = false;
  bool _uploadingImage = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initializeAnimations();
    _loadData();
  }

  void _initializeControllers() {
    _nameController = TextEditingController();
    _bedCodeController = TextEditingController();
    _priceController = TextEditingController();
    _descriptionController = TextEditingController();
    _createdByController = TextEditingController();

    _nameController.addListener(_onFormModified);
    _bedCodeController.addListener(_onFormModified);
    _priceController.addListener(_onFormModified);
    _descriptionController.addListener(_onFormModified);
  }

  void _initializeAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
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

  void _onFormModified() {
    if (!_formModified && mounted) {
      setState(() => _formModified = true);
    }
  }

  Future<void> _loadData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _createdByController.text = user.email ?? user.uid;
      }

      if (widget.bed != null) {
        final data = widget.bed!.data() as Map;
        _nameController.text = data['name'] ?? '';
        _bedCodeController.text = data['bedCode'] ?? '';

        final priceInVND = data['price'] ?? 0.0;
        _priceController.text = ((priceInVND as num).toDouble() / 1000).toString();

        _status = data['status'] ?? 'Trống';
        _descriptionController.text = data['description'] ?? '';
        _createdByController.text =
            data['createdBy'] ?? _createdByController.text;
        _existingImageUrl = data['imgUrl'];
      } else {
        _priceController.text = '1500';
        _status = 'Trống';
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
          _formModified = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = 'Lỗi tải dữ liệu: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _bedCodeController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _createdByController.dispose();
    _nameFocusNode.dispose();
    _bedCodeFocusNode.dispose();
    _priceFocusNode.dispose();
    _descriptionFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          _imageChanged = true;
          _formModified = true;
        });

        if (mounted) Navigator.of(context).pop();
        _showSuccessSnackBar('Đã chọn ảnh giường');
      }
    } catch (e) {
      _showErrorSnackBar('Lỗi chọn ảnh: $e');
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            border: Border.all(color: AppColors.border),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 16.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Chọn nguồn ảnh',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  _ImageSourceTile(
                    icon: Icons.camera_alt_rounded,
                    title: 'Máy ảnh',
                    subtitle: 'Chụp ảnh mới',
                    color: AppColors.info,
                    onTap: () => _pickImage(ImageSource.camera),
                  ),
                  SizedBox(height: 12.h),
                  _ImageSourceTile(
                    icon: Icons.photo_library_rounded,
                    title: 'Thư viện',
                    subtitle: 'Chọn ảnh từ thư viện',
                    color: AppColors.success,
                    onTap: () => _pickImage(ImageSource.gallery),
                  ),
                  if (_selectedImage != null ||
                      (_existingImageUrl != null &&
                          _existingImageUrl!.isNotEmpty)) ...[
                    SizedBox(height: 12.h),
                    _ImageSourceTile(
                      icon: Icons.delete_outline_rounded,
                      title: 'Xóa ảnh',
                      subtitle: 'Xóa ảnh hiện tại',
                      color: AppColors.error,
                      onTap: () {
                        setState(() {
                          _selectedImage = null;
                          _existingImageUrl = null;
                          _imageChanged = true;
                          _formModified = true;
                        });
                        Navigator.of(context).pop();
                        _showSuccessSnackBar('Đã xóa ảnh');
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<String?> _uploadImage() async {
    if (_selectedImage == null) return _existingImageUrl;

    try {
      setState(() => _uploadingImage = true);

      final fileName =
          'beds/${widget.branchId}/${widget.roomId}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(fileName);

      if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(_existingImageUrl!).delete();
        } catch (_) {}
      }

      final uploadTask = ref.putFile(_selectedImage!);
      final taskSnapshot = await uploadTask;
      final downloadUrl = await taskSnapshot.ref.getDownloadURL();

      if (mounted) {
        setState(() => _uploadingImage = false);
      }

      return downloadUrl;
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingImage = false);
      }
      _showErrorSnackBar('Lỗi upload ảnh: $e');
      return null;
    }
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
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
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
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                  size: 28.sp,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Xác nhận thoát',
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 10.h),
              Text(
                'Bạn có thay đổi chưa được lưu. Bạn có chắc muốn thoát?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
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
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text(
                        'Thoát',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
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
    );

    return result ?? false;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập tên giường';
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return 'Tên giường phải có ít nhất 2 ký tự';
    }
    if (trimmed.length > 50) {
      return 'Tên giường không được quá 50 ký tự';
    }
    return null;
  }

  String? _validateBedCode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập mã giường';
    }
    if (value.trim().length < 2) {
      return 'Mã giường phải có ít nhất 2 ký tự';
    }
    if (value.trim().length > 20) {
      return 'Mã giường không được quá 20 ký tự';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập giá';
    }

    final trimmed = value.trim();
    if (!RegExp(r'^\d+\.?\d*$').hasMatch(trimmed)) {
      return 'Giá phải là số hợp lệ';
    }

    final price = double.tryParse(trimmed);
    if (price == null) {
      return 'Giá không hợp lệ';
    }
    if (price <= 0) {
      return 'Giá phải lớn hơn 0';
    }
    if (price > 100000) {
      return 'Giá không được quá 100,000 nghìn VNĐ';
    }
    return null;
  }

  Future<void> _saveBed() async {
    FocusScope.of(context).unfocus();
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;

    setState(() {
      _autovalidateMode = AutovalidateMode.onUserInteraction;
    });

    if (_formKey.currentState == null) {
      _showErrorSnackBar('Lỗi form không hợp lệ');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      _showErrorSnackBar('Vui lòng kiểm tra lại thông tin');
      return;
    }

    _formKey.currentState!.save();

    setState(() => _saving = true);

    try {
      String? imageUrl = _existingImageUrl;

      if (_imageChanged) {
        if (_selectedImage != null) {
          imageUrl = await _uploadImage();
          if (imageUrl == null) {
            if (mounted) setState(() => _saving = false);
            return;
          }
        } else {
          if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
            try {
              await FirebaseStorage.instance
                  .refFromURL(_existingImageUrl!)
                  .delete();
            } catch (_) {}
          }
          imageUrl = null;
        }
      }

      final bedService = BedService();
      String result;

      if (widget.bed == null) {
        result = await bedService.createBed(
          roomId: widget.roomId,
          branchId: widget.branchId,
          name: _nameController.text.trim(),
          bedCode: _bedCodeController.text.trim(),
          price: double.parse(_priceController.text.trim()) * 1000,
          imgUrl: imageUrl ?? '',
          status: 'Trống',
          description: _descriptionController.text.trim(),
          createdBy: _createdByController.text.trim(),
        );
      } else {
        final bedData = {
          'name': _nameController.text.trim(),
          'bedCode': _bedCodeController.text.trim(),
          'price': double.parse(_priceController.text.trim()) * 1000,
          'imgUrl': imageUrl ?? '',
          'description': _descriptionController.text.trim(),
        };

        result = await bedService.updateBed(
          bedId: widget.bed!.id,
          bedData: bedData,
        );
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
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showErrorSnackBar('Lỗi định dạng dữ liệu: ${e.message}');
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
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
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
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        margin: EdgeInsets.all(16.w),
        duration: const Duration(seconds: 4),
      ),
    );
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
            color: backgroundColor.withOpacity(
              backgroundColor == Colors.white ? 0.10 : 0.22,
            ),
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
    final isEdit = widget.bed != null;

    if (_isLoading) return _buildLoadingScreen();
    if (_hasError) return _buildErrorScreen();

    return WillPopScope(
      onWillPop: _onWillPop,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.primaryBg,
          body: Container(
            decoration: const BoxDecoration(
              gradient: AppColors.pageGradient,
            ),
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
                                padding: EdgeInsets.fromLTRB(
                                  16.w,
                                  16.h,
                                  16.w,
                                  0,
                                ),
                                children: [
                                  _ManagementImagePicker(
                                    imageUrl: _existingImageUrl ?? '',
                                    pickedImage: _selectedImage,
                                    uploading: _uploadingImage,
                                    onPickImage: _showImageSourceDialog,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _nameController,
                                    label: 'Tên giường',
                                    icon: Icons.king_bed_rounded,
                                    focusNode: _nameFocusNode,
                                    nextFocus: _bedCodeFocusNode,
                                    hint: 'Ví dụ: Giường A1, Bed 01',
                                    maxLength: 50,
                                    validator: _validateName,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _bedCodeController,
                                    label: 'Mã giường',
                                    icon: Icons.qr_code_rounded,
                                    focusNode: _bedCodeFocusNode,
                                    nextFocus: _priceFocusNode,
                                    hint: 'Ví dụ: BED-001, GA1',
                                    maxLength: 20,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.deny(
                                        RegExp(r'^\s'),
                                      ),
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[a-zA-Z0-9\-_]'),
                                      ),
                                    ],
                                    validator: _validateBedCode,
                                    accentColor: AppColors.info,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _priceController,
                                    label: 'Giá thuê',
                                    icon: Icons.payments_rounded,
                                    focusNode: _priceFocusNode,
                                    nextFocus: _descriptionFocusNode,
                                    hint: '1500',
                                    suffix: 'nghìn/tháng',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d*\.?\d*'),
                                      ),
                                    ],
                                    validator: _validatePrice,
                                    accentColor: AppColors.success,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementStatusInfoCard(
                                    status: _status,
                                    isEdit: isEdit,
                                  ),
                                  SizedBox(height: 14.h),
                                  _ManagementTextField(
                                    controller: _descriptionController,
                                    label: 'Mô tả',
                                    icon: Icons.description_rounded,
                                    focusNode: _descriptionFocusNode,
                                    hint: 'Nhập mô tả về giường (tùy chọn)',
                                    maxLines: 4,
                                    maxLength: 200,
                                    textInputAction: TextInputAction.done,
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
                  if (_saving || _uploadingImage) _buildLoadingOverlay(isEdit),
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
            onTap: () {
              if (_formModified) {
                _onWillPop().then((should) {
                  if (should && mounted) Navigator.pop(context);
                });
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
                  isEdit ? 'Chỉnh sửa giường' : 'Tạo giường mới',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isEdit
                      ? 'Cập nhật thông tin giường'
                      : 'Thêm giường mới vào phòng',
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
    );
  }

  Widget _buildStickyBottomBar(bool isEdit) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52.h,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _saveBed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.inactive,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18.r),
              ),
            ),
            icon: _saving
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Icon(
                    isEdit ? Icons.check_circle_rounded : Icons.add_rounded,
                    size: 22.sp,
                  ),
            label: Text(
              _saving
                  ? (isEdit ? 'Đang cập nhật...' : 'Đang tạo...')
                  : (isEdit ? 'Cập nhật giường' : 'Tạo giường mới'),
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
              ),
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
                _uploadingImage
                    ? 'Đang tải ảnh...'
                    : (isEdit ? 'Đang cập nhật...' : 'Đang tạo giường...'),
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'Vui lòng chờ trong giây lát',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: AppColors.textSecondary,
                ),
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
                style: TextStyle(
                  fontSize: 15.sp,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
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
                    border: Border.all(
                      color: AppColors.error.withOpacity(0.25),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 32.sp,
                    color: AppColors.error,
                  ),
                ),
                SizedBox(height: 20.h),
                Text(
                  'Có lỗi xảy ra',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 10.h),
                Text(
                  _errorMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: 24.h),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _hasError = false;
                    });
                    _loadData();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: 24.w,
                      vertical: 14.h,
                    ),
                  ),
                  icon: Icon(Icons.refresh_rounded, size: 20.sp),
                  label: Text(
                    'Thử lại',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
  final VoidCallback onPickImage;

  const _ManagementImagePicker({
    required this.imageUrl,
    required this.pickedImage,
    required this.uploading,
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
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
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
                  placeholder: (_, __) =>
                      Container(color: AppColors.secondaryBg),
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
                          color: AppColors.primary,
                          backgroundColor: AppColors.border,
                          strokeWidth: 4,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Đang tải...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16.sp,
                        ),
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
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 9.h,
                    ),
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
                          uploading
                              ? Icons.hourglass_empty
                              : Icons.add_photo_alternate_rounded,
                          color: Colors.white,
                          size: 16.sp,
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          uploading
                              ? 'Đang tải...'
                              : (hasImage ? 'Đổi ảnh' : 'Chọn ảnh'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.secondary.withOpacity(0.10),
            AppColors.tertiaryBg,
          ],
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
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.85),
            ),
            child: Icon(
              Icons.add_photo_alternate_rounded,
              size: 26.sp,
              color: AppColors.primary,
            ),
          ),
          SizedBox(height: 10.h),
          Text(
            'Chưa có ảnh đại diện',
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w600,
            ),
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
  final Color? accentColor;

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
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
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
          labelStyle: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
          ),
          floatingLabelStyle: TextStyle(
            color: accent,
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
          hintText: hint,
          hintStyle: TextStyle(
            color: AppColors.textTertiary,
            fontSize: 13.sp,
          ),
          suffixText: suffix,
          suffixStyle: TextStyle(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 12.sp,
          ),
          prefixIcon: Container(
            margin: EdgeInsets.all(10.w),
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withOpacity(0.12),
            ),
            child: Icon(icon, color: accent, size: 18.sp),
          ),
          counterText: '',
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
            borderSide: BorderSide(color: accent, width: 2),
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
          contentPadding: EdgeInsets.symmetric(
            vertical: 16.h,
            horizontal: 14.w,
          ),
          errorStyle: TextStyle(
            fontSize: 11.sp,
            height: 1.2,
            color: AppColors.error,
          ),
          filled: !enabled,
          fillColor: AppColors.secondaryBg,
        ),
        validator: validator,
      ),
    );
  }
}

class _ManagementStatusInfoCard extends StatelessWidget {
  final String status;
  final bool isEdit;

  const _ManagementStatusInfoCard({
    required this.status,
    required this.isEdit,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor =
        status == 'Trống' ? AppColors.success : AppColors.error;
    final statusIcon =
        status == 'Trống' ? Icons.check_circle_rounded : Icons.person_rounded;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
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
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.info_outline_rounded,
                  color: statusColor,
                  size: 16.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                'TRẠNG THÁI GIƯỜNG',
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
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: statusColor.withOpacity(0.20)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statusColor.withOpacity(0.14),
                  ),
                  child: Icon(statusIcon, color: statusColor, size: 18.sp),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trạng thái hiện tại',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
                    isEdit
                        ? 'Trạng thái được cập nhật tự động khi có người thuê hoặc trả giường.'
                        : 'Giường mới sẽ có trạng thái "Trống" mặc định.',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: AppColors.warning,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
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

class _ImageSourceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ImageSourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, color: color, size: 22.sp),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: color,
              size: 22.sp,
            ),
          ],
        ),
      ),
    );
  }
}