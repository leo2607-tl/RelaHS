import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';

class UserEditScreen extends StatefulWidget {
  final DocumentSnapshot userDoc;

  const UserEditScreen({
    super.key,
    required this.userDoc,
  });

  @override
  State<UserEditScreen> createState() => UserEditScreenState();
}

class UserEditScreenState extends State<UserEditScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;
  final ImagePicker imagePicker = ImagePicker();

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final ScrollController scrollController = ScrollController();

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;
  late final Animation<Offset> slideAnimation;

  late final TextEditingController nameController;
  late final TextEditingController phoneController;
  late final TextEditingController addressController;
  late final TextEditingController cccdController;
  late final TextEditingController provinceController;
  late final TextEditingController birthDateController;

  final FocusNode nameFocusNode = FocusNode();
  final FocusNode phoneFocusNode = FocusNode();
  final FocusNode cccdFocusNode = FocusNode();
  final FocusNode birthDateFocusNode = FocusNode();
  final FocusNode addressFocusNode = FocusNode();
  final FocusNode provinceFocusNode = FocusNode();

  String? avatarUrl;
  File? imageFile;

  bool isLoading = false;
  bool isUploading = false;
  double uploadProgress = 0.0;
  bool formModified = false;
  bool isInitLoading = true;
  bool hasError = false;
  String errorMessage = '';
  AutovalidateMode autovalidateMode = AutovalidateMode.disabled;

  List<QueryDocumentSnapshot> branches = [];
  List<QueryDocumentSnapshot> rooms = [];
  List<QueryDocumentSnapshot> beds = [];

  String? selectedBranchId;
  String? selectedRoomId;
  String? selectedBedId;

  bool isLoadingBranches = false;
  bool isLoadingRooms = false;
  bool isLoadingBeds = false;

  StreamSubscription<TaskSnapshot>? uploadSubscription;

  @override
  void initState() {
    super.initState();
    initializeControllers();
    initializeAnimations();
    unawaited(initializeData());
  }

  void initializeControllers() {
    final userData = widget.userDoc.data() as Map<String, dynamic>;

    nameController = TextEditingController(text: userData['name'] ?? '');
    phoneController = TextEditingController(text: userData['phone'] ?? '');
    addressController = TextEditingController(text: userData['address'] ?? '');
    cccdController = TextEditingController(text: userData['cccd'] ?? '');
    provinceController = TextEditingController(text: userData['province'] ?? '');
    birthDateController =
        TextEditingController(text: userData['birthDate'] ?? '');

    avatarUrl = normalizeNullableString(userData['avatarUrl']);
    selectedBranchId = normalizeNullableId(userData['branchId']);
    selectedRoomId = normalizeNullableId(userData['roomId']);
    selectedBedId = normalizeNullableId(userData['bedId']);

    nameController.addListener(onFormModified);
    phoneController.addListener(onFormModified);
    addressController.addListener(onFormModified);
    cccdController.addListener(onFormModified);
    provinceController.addListener(onFormModified);
    birthDateController.addListener(onFormModified);
  }

  void initializeAnimations() {
    animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeOut,
    );
    slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animationController,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Future<void> initializeData() async {
    try {
      await loadBranches();

      if (!mounted) return;

      if (selectedBranchId != null) {
        await loadRooms(
          selectedBranchId!,
          keepSelectedRoom: selectedRoomId,
          keepSelectedBed: selectedBedId,
        );
      }

      if (!mounted) return;

      if (selectedRoomId != null) {
        await loadBeds(
          selectedRoomId!,
          keepSelectedBed: selectedBedId,
        );
      }

      if (!mounted) return;
      setState(() {
        isInitLoading = false;
        formModified = false;
      });
      animationController.forward();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isInitLoading = false;
        hasError = true;
        errorMessage = 'Lỗi tải dữ liệu: $e';
      });
    }
  }

  @override
  void dispose() {
    uploadSubscription?.cancel();
    animationController.dispose();
    scrollController.dispose();

    nameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    cccdController.dispose();
    provinceController.dispose();
    birthDateController.dispose();

    nameFocusNode.dispose();
    phoneFocusNode.dispose();
    cccdFocusNode.dispose();
    birthDateFocusNode.dispose();
    addressFocusNode.dispose();
    provinceFocusNode.dispose();

    super.dispose();
  }

  void onFormModified() {
    if (!formModified && mounted) {
      setState(() => formModified = true);
    }
  }

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String? normalizeNullableId(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return null;
    return str;
  }

  String? normalizeNullableString(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return null;
    return str;
  }

  Future<void> loadBranches() async {
    safeSetState(() => isLoadingBranches = true);

    try {
      final snapshot = await firestore.collection('branches').get();
      final sortedDocs = snapshot.docs.toList()
        ..sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          return (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
        });

      safeSetState(() {
        branches = sortedDocs;
        isLoadingBranches = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingBranches = false);
      showErrorSnackBar('Lỗi khi tải danh sách cơ sở: $e');
    }
  }

  Future<void> loadRooms(
    String branchId, {
    String? keepSelectedRoom,
    String? keepSelectedBed,
  }) async {
    safeSetState(() {
      isLoadingRooms = true;
      rooms = [];
      beds = [];
      selectedRoomId = keepSelectedRoom;
      selectedBedId = keepSelectedBed;
    });

    try {
      final snapshot = await firestore
          .collection('rooms')
          .where('branchId', isEqualTo: branchId)
          .get();

      final sortedDocs = snapshot.docs.toList()
        ..sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          return (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
        });

      final validRoomIds = sortedDocs.map((e) => e.id).toSet();
      final roomToKeep = keepSelectedRoom != null &&
              validRoomIds.contains(keepSelectedRoom)
          ? keepSelectedRoom
          : null;

      safeSetState(() {
        rooms = sortedDocs;
        selectedRoomId = roomToKeep;
        if (roomToKeep == null) selectedBedId = null;
        isLoadingRooms = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingRooms = false);
      showErrorSnackBar('Lỗi khi tải danh sách phòng: $e');
    }
  }

  Future<void> loadBeds(
    String roomId, {
    String? keepSelectedBed,
  }) async {
    safeSetState(() {
      isLoadingBeds = true;
      beds = [];
      selectedBedId = keepSelectedBed;
    });

    try {
      final currentBedId = normalizeNullableId(
        (widget.userDoc.data() as Map<String, dynamic>)['bedId'],
      );

      final snapshot = await firestore
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();

      final availableBeds = snapshot.docs.where((bed) {
        final bedData = bed.data();
        final status = (bedData['status'] ?? '').toString().trim();
        return status == 'Trống' || bed.id == currentBedId;
      }).toList()
        ..sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          return (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
        });

      final validBedIds = availableBeds.map((e) => e.id).toSet();
      final bedToKeep = keepSelectedBed != null &&
              validBedIds.contains(keepSelectedBed)
          ? keepSelectedBed
          : null;

      safeSetState(() {
        beds = availableBeds;
        selectedBedId = bedToKeep;
        isLoadingBeds = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingBeds = false);
      showErrorSnackBar('Lỗi khi tải danh sách giường: $e');
    }
  }

  Future<void> pickImage(ImageSource source) async {
    try {
      final pickedFile = await imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (pickedFile == null || !mounted) return;

      safeSetState(() {
        imageFile = File(pickedFile.path);
        formModified = true;
      });
    } catch (e) {
      showErrorSnackBar('Lỗi khi chọn ảnh: $e');
    }
  }

  Future<void> showImageSourceDialog() async {
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            border: Border.all(color: AppColors.border),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 20.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                  ),
                  SizedBox(height: 18.h),
                  Text(
                    'Chọn nguồn ảnh',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 18.h),
                  buildImageSourceOption(
                    icon: Icons.camera_alt_rounded,
                    title: 'Máy ảnh',
                    subtitle: 'Chụp ảnh mới',
                    color: AppColors.info,
                    onTap: () async {
                      Navigator.pop(bottomSheetContext);
                      await pickImage(ImageSource.camera);
                    },
                  ),
                  SizedBox(height: 12.h),
                  buildImageSourceOption(
                    icon: Icons.photo_library_rounded,
                    title: 'Thư viện',
                    subtitle: 'Chọn ảnh từ thư viện',
                    color: AppColors.success,
                    onTap: () async {
                      Navigator.pop(bottomSheetContext);
                      await pickImage(ImageSource.gallery);
                    },
                  ),
                  if (avatarUrl != null || imageFile != null) ...[
                    SizedBox(height: 12.h),
                    buildImageSourceOption(
                      icon: Icons.delete_outline_rounded,
                      title: 'Xóa ảnh',
                      subtitle: 'Gỡ ảnh đại diện hiện tại',
                      color: AppColors.error,
                      onTap: () {
                        Navigator.pop(bottomSheetContext);
                        safeSetState(() {
                          imageFile = null;
                          avatarUrl = null;
                          formModified = true;
                        });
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

  Widget buildImageSourceOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.12),
              ),
              child: Icon(icon, color: color, size: 20.sp),
            ),
            SizedBox(width: 12.w),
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
                      fontSize: 11.5.sp,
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

  Future<String?> uploadImageToStorage() async {
    if (imageFile == null) return avatarUrl;

    safeSetState(() {
      isUploading = true;
      uploadProgress = 0.0;
    });

    try {
      final fileName =
          '${widget.userDoc.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = storage.ref().child('user_avatars/$fileName');
      final uploadTask = storageRef.putFile(imageFile!);

      await uploadSubscription?.cancel();
      uploadSubscription = uploadTask.snapshotEvents.listen((snapshot) {
        if (!mounted) return;
        safeSetState(() {
          uploadProgress = snapshot.totalBytes == 0
              ? 0
              : snapshot.bytesTransferred / snapshot.totalBytes;
        });
      });

      final taskSnapshot = await uploadTask;
      final downloadUrl = await taskSnapshot.ref.getDownloadURL();

      final oldAvatarUrl = avatarUrl;
      if (oldAvatarUrl != null && oldAvatarUrl.isNotEmpty) {
        try {
          final oldImageRef = storage.refFromURL(oldAvatarUrl);
          await oldImageRef.delete();
        } catch (_) {}
      }

      safeSetState(() => isUploading = false);
      return downloadUrl;
    } catch (e) {
      safeSetState(() => isUploading = false);
      showErrorSnackBar('Lỗi khi upload ảnh: $e');
      return null;
    }
  }

  Future<void> selectDate() async {
    DateTime? initialDate;
    try {
      if (birthDateController.text.isNotEmpty) {
        final parts = birthDateController.text.split('/');
        if (parts.length == 3) {
          initialDate = DateTime(
            int.parse(parts[2]),
            int.parse(parts[1]),
            int.parse(parts[0]),
          );
        }
      }
    } catch (_) {
      initialDate = null;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime(2000),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      builder: (dateContext, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    safeSetState(() {
      birthDateController.text =
          '${picked.day.toString().padLeft(2, '0')}/'
          '${picked.month.toString().padLeft(2, '0')}/'
          '${picked.year}';
      formModified = true;
    });
  }

  Future<bool> onWillPop() async {
    if (!formModified && !isLoading && !isUploading) return true;

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) {
        return FadeTransition(
          opacity: anim,
          child: Transform.scale(
            scale: Curves.easeOutBack.transform(anim.value),
            child: child,
          ),
        );
      },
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

  String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập họ và tên';
    }
    if (value.trim().length < 2) {
      return 'Họ tên phải có ít nhất 2 ký tự';
    }
    if (value.trim().length > 60) {
      return 'Họ tên không được quá 60 ký tự';
    }
    return null;
  }

  String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final trimmed = value.trim();
    if (!RegExp(r'^[0-9+\s\-]{8,15}$').hasMatch(trimmed)) {
      return 'Số điện thoại không hợp lệ';
    }
    return null;
  }

  String? validateCccd(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final trimmed = value.trim();
    if (!RegExp(r'^[0-9]{9,12}$').hasMatch(trimmed)) {
      return 'CCCD phải gồm 9-12 chữ số';
    }
    return null;
  }

  Future<void> saveChanges() async {
    FocusScope.of(context).unfocus();
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    safeSetState(() => autovalidateMode = AutovalidateMode.onUserInteraction);

    final formState = formKey.currentState;
    if (formState == null || !formState.validate()) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      showErrorSnackBar('Vui lòng kiểm tra lại thông tin');
      return;
    }

    if (isLoading || isUploading) return;

    safeSetState(() => isLoading = true);

    try {
      final uploadedAvatarUrl = await uploadImageToStorage();
      if (!mounted) return;

      final oldUserData = widget.userDoc.data() as Map<String, dynamic>;
      final oldBedId = normalizeNullableId(oldUserData['bedId']);
      final newBranchId = normalizeNullableId(selectedBranchId);
      final newRoomId = normalizeNullableId(selectedRoomId);
      final newBedId = normalizeNullableId(selectedBedId);

      final updateData = {
        'name': nameController.text.trim(),
        'namelowcase': nameController.text.trim().toLowerCase(),
        'phone': phoneController.text.trim(),
        'address': addressController.text.trim(),
        'cccd': cccdController.text.trim(),
        'province': provinceController.text.trim(),
        'birthDate': birthDateController.text.trim(),
        'branchId': newBranchId,
        'roomId': newRoomId,
        'bedId': newBedId,
        'avatarUrl': uploadedAvatarUrl ?? avatarUrl ?? '',
        'updateAt': FieldValue.serverTimestamp(),
      };

      await firestore.collection('user').doc(widget.userDoc.id).update(updateData);

      if (oldBedId != null && oldBedId != newBedId) {
        try {
          await firestore.collection('beds').doc(oldBedId).update({
            'status': 'Trống',
          });
        } catch (_) {}
      }

      if (newBedId != null) {
        try {
          await firestore.collection('beds').doc(newBedId).update({
            'status': 'Đã thuê',
          });
        } catch (_) {}
      }

      if (!mounted) return;
      safeSetState(() => isLoading = false);
      showSuccessSnackBar('Cập nhật thông tin thành công');
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      safeSetState(() => isLoading = false);
      showErrorSnackBar('Có lỗi xảy ra: $e');
    }
  }

  void showSuccessSnackBar(String message) {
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
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: EdgeInsets.all(16.w),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void showErrorSnackBar(String message) {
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
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: EdgeInsets.all(16.w),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  List<DropdownMenuItem<String?>> buildBranchItems() {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: Text(
          'Chưa có',
          style: TextStyle(fontSize: 14.sp),
        ),
      ),
      ...branches.map((branch) {
        final data = branch.data() as Map<String, dynamic>;
        return DropdownMenuItem<String?>(
          value: branch.id,
          child: Text(
            (data['name'] ?? 'N/A').toString(),
            style: TextStyle(fontSize: 14.sp),
          ),
        );
      }),
    ];
  }

  List<DropdownMenuItem<String?>> buildRoomItems() {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: Text(
          'Chưa có',
          style: TextStyle(fontSize: 14.sp),
        ),
      ),
      ...rooms.map((room) {
        final data = room.data() as Map<String, dynamic>;
        return DropdownMenuItem<String?>(
          value: room.id,
          child: Text(
            (data['name'] ?? 'N/A').toString(),
            style: TextStyle(fontSize: 14.sp),
          ),
        );
      }),
    ];
  }

  List<DropdownMenuItem<String?>> buildBedItems() {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: Text(
          'Chưa có',
          style: TextStyle(fontSize: 14.sp),
        ),
      ),
      ...beds.map((bed) {
        final data = bed.data() as Map<String, dynamic>;
        final bedName = (data['name'] ?? 'N/A').toString();
        final bedStatus = (data['status'] ?? '').toString();
        final isAvailable = bedStatus == 'Trống';

        return DropdownMenuItem<String?>(
          value: bed.id,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  bedName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.sp),
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: (isAvailable ? AppColors.success : AppColors.textTertiary)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  bedStatus,
                  style: TextStyle(
                    fontSize: 10.sp,
                    color: isAvailable
                        ? AppColors.success
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    ];
  }

  Widget buildCircleShadowButton({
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
          child: Center(
            child: Icon(icon, size: 20.sp, color: ic),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userData = widget.userDoc.data() as Map<String, dynamic>;
    final email = userData['email']?.toString() ?? 'N/A';

    if (isInitLoading) {
      return buildLoadingScreen();
    }

    if (hasError) {
      return buildErrorScreen();
    }

    return WillPopScope(
      onWillPop: onWillPop,
      child: GestureDetector(
        onTap: FocusScope.of(context).unfocus,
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
                      buildHeader(),
                      Expanded(
                        child: FadeTransition(
                          opacity: fadeAnimation,
                          child: SlideTransition(
                            position: slideAnimation,
                            child: Form(
                              key: formKey,
                              autovalidateMode: autovalidateMode,
                              child: ListView(
                                controller: scrollController,
                                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
                                children: [
                                  UserImagePicker(
                                    imageUrl: avatarUrl ?? '',
                                    pickedImage: imageFile,
                                    uploading: isUploading,
                                    uploadProgress: uploadProgress,
                                    onPickImage: showImageSourceDialog,
                                  ),
                                  SizedBox(height: 14.h),
                                  buildEmailCard(email),
                                  SizedBox(height: 14.h),
                                  buildSectionTitle(
                                    'Thông tin cá nhân',
                                    Icons.person_outline_rounded,
                                    AppColors.primary,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementTextField(
                                    controller: nameController,
                                    label: 'Họ và tên',
                                    icon: Icons.person_rounded,
                                    focusNode: nameFocusNode,
                                    nextFocus: phoneFocusNode,
                                    hint: 'Ví dụ: Nguyễn Văn A',
                                    maxLength: 60,
                                    validator: validateName,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementTextField(
                                    controller: phoneController,
                                    label: 'Số điện thoại',
                                    icon: Icons.phone_rounded,
                                    focusNode: phoneFocusNode,
                                    nextFocus: cccdFocusNode,
                                    hint: 'Ví dụ: 0901234567',
                                    keyboardType: TextInputType.phone,
                                    validator: validatePhone,
                                    accentColor: AppColors.success,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementTextField(
                                    controller: cccdController,
                                    label: 'CCCD',
                                    icon: Icons.badge_rounded,
                                    focusNode: cccdFocusNode,
                                    nextFocus: birthDateFocusNode,
                                    hint: 'Nhập CCCD',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    validator: validateCccd,
                                    accentColor: AppColors.warning,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementDateField(
                                    controller: birthDateController,
                                    label: 'Ngày sinh',
                                    icon: Icons.cake_rounded,
                                    onTap: selectDate,
                                    accentColor: const Color(0xFF9B59B6),
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementTextField(
                                    controller: addressController,
                                    label: 'Địa chỉ',
                                    icon: Icons.home_rounded,
                                    focusNode: addressFocusNode,
                                    nextFocus: provinceFocusNode,
                                    hint: 'Nhập địa chỉ',
                                    maxLines: 2,
                                    textInputAction: TextInputAction.next,
                                    accentColor: AppColors.error,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementTextField(
                                    controller: provinceController,
                                    label: 'Tỉnh/Thành phố',
                                    icon: Icons.map_rounded,
                                    focusNode: provinceFocusNode,
                                    hint: 'Ví dụ: Hồ Chí Minh',
                                    textInputAction: TextInputAction.done,
                                    accentColor: AppColors.info,
                                  ),
                                  SizedBox(height: 14.h),
                                  buildSectionTitle(
                                    'Thông tin chỗ ở',
                                    Icons.meeting_room_outlined,
                                    AppColors.warning,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementDropdownField<String?>(
                                    label: 'Cơ sở',
                                    value: selectedBranchId,
                                    icon: Icons.business_rounded,
                                    items: buildBranchItems(),
                                    onChanged: (value) async {
                                      safeSetState(() {
                                        selectedBranchId = value;
                                        selectedRoomId = null;
                                        selectedBedId = null;
                                        rooms = [];
                                        beds = [];
                                        formModified = true;
                                      });

                                      if (value != null && value.trim().isNotEmpty) {
                                        await loadRooms(value);
                                      }
                                    },
                                    isLoading: isLoadingBranches,
                                    accentColor: AppColors.warning,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementDropdownField<String?>(
                                    label: 'Phòng',
                                    value: selectedRoomId,
                                    icon: Icons.meeting_room_rounded,
                                    items: buildRoomItems(),
                                    onChanged: selectedBranchId == null
                                        ? null
                                        : (value) async {
                                            safeSetState(() {
                                              selectedRoomId = value;
                                              selectedBedId = null;
                                              beds = [];
                                              formModified = true;
                                            });

                                            if (value != null &&
                                                value.trim().isNotEmpty) {
                                              await loadBeds(value);
                                            }
                                          },
                                    isLoading: isLoadingRooms,
                                    accentColor: AppColors.info,
                                  ),
                                  SizedBox(height: 14.h),
                                  ManagementDropdownField<String?>(
                                    label: 'Giường',
                                    value: selectedBedId,
                                    icon: Icons.king_bed_rounded,
                                    items: buildBedItems(),
                                    onChanged: selectedRoomId == null
                                        ? null
                                        : (value) {
                                            safeSetState(() {
                                              selectedBedId = value;
                                              formModified = true;
                                            });
                                          },
                                    isLoading: isLoadingBeds,
                                    accentColor: AppColors.success,
                                  ),
                                  SizedBox(height: 110.h),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  buildStickyBottomBar(),
                  if (isLoading || isUploading) buildLoadingOverlay(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildHeader() {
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
          buildCircleShadowButton(
            icon: Icons.arrow_back_rounded,
            onTap: () {
              if (formModified) {
                onWillPop().then((shouldPop) {
                  if (shouldPop && mounted) Navigator.pop(context);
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
              Icons.edit_rounded,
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
                  'Chỉnh sửa người dùng',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  'Cập nhật hồ sơ và thông tin chỗ ở',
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

  Widget buildSectionTitle(String title, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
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
      child: Row(
        children: [
          Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(0.12),
            ),
            child: Icon(icon, color: color, size: 16.sp),
          ),
          SizedBox(width: 10.w),
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmailCard(String email) {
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
      child: Row(
        children: [
          Container(
            width: 38.w,
            height: 38.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.info.withOpacity(0.12),
            ),
            child: Icon(
              Icons.email_rounded,
              color: AppColors.info,
              size: 18.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EMAIL KHÔNG THỂ CHỈNH SỬA',
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  email,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: AppColors.textPrimary,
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

  Widget buildStickyBottomBar() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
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
              onPressed: (isLoading || isUploading) ? null : saveChanges,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.inactive,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18.r),
                ),
              ),
              icon: (isLoading || isUploading)
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Icon(
                      Icons.check_circle_rounded,
                      size: 22.sp,
                    ),
              label: Text(
                isUploading
                    ? 'Đang tải ảnh...'
                    : isLoading
                        ? 'Đang cập nhật...'
                        : 'Cập nhật người dùng',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildLoadingOverlay() {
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
                isUploading ? 'Đang tải ảnh...' : 'Đang cập nhật...',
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
              if (isUploading) ...[
                SizedBox(height: 14.h),
                SizedBox(
                  width: 180.w,
                  child: LinearProgressIndicator(
                    value: uploadProgress,
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                    minHeight: 6.h,
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '${(uploadProgress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget buildLoadingScreen() {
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

  Widget buildErrorScreen() {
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
                  errorMessage,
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
                      isInitLoading = true;
                      hasError = false;
                      errorMessage = '';
                    });
                    unawaited(initializeData());
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    padding:
                        EdgeInsets.symmetric(horizontal: 24.w, vertical: 14.h),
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

class UserImagePicker extends StatelessWidget {
  final String imageUrl;
  final File? pickedImage;
  final bool uploading;
  final double uploadProgress;
  final VoidCallback onPickImage;

  const UserImagePicker({
    super.key,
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
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(18.w),
        child: Column(
          children: [
            Stack(
              children: [
                Container(
                  width: 148.w,
                  height: 148.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        AppColors.secondaryBg,
                        AppColors.tertiaryBg,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: AppColors.primary.withOpacity(0.18),
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: AppColors.secondaryBg,
                              child: const Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                  strokeWidth: 2.5,
                                ),
                              ),
                            ),
                            errorWidget: (_, __, ___) => _buildPlaceholder(),
                          )
                        : pickedImage != null
                            ? Image.file(
                                pickedImage!,
                                fit: BoxFit.cover,
                              )
                            : _buildPlaceholder(),
                  ),
                ),
                if (uploading)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: SizedBox(
                          width: 46.w,
                          height: 46.w,
                          child: CircularProgressIndicator(
                            value: uploadProgress,
                            color: Colors.white,
                            backgroundColor: Colors.white24,
                            strokeWidth: 4,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 14.h),
            Text(
              hasImage ? 'Ảnh đại diện người dùng' : 'Chưa có ảnh đại diện',
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              'Nhấn để thay đổi ảnh đại diện',
              style: TextStyle(
                fontSize: 11.5.sp,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 14.h),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: uploading ? null : onPickImage,
                borderRadius: BorderRadius.circular(999.r),
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: uploading ? AppColors.inactive : AppColors.primary,
                    borderRadius: BorderRadius.circular(999.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.24),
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
                            ? Icons.hourglass_empty_rounded
                            : Icons.add_a_photo_rounded,
                        color: Colors.white,
                        size: 16.sp,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        uploading
                            ? 'Đang tải...'
                            : hasImage
                                ? 'Đổi ảnh'
                                : 'Chọn ảnh',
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
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.secondaryBg,
      child: Center(
        child: Icon(
          Icons.person_rounded,
          size: 52.sp,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class ManagementTextField extends StatelessWidget {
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

  const ManagementTextField({
    super.key,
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

class ManagementDateField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? accentColor;

  const ManagementDateField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    required this.onTap,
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
        readOnly: true,
        onTap: onTap,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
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
          suffixIcon: Icon(
            Icons.calendar_today_rounded,
            color: AppColors.textSecondary,
            size: 18.sp,
          ),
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
          contentPadding: EdgeInsets.symmetric(
            vertical: 16.h,
            horizontal: 14.w,
          ),
        ),
      ),
    );
  }
}

class ManagementDropdownField<T> extends StatelessWidget {
  final String label;
  final T value;
  final IconData icon;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final bool isLoading;
  final Color? accentColor;

  const ManagementDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
    required this.isLoading,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.primary;
    final hasValue = items.any((item) => item.value == value);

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
      child: DropdownButtonFormField<T>(
        value: hasValue ? value : null,
        isExpanded: true,
        dropdownColor: Colors.white,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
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
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18.r),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 14.w,
            vertical: 16.h,
          ),
        ),
        icon: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: accent,
          size: 24.sp,
        ),
        items: items,
        onChanged: onChanged,
        hint: isLoading
            ? Row(
                children: [
                  SizedBox(
                    width: 16.w,
                    height: 16.w,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.w,
                      color: accent,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Text(
                    'Đang tải...',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.sp,
                    ),
                  ),
                ],
              )
            : Text(
                'Chọn $label',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
      ),
    );
  }
}