import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/tool_services.dart';

class ToolCreateScreen extends StatefulWidget {
  const ToolCreateScreen({super.key});

  @override
  State<ToolCreateScreen> createState() => _ToolCreateScreenState();
}

class _ToolCreateScreenState extends State<ToolCreateScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;
  final ImagePicker imagePicker = ImagePicker();
  final ToolServices toolServices = ToolServices();

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController priceController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  final FocusNode nameFocusNode = FocusNode();
  final FocusNode priceFocusNode = FocusNode();
  final FocusNode descriptionFocusNode = FocusNode();

  File? imageFile;

  bool isLoading = false;
  bool isUploading = false;
  double uploadProgress = 0.0;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> branches = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> rooms = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> beds = [];

  String? selectedBranchId;
  String? selectedRoomId;
  String? selectedBedId;
  String selectedStatus = 'Hoạt động';

  bool isLoadingBranches = false;
  bool isLoadingRooms = false;
  bool isLoadingBeds = false;

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;

  StreamSubscription<TaskSnapshot>? uploadSubscription;

  final List<String> statuses = const [
    'Hoạt động',
    'Đang chờ sửa',
    'Đang sửa',
    'Hỏng',
  ];

  bool get hasSelectedLocation =>
      selectedBranchId != null ||
      selectedRoomId != null ||
      selectedBedId != null;

  @override
  void initState() {
    super.initState();

    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    fadeAnimation = CurvedAnimation(
      parent: animationController,
      curve: Curves.easeOutCubic,
    );

    nameFocusNode.addListener(safeRefresh);
    priceFocusNode.addListener(safeRefresh);
    descriptionFocusNode.addListener(safeRefresh);

    animationController.forward();
    unawaited(loadBranches());
  }

  @override
  void dispose() {
    uploadSubscription?.cancel();
    animationController.dispose();

    nameController.dispose();
    priceController.dispose();
    descriptionController.dispose();

    nameFocusNode.removeListener(safeRefresh);
    priceFocusNode.removeListener(safeRefresh);
    descriptionFocusNode.removeListener(safeRefresh);

    nameFocusNode.dispose();
    priceFocusNode.dispose();
    descriptionFocusNode.dispose();

    super.dispose();
  }

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  void safeRefresh() {
    if (!mounted) return;
    setState(() {});
  }

  String getDisplayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final str = value.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return fallback;
    return str;
  }

  Future<void> loadBranches() async {
    safeSetState(() => isLoadingBranches = true);

    try {
      final snapshot = await firestore.collection('branches').get();
      final docs = snapshot.docs.toList()
        ..sort(
          (a, b) => getDisplayValue(a.data()['name'], fallback: '')
              .compareTo(getDisplayValue(b.data()['name'], fallback: '')),
        );

      safeSetState(() {
        branches = docs;
        isLoadingBranches = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingBranches = false);
      showAppSnackBar('Lỗi khi tải danh sách cơ sở: $e', isError: true);
    }
  }

  Future<void> loadRooms(String branchId) async {
    safeSetState(() {
      isLoadingRooms = true;
      rooms = [];
      beds = [];
      selectedRoomId = null;
      selectedBedId = null;
    });

    try {
      final snapshot = await firestore
          .collection('rooms')
          .where('branchId', isEqualTo: branchId)
          .get();

      final docs = snapshot.docs.toList()
        ..sort(
          (a, b) => getDisplayValue(a.data()['name'], fallback: '')
              .compareTo(getDisplayValue(b.data()['name'], fallback: '')),
        );

      safeSetState(() {
        rooms = docs;
        isLoadingRooms = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingRooms = false);
      showAppSnackBar('Lỗi khi tải danh sách phòng: $e', isError: true);
    }
  }

  Future<void> loadBeds(String roomId) async {
    safeSetState(() {
      isLoadingBeds = true;
      beds = [];
      selectedBedId = null;
    });

    try {
      final snapshot = await firestore
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();

      final docs = snapshot.docs.toList()
        ..sort(
          (a, b) => getDisplayValue(a.data()['name'], fallback: '')
              .compareTo(getDisplayValue(b.data()['name'], fallback: '')),
        );

      safeSetState(() {
        beds = docs;
        isLoadingBeds = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingBeds = false);
      showAppSnackBar('Lỗi khi tải danh sách giường: $e', isError: true);
    }
  }

  Future<void> pickImage() async {
    try {
      final picked = await imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 72,
      );
      if (picked == null) return;

      safeSetState(() {
        imageFile = File(picked.path);
      });
    } catch (e) {
      showAppSnackBar('Lỗi khi chọn ảnh: $e', isError: true);
    }
  }

  Future<String?> uploadImage() async {
    if (imageFile == null) return null;

    safeSetState(() {
      isUploading = true;
      uploadProgress = 0;
    });

    try {
      final fileName = 'tools/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = storage.ref().child(fileName);
      final uploadTask = storageRef.putFile(imageFile!);

      await uploadSubscription?.cancel();
      uploadSubscription = uploadTask.snapshotEvents.listen((snapshot) {
        final total = snapshot.totalBytes;
        if (total <= 0) return;
        safeSetState(() {
          uploadProgress = snapshot.bytesTransferred / total;
        });
      });

      await uploadTask;
      final url = await storageRef.getDownloadURL();

      safeSetState(() => isUploading = false);
      return url;
    } catch (e) {
      safeSetState(() => isUploading = false);
      showAppSnackBar('Lỗi khi tải ảnh lên: $e', isError: true);
      return null;
    }
  }

  Future<void> createTool() async {
    FocusScope.of(context).unfocus();

    final valid = formKey.currentState?.validate() ?? false;
    if (!valid) return;

    if (selectedBranchId == null || selectedBranchId!.trim().isEmpty) {
      showAppSnackBar('Vui lòng chọn cơ sở', isError: true);
      return;
    }

    safeSetState(() => isLoading = true);

    try {
      String? imageUrl;
      if (imageFile != null) {
        imageUrl = await uploadImage();
      }

      final result = await toolServices.createTool(
        name: nameController.text.trim(),
        branchId: selectedBranchId!,
        roomId: (selectedRoomId == null || selectedRoomId!.isEmpty)
            ? null
            : selectedRoomId,
        bedId: (selectedRoomId == null || selectedRoomId!.isEmpty)
            ? null
            : ((selectedBedId == null || selectedBedId!.isEmpty)
                ? null
                : selectedBedId),
        price: double.parse(priceController.text.trim()),
        description: descriptionController.text.trim(),
        imgUrl: imageUrl ?? '',
        status: selectedStatus,
      );

      if (!mounted) return;

      if (result.startsWith('Lỗi:')) {
        showAppSnackBar(result, isError: true);
      } else {
        showAppSnackBar(result);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      safeSetState(() => isLoading = false);
    }
  }

  void removeSelectedImage() {
    safeSetState(() {
      imageFile = null;
      uploadProgress = 0;
    });
  }

  void showAppSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(16.w),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
      ),
    );
  }

  String get sortLocationLabel {
    if (selectedBranchId == null) return 'Chưa chọn phạm vi';
    if (selectedRoomId == null) return 'Thiết bị cấp chi nhánh';
    if (selectedBedId == null) return 'Thiết bị cấp phòng';
    return 'Thiết bị cấp giường';
  }

  Widget sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.sp,
        fontWeight: FontWeight.w800,
        color: AppColors.textTertiary,
        letterSpacing: 1,
      ),
    );
  }

  Widget buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
    double size = 44,
  }) {
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: backgroundColor == Colors.white
                ? Colors.black.withOpacity(0.08)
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
            child: Icon(icon, size: 19.sp, color: iconColor),
          ),
        ),
      ),
    );
  }

  Widget buildStatusChip({
    required String text,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.sp, color: color),
            SizedBox(width: 4.w),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.8.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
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
      child: Column(
        children: [
          Row(
            children: [
              buildCircleShadowButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.pop(context),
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
                  Icons.add_box_rounded,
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
                      'Tạo thiết bị mới',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Thêm thiết bị và gán theo chi nhánh, phòng hoặc giường',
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
              if (hasSelectedLocation)
                buildStatusChip(
                  text: 'Đã chọn phạm vi',
                  color: AppColors.primary,
                  icon: Icons.check_circle_outline_rounded,
                ),
            ],
          ),
          SizedBox(height: 14.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              sortLocationLabel,
              style: TextStyle(
                fontSize: 11.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildInfoBanner() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.info_outline_rounded,
              color: AppColors.info,
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quy tắc phân cấp thiết bị',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Bắt buộc chọn cơ sở. Có thể để trống phòng và giường nếu thiết bị dùng chung ở cấp chi nhánh hoặc phòng.',
                  style: TextStyle(
                    fontSize: 12.sp,
                    height: 1.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    buildStatusChip(
                      text: 'Chi nhánh',
                      color: AppColors.primary,
                      icon: Icons.apartment_rounded,
                    ),
                    buildStatusChip(
                      text: 'Phòng',
                      color: AppColors.info,
                      icon: Icons.meeting_room_rounded,
                    ),
                    buildStatusChip(
                      text: 'Giường',
                      color: AppColors.warning,
                      icon: Icons.bed_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42.w,
                height: 42.w,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary, size: 20.sp),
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
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          ...children,
        ],
      ),
    );
  }

  Widget buildInputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final isFocused = focusNode.hasFocus;

    return Container(
      decoration: BoxDecoration(
        color: isFocused
            ? AppColors.primary.withOpacity(0.05)
            : AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: isFocused ? AppColors.primary : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: isFocused
                ? AppColors.primary.withOpacity(0.08)
                : Colors.black.withOpacity(0.03),
            blurRadius: isFocused ? 14 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        maxLines: maxLines,
        cursorColor: AppColors.primary,
        style: TextStyle(
          fontSize: 13.sp,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(
            fontSize: 12.sp,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
          hintStyle: TextStyle(
            fontSize: 12.sp,
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(
            icon,
            color: isFocused ? AppColors.primary : AppColors.textSecondary,
            size: 19.sp,
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 14.w,
            vertical: 14.h,
          ),
        ),
        validator: validator,
      ),
    );
  }

  Widget buildDropdownField({
    required String label,
    required String hint,
    required IconData icon,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
    required bool loading,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: DropdownButtonFormField<String>(
        value: items.any((item) => item.value == value) ? value : null,
        onChanged: loading ? null : onChanged,
        items: loading ? const [] : items,
        isExpanded: true,
        icon: loading
            ? SizedBox(
                width: 16.w,
                height: 16.w,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            : Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textSecondary,
                size: 20.sp,
              ),
        dropdownColor: Colors.white,
        style: TextStyle(
          fontSize: 13.sp,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(
            fontSize: 12.sp,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
          hintStyle: TextStyle(
            fontSize: 12.sp,
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(
            icon,
            color: AppColors.textSecondary,
            size: 19.sp,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 14.w,
            vertical: 14.h,
          ),
        ),
      ),
    );
  }

  Widget buildGuideList() {
    final items = [
      (
        title: 'Chỉ chọn cơ sở',
        desc: 'Thiết bị dùng chung cho toàn chi nhánh',
        color: AppColors.primary,
        icon: Icons.apartment_rounded,
      ),
      (
        title: 'Chọn cơ sở + phòng',
        desc: 'Thiết bị dùng chung trong phòng',
        color: AppColors.info,
        icon: Icons.meeting_room_rounded,
      ),
      (
        title: 'Chọn đủ cơ sở + phòng + giường',
        desc: 'Thiết bị gắn riêng theo giường',
        color: AppColors.warning,
        icon: Icons.bed_rounded,
      ),
    ];

    return Column(
      children: items
          .map(
            (item) => Container(
              margin: EdgeInsets.only(bottom: 10.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppColors.secondaryBg,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34.w,
                    height: 34.w,
                    decoration: BoxDecoration(
                      color: item.color.withOpacity(0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, size: 17.sp, color: item.color),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          item.desc,
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget buildImagePickerCard() {
    final hasImage = imageFile != null;

    return buildSectionCard(
      title: 'Hình ảnh thiết bị',
      subtitle: 'Ảnh minh họa là tùy chọn',
      icon: Icons.image_outlined,
      children: [
        GestureDetector(
          onTap: isUploading ? null : pickImage,
          child: Container(
            width: double.infinity,
            height: 220.h,
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(22.r),
              border: Border.all(
                color: hasImage ? AppColors.primary : AppColors.border,
                width: hasImage ? 1.4 : 1,
              ),
            ),
            child: hasImage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(21.r),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(imageFile!, fit: BoxFit.cover),
                        Positioned(
                          top: 12.h,
                          right: 12.w,
                          child: Row(
                            children: [
                              buildCircleShadowButton(
                                icon: Icons.photo_library_outlined,
                                onTap: pickImage,
                                backgroundColor: Colors.white,
                                iconColor: AppColors.primary,
                                size: 40,
                              ),
                              SizedBox(width: 8.w),
                              buildCircleShadowButton(
                                icon: Icons.close_rounded,
                                onTap: removeSelectedImage,
                                backgroundColor: Colors.white,
                                iconColor: AppColors.error,
                                size: 40,
                              ),
                            ],
                          ),
                        ),
                        if (isUploading)
                          Container(
                            color: Colors.black.withOpacity(0.42),
                            child: Center(
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18.w,
                                  vertical: 16.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.96),
                                  borderRadius: BorderRadius.circular(20.r),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 42.w,
                                      height: 42.w,
                                      child: CircularProgressIndicator(
                                        value: uploadProgress,
                                        strokeWidth: 3,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    SizedBox(height: 10.h),
                                    Text(
                                      'Đang tải ảnh ${(uploadProgress * 100).toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: AppColors.textPrimary,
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
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 62.w,
                        height: 62.w,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.add_photo_alternate_outlined,
                          color: AppColors.primary,
                          size: 28.sp,
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Text(
                        'Chọn ảnh thiết bị',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Nhấn để thêm ảnh minh họa',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52.h,
      child: ElevatedButton(
        onPressed: isLoading ? null : createTool,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.55),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline_rounded, size: 20.sp),
                  SizedBox(width: 8.w),
                  Text(
                    'Tạo thiết bị',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget buildFooterNote() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 18.sp,
            color: AppColors.success,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              'Sau khi tạo, thiết bị sẽ được lưu với trạng thái hiện tại và có thể chỉnh sửa lại trong màn chi tiết.',
              style: TextStyle(
                fontSize: 11.5.sp,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: FocusScope.of(context).unfocus,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: AppColors.primaryBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.pageGradient,
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: fadeAnimation,
              child: Column(
                children: [
                  buildHeader(),
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
                      child: Form(
                        key: formKey,
                        child: Column(
                          children: [
                            buildInfoBanner(),
                            SizedBox(height: 14.h),
                            buildImagePickerCard(),
                            SizedBox(height: 14.h),
                            buildSectionCard(
                              title: 'Thông tin cơ bản',
                              subtitle: 'Nhập tên, giá và mô tả thiết bị',
                              icon: Icons.inventory_2_outlined,
                              children: [
                                sectionLabel('THÔNG TIN THIẾT BỊ'),
                                SizedBox(height: 10.h),
                                buildInputField(
                                  controller: nameController,
                                  focusNode: nameFocusNode,
                                  label: 'Tên thiết bị',
                                  hint: 'Ví dụ: Máy sấy tóc, Tủ lạnh mini...',
                                  icon: Icons.build_rounded,
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty) {
                                      return 'Vui lòng nhập tên thiết bị';
                                    }
                                    if (text.length > 50) {
                                      return 'Tên thiết bị không được quá 50 ký tự';
                                    }
                                    return null;
                                  },
                                ),
                                SizedBox(height: 12.h),
                                buildInputField(
                                  controller: priceController,
                                  focusNode: priceFocusNode,
                                  label: 'Giá (VNĐ)',
                                  hint: 'Nhập giá thiết bị',
                                  icon: Icons.attach_money_rounded,
                                  keyboardType: TextInputType.number,
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty) {
                                      return 'Vui lòng nhập giá';
                                    }
                                    if (double.tryParse(text) == null) {
                                      return 'Giá phải là số hợp lệ';
                                    }
                                    return null;
                                  },
                                ),
                                SizedBox(height: 12.h),
                                buildInputField(
                                  controller: descriptionController,
                                  focusNode: descriptionFocusNode,
                                  label: 'Mô tả',
                                  hint: 'Mô tả thêm về thiết bị (không bắt buộc)',
                                  icon: Icons.description_outlined,
                                  maxLines: 4,
                                ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            buildSectionCard(
                              title: 'Phạm vi sử dụng',
                              subtitle: 'Chọn nơi gán thiết bị',
                              icon: Icons.account_tree_outlined,
                              children: [
                                sectionLabel('HƯỚNG DẪN PHÂN CẤP'),
                                SizedBox(height: 10.h),
                                buildGuideList(),
                                SizedBox(height: 6.h),
                                sectionLabel('VỊ TRÍ THIẾT BỊ'),
                                SizedBox(height: 10.h),
                                buildDropdownField(
                                  label: 'Cơ sở',
                                  hint: 'Chọn cơ sở',
                                  icon: Icons.apartment_rounded,
                                  value: selectedBranchId,
                                  loading: isLoadingBranches,
                                  items: branches
                                      .map(
                                        (branch) => DropdownMenuItem<String>(
                                          value: branch.id,
                                          child: Text(
                                            getDisplayValue(
                                              branch.data()['name'],
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) async {
                                    safeSetState(() {
                                      selectedBranchId = value;
                                      selectedRoomId = null;
                                      selectedBedId = null;
                                      rooms = [];
                                      beds = [];
                                    });

                                    if (value != null && value.isNotEmpty) {
                                      await loadRooms(value);
                                    }
                                  },
                                ),
                                SizedBox(height: 12.h),
                                buildDropdownField(
                                  label: 'Phòng',
                                  hint: selectedBranchId == null
                                      ? 'Hãy chọn cơ sở trước'
                                      : 'Chọn phòng hoặc để trống',
                                  icon: Icons.meeting_room_rounded,
                                  value: selectedRoomId ?? '',
                                  loading: isLoadingRooms,
                                  items: [
                                    const DropdownMenuItem<String>(
                                      value: '',
                                      child: Text(
                                        'Không có (thiết bị chung của chi nhánh)',
                                      ),
                                    ),
                                    ...rooms.map(
                                      (room) => DropdownMenuItem<String>(
                                        value: room.id,
                                        child: Text(
                                          getDisplayValue(room.data()['name']),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: selectedBranchId == null
                                      ? null
                                      : (value) async {
                                          safeSetState(() {
                                            selectedRoomId =
                                                (value == null || value.isEmpty)
                                                    ? null
                                                    : value;
                                            selectedBedId = null;
                                            beds = [];
                                          });

                                          if (value != null && value.isNotEmpty) {
                                            await loadBeds(value);
                                          }
                                        },
                                ),
                                SizedBox(height: 12.h),
                                buildDropdownField(
                                  label: 'Giường',
                                  hint: selectedRoomId == null
                                      ? 'Hãy chọn phòng trước'
                                      : 'Chọn giường hoặc để trống',
                                  icon: Icons.bed_rounded,
                                  value: selectedBedId ?? '',
                                  loading: isLoadingBeds,
                                  items: [
                                    const DropdownMenuItem<String>(
                                      value: '',
                                      child: Text(
                                        'Không có (thiết bị chung của phòng)',
                                      ),
                                    ),
                                    ...beds.map(
                                      (bed) => DropdownMenuItem<String>(
                                        value: bed.id,
                                        child: Text(
                                          getDisplayValue(
                                            bed.data()['name'],
                                            fallback: 'N/A',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: selectedRoomId == null
                                      ? null
                                      : (value) {
                                          safeSetState(() {
                                            selectedBedId =
                                                (value == null || value.isEmpty)
                                                    ? null
                                                    : value;
                                          });
                                        },
                                ),
                                SizedBox(height: 12.h),
                                buildDropdownField(
                                  label: 'Trạng thái',
                                  hint: 'Chọn trạng thái thiết bị',
                                  icon: Icons.settings_suggest_rounded,
                                  value: selectedStatus,
                                  loading: false,
                                  items: statuses
                                      .map(
                                        (status) => DropdownMenuItem<String>(
                                          value: status,
                                          child: Text(status),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value == null) return;
                                    safeSetState(() => selectedStatus = value);
                                  },
                                ),
                                SizedBox(height: 12.h),
                                Wrap(
                                  spacing: 8.w,
                                  runSpacing: 8.h,
                                  children: [
                                    buildStatusChip(
                                      text: selectedStatus,
                                      color: selectedStatus == 'Hoạt động'
                                          ? AppColors.success
                                          : selectedStatus == 'Hỏng'
                                              ? AppColors.error
                                              : selectedStatus == 'Đang sửa'
                                                  ? AppColors.info
                                                  : AppColors.warning,
                                      icon: selectedStatus == 'Hoạt động'
                                          ? Icons.check_circle_rounded
                                          : selectedStatus == 'Hỏng'
                                              ? Icons.cancel_rounded
                                              : selectedStatus == 'Đang sửa'
                                                  ? Icons.build_circle_rounded
                                                  : Icons.schedule_rounded,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SizedBox(height: 16.h),
                            buildSubmitButton(),
                            SizedBox(height: 12.h),
                            buildFooterNote(),
                            SizedBox(height: 12.h),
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
    );
  }
}