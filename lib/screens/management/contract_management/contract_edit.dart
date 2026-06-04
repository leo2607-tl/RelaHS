// lib/screens/management/contract_edit.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/contract_services.dart';
import 'package:image_picker/image_picker.dart';

class ContractEditScreen extends StatefulWidget {
  final String userId;
  final DocumentSnapshot<Map<String, dynamic>>? contractDoc;
  final String? extensionRequestId;
  final bool isFromExtensionApproval;

  const ContractEditScreen({
    super.key,
    required this.userId,
    this.contractDoc,
    this.extensionRequestId,
    this.isFromExtensionApproval = false,
  });

  bool get isEdit => contractDoc != null;

  @override
  State<ContractEditScreen> createState() => _ContractEditScreenState();
}

class _ContractEditScreenState extends State<ContractEditScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseStorage storage = FirebaseStorage.instance;
  final ContractServices contractServices = ContractServices();
  final ImagePicker imagePicker = ImagePicker();

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController durationYearsController = TextEditingController();

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;
  late final Animation<Offset> slideAnimation;

  bool isLoading = false;
  bool isLoadingUser = false;
  bool isLoadingBranches = false;
  bool isPickingImages = false;
  bool isUploadingImages = false;

  String selectedContractType = 'rental_contract';
  String selectedStatus = 'active';

  String? selectedBranchId;
  String? selectedBranchName;

  DateTime? selectedMoveInDate;
  DateTime? selectedEndDate;

  Map<String, dynamic>? userData;

  List<String> imageUrls = [];
  List<File> selectedImageFiles = [];

  List<Map<String, dynamic>> branches = [];

  final List<String> contractTypes = const [
    'rental_contract',
    'other_contract',
  ];

  final List<String> editableStatuses = const [
    'active',
    'expired',
    'terminated',
  ];

  bool get isRentalContract => selectedContractType == 'rental_contract';

  bool get isExtensionFlow =>
      widget.isFromExtensionApproval &&
      widget.extensionRequestId != null &&
      widget.extensionRequestId!.trim().isNotEmpty;

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String displayValue(dynamic value, {String fallback = 'N/A'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String? _resolveBranchNameById(String? branchId) {
    if (branchId == null || branchId.trim().isEmpty) return null;

    try {
      final matched = branches.firstWhere(
        (e) => (e['id'] ?? '').toString() == branchId,
      );
      final name = (matched['name'] ?? '').toString().trim();
      return name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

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

    slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    animationController.forward();
    _bindInitialData();
    _loadUser();
    _loadBranches();
  }

  @override
  void dispose() {
    animationController.dispose();
    nameController.dispose();
    descriptionController.dispose();
    durationYearsController.dispose();
    super.dispose();
  }

  void _bindInitialData() {
    if (!widget.isEdit) return;

    final data = widget.contractDoc?.data() ?? {};

    nameController.text = displayValue(data['name'], fallback: '');
    descriptionController.text = displayValue(data['description'], fallback: '');
    selectedContractType =
        displayValue(data['type'], fallback: 'rental_contract');

    final rawStatus = displayValue(data['status'], fallback: 'active');
    selectedStatus =
        editableStatuses.contains(rawStatus) ? rawStatus : 'active';

    final branchIdRaw = displayValue(data['branchId'], fallback: '');
    final branchNameRaw = displayValue(data['branchName'], fallback: '');

    selectedBranchId = branchIdRaw.isEmpty ? null : branchIdRaw;
    selectedBranchName = branchNameRaw.isEmpty ? null : branchNameRaw;

    imageUrls = List<String>.from(data['imageUrls'] ?? []);

    final moveInRaw = data['moveInDate'];
    final endRaw = data['endDate'];

    if (moveInRaw is Timestamp) {
      selectedMoveInDate = moveInRaw.toDate();
    } else if (moveInRaw is DateTime) {
      selectedMoveInDate = moveInRaw;
    }

    if (endRaw is Timestamp) {
      selectedEndDate = endRaw.toDate();
    } else if (endRaw is DateTime) {
      selectedEndDate = endRaw;
    }

    final durationYears = data['durationYears'];
    if (durationYears != null) {
      durationYearsController.text = durationYears.toString();
    }
  }

  Future<void> _loadUser() async {
    safeSetState(() => isLoadingUser = true);

    try {
      final doc = await firestore.collection('user').doc(widget.userId).get();
      safeSetState(() {
        userData = doc.data();
        isLoadingUser = false;
      });
    } catch (e) {
      safeSetState(() => isLoadingUser = false);
      _showSnackBar('Lỗi khi tải thông tin user: $e', isError: true);
    }
  }

  Future<void> _loadBranches() async {
    safeSetState(() => isLoadingBranches = true);

    try {
      final snapshot = await firestore.collection('branches').get();

      final items = snapshot.docs
          .where((doc) => doc.data()['isDeleted'] != true)
          .map((doc) {
        final data = doc.data();
        final branchName = displayValue(
          data['name'] ?? data['branchName'],
          fallback: 'Chi nhánh ${doc.id}',
        );

        return <String, dynamic>{
          'id': doc.id,
          'name': branchName,
          'data': data,
        };
      }).toList();

      items.sort(
        (a, b) => (a['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo((b['name'] ?? '').toString().toLowerCase()),
      );

      safeSetState(() {
        branches = items;
        isLoadingBranches = false;

        if (selectedBranchId != null && selectedBranchId!.trim().isNotEmpty) {
          final matched = branches.where(
            (e) => (e['id'] ?? '').toString() == selectedBranchId,
          );
          if (matched.isNotEmpty) {
            selectedBranchName = matched.first['name']?.toString();
          }
        }
      });
    } catch (e) {
      safeSetState(() => isLoadingBranches = false);
      _showSnackBar('Lỗi khi tải danh sách chi nhánh: $e', isError: true);
    }
  }

  void _onContractTypeChanged(String type) {
    if (isExtensionFlow) return;

    safeSetState(() {
      selectedContractType = type;
      if (!isRentalContract) {
        selectedMoveInDate = null;
        selectedEndDate = null;
        durationYearsController.clear();
      }
    });
  }

  String _contractTypeLabel(String type) {
    return type == 'rental_contract' ? 'Hợp đồng thuê nhà' : 'Hợp đồng khác';
  }

  Color _contractTypeColor(String type) {
    return type == 'rental_contract' ? AppColors.info : AppColors.warning;
  }

  IconData _contractTypeIcon(String type) {
    return type == 'rental_contract'
        ? Icons.home_work_outlined
        : Icons.description_outlined;
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Đang hiệu lực';
      case 'expired':
        return 'Hết hạn';
      case 'terminated':
        return 'Đã chấm dứt';
      case 'pending_extension':
        return 'Chờ gia hạn';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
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

  String _formatDate(DateTime? date) {
    if (date == null) return 'Chưa chọn';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd/$mm/$yyyy';
  }

  Future<void> _pickDate({required bool isMoveIn}) async {
    final initialDate = isMoveIn
        ? (selectedMoveInDate ?? DateTime.now())
        : (selectedEndDate ?? DateTime.now().add(const Duration(days: 365)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;

    safeSetState(() {
      if (isMoveIn) {
        selectedMoveInDate = picked;
      } else {
        selectedEndDate = picked;
      }
    });
  }

  Future<void> _pickMultipleImages() async {
    try {
      safeSetState(() => isPickingImages = true);

      final pickedFiles = await imagePicker.pickMultiImage(imageQuality: 85);

      if (pickedFiles.isEmpty) {
        safeSetState(() => isPickingImages = false);
        return;
      }

      final existingPaths = selectedImageFiles.map((e) => e.path).toSet();
      final newFiles = pickedFiles
          .map((e) => File(e.path))
          .where((file) => !existingPaths.contains(file.path))
          .toList();

      safeSetState(() {
        selectedImageFiles.addAll(newFiles);
        isPickingImages = false;
      });

      _showSnackBar('Đã chọn ${newFiles.length} ảnh mới');
    } catch (e) {
      safeSetState(() => isPickingImages = false);
      _showSnackBar('Lỗi khi chọn nhiều ảnh: $e', isError: true);
    }
  }

  Future<void> _pickSingleImageFromCamera() async {
    try {
      safeSetState(() => isPickingImages = true);

      final picked = await imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (picked == null) {
        safeSetState(() => isPickingImages = false);
        return;
      }

      final file = File(picked.path);
      final exists = selectedImageFiles.any((e) => e.path == file.path);

      safeSetState(() {
        if (!exists) selectedImageFiles.add(file);
        isPickingImages = false;
      });

      _showSnackBar(
        exists ? 'Ảnh này đã được chọn trước đó' : 'Đã thêm ảnh từ camera',
      );
    } catch (e) {
      safeSetState(() => isPickingImages = false);
      _showSnackBar('Lỗi khi chụp ảnh: $e', isError: true);
    }
  }

  void _removeSelectedFile(File file) {
    safeSetState(() {
      selectedImageFiles.removeWhere((e) => e.path == file.path);
    });
  }

  void _removeUploadedImageUrl(String url) {
    safeSetState(() {
      imageUrls.remove(url);
    });
  }

  Future<List<String>> _uploadSelectedImages() async {
    if (selectedImageFiles.isEmpty) return [];

    safeSetState(() => isUploadingImages = true);

    try {
      final List<String> uploadedUrls = [];
      final contractId =
          widget.contractDoc?.id ?? DateTime.now().millisecondsSinceEpoch.toString();

      for (int i = 0; i < selectedImageFiles.length; i++) {
        final file = selectedImageFiles[i];
        final fileName = '${DateTime.now().millisecondsSinceEpoch}_$i.jpg';

        final ref = storage.ref().child(
          'contracts/${widget.userId}/$contractId/$fileName',
        );

        await ref.putFile(
          file,
          SettableMetadata(contentType: 'image/jpeg'),
        );

        final url = await ref.getDownloadURL();
        uploadedUrls.add(url);
      }

      return uploadedUrls;
    } finally {
      safeSetState(() => isUploadingImages = false);
    }
  }

  String? _validateForm() {
    if (nameController.text.trim().isEmpty) {
      return 'Vui lòng nhập tên hợp đồng';
    }

    if (descriptionController.text.trim().isEmpty) {
      return 'Vui lòng nhập mô tả chung';
    }

    if (widget.userId.trim().isEmpty) {
      return 'Không tìm thấy user để tạo hợp đồng';
    }

    if (selectedBranchId == null || selectedBranchId!.trim().isEmpty) {
      return 'Vui lòng chọn chi nhánh';
    }

    final resolvedBranchName = _resolveBranchNameById(selectedBranchId);
    if (resolvedBranchName == null || resolvedBranchName.trim().isEmpty) {
      return 'Chi nhánh không hợp lệ';
    }

    final totalImages = imageUrls.length + selectedImageFiles.length;
    if (totalImages <= 0) {
      return 'Vui lòng thêm ít nhất 01 hình ảnh xác thực';
    }

    if (isRentalContract) {
      if (selectedMoveInDate == null) {
        return 'Vui lòng chọn ngày vào ở';
      }

      if (selectedEndDate == null) {
        return 'Vui lòng chọn ngày hết hợp đồng';
      }

      final durationYears = int.tryParse(durationYearsController.text.trim());
      if (durationYears == null || durationYears <= 0) {
        return 'Thời hạn hợp đồng phải lớn hơn 0 năm';
      }

      if (!selectedEndDate!.isAfter(selectedMoveInDate!)) {
        return 'Ngày hết hợp đồng phải sau ngày vào ở';
      }
    }

    if (isExtensionFlow && !widget.isEdit) {
      return 'Luồng chấp thuận gia hạn chỉ áp dụng cho hợp đồng cũ đang chỉnh sửa';
    }

    return null;
  }

  Future<void> _submitContract() async {
    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final validationError = _validateForm();
    if (validationError != null) {
      _showSnackBar(validationError, isError: true);
      return;
    }

    safeSetState(() => isLoading = true);

    try {
      final resolvedBranchId = selectedBranchId?.trim();
      final resolvedBranchName = _resolveBranchNameById(resolvedBranchId);

      if (resolvedBranchId == null || resolvedBranchId.isEmpty) {
        _showSnackBar('Vui lòng chọn chi nhánh', isError: true);
        return;
      }

      if (resolvedBranchName == null || resolvedBranchName.isEmpty) {
        _showSnackBar('Chi nhánh không hợp lệ hoặc chưa tải xong', isError: true);
        return;
      }

      final uploadedUrls = await _uploadSelectedImages();
      final finalImageUrls = [
        ...imageUrls,
        ...uploadedUrls,
      ];

      String contractResult;

      if (widget.isEdit) {
        contractResult = await contractServices.updateContract(
          contractId: widget.contractDoc!.id,
          data: {
            'name': nameController.text.trim(),
            'description': descriptionController.text.trim(),
            'type': selectedContractType,
            'userId': widget.userId,
            'branchId': resolvedBranchId,
            'branchName': resolvedBranchName,
            'status': selectedStatus,
            'imageUrls': finalImageUrls,
            'moveInDate': isRentalContract ? selectedMoveInDate : null,
            'endDate': isRentalContract ? selectedEndDate : null,
            'durationYears': isRentalContract
                ? int.tryParse(durationYearsController.text.trim())
                : null,
          },
        );
      } else {
        contractResult = await contractServices.createContract(
          name: nameController.text.trim(),
          description: descriptionController.text.trim(),
          type: selectedContractType,
          userId: widget.userId,
          branchId: resolvedBranchId,
          branchName: resolvedBranchName,
          status: selectedStatus,
          imageUrls: finalImageUrls,
          moveInDate: isRentalContract ? selectedMoveInDate : null,
          endDate: isRentalContract ? selectedEndDate : null,
          durationYears: isRentalContract
              ? int.tryParse(durationYearsController.text.trim())
              : null,
        );
      }

      if (!mounted) return;

      if (contractResult.startsWith('Lỗi:')) {
        _showSnackBar(contractResult, isError: true);
        return;
      }

      if (isExtensionFlow) {
        final approveResult = await contractServices.approveExtensionRequest(
          requestId: widget.extensionRequestId!,
          adminNote: 'Admin đã cập nhật hợp đồng cũ và chấp thuận yêu cầu gia hạn',
        );

        if (!mounted) return;

        if (approveResult.startsWith('Lỗi:')) {
          _showSnackBar(
            'Đã lưu hợp đồng nhưng chấp thuận yêu cầu gia hạn thất bại: $approveResult',
            isError: true,
          );
          return;
        }
      }

      safeSetState(() {
        imageUrls = finalImageUrls;
        selectedImageFiles = [];
        selectedBranchName = resolvedBranchName;
      });

      _showSnackBar(
        isExtensionFlow
            ? 'Đã cập nhật hợp đồng và chấp thuận yêu cầu gia hạn'
            : contractResult,
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Có lỗi xảy ra khi lưu hợp đồng: $e', isError: true);
    } finally {
      safeSetState(() => isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14.sp,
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
  Widget _buildHeaderBadge({
    required String text,
    required IconData icon,
    required Color color,
  }) {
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
            text,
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

  Widget _buildHeaderCard() {
    final title = isExtensionFlow
        ? 'Chấp thuận gia hạn hợp đồng'
        : (widget.isEdit ? 'Chỉnh sửa hợp đồng' : 'Tạo hợp đồng mới');

    final subtitle = isExtensionFlow
        ? 'Cập nhật hợp đồng cũ và chấp thuận yêu cầu gia hạn'
        : (widget.isEdit
            ? 'Chỉnh sửa thông tin hợp đồng hiện có'
            : 'Tạo hợp đồng mới cho user hiện tại');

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
                  color: (isExtensionFlow
                          ? AppColors.success
                          : widget.isEdit
                              ? AppColors.primary
                              : AppColors.warning)
                      .withOpacity(0.12),
                ),
                child: Icon(
                  isExtensionFlow
                      ? Icons.assignment_turned_in_outlined
                      : widget.isEdit
                          ? Icons.edit_note_rounded
                          : Icons.note_add_outlined,
                  color: isExtensionFlow
                      ? AppColors.success
                      : widget.isEdit
                          ? AppColors.primary
                          : AppColors.warning,
                  size: 22.sp,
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
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      subtitle,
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
                _buildHeaderBadge(
                  text: _contractTypeLabel(selectedContractType),
                  icon: _contractTypeIcon(selectedContractType),
                  color: _contractTypeColor(selectedContractType),
                ),
                _buildHeaderBadge(
                  text: _statusLabel(selectedStatus),
                  icon: Icons.verified_outlined,
                  color: _statusColor(selectedStatus),
                ),
                if (isExtensionFlow)
                  _buildHeaderBadge(
                    text: 'Luồng gia hạn',
                    icon: Icons.sync_alt_rounded,
                    color: AppColors.success,
                  ),
              ],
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color color,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? hintText,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      enabled: enabled,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14.sp,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(
          color: AppColors.textTertiary,
          fontSize: 13.sp,
        ),
        prefixIcon: Icon(icon, color: color, size: 20.sp),
        filled: true,
        fillColor: enabled ? AppColors.secondaryBg : AppColors.border.withOpacity(0.35),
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
          borderSide: BorderSide(color: color, width: 1.5.w),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: BorderSide(color: AppColors.error, width: 1.2.w),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: BorderSide(color: AppColors.error, width: 1.5.w),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 15.h,
        ),
      ),
      validator: validator,
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required IconData icon,
    required Color color,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
    required bool isLoading,
    String? hintText,
    String? Function(T?)? validator,
  }) {
    return DropdownButtonFormField<T>(
      value: items.any((item) => item.value == value) ? value : null,
      dropdownColor: Colors.white,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14.sp,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(icon, color: color, size: 20.sp),
        filled: true,
        fillColor: AppColors.secondaryBg,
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
          borderSide: BorderSide(color: color, width: 1.5.w),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 15.h,
        ),
      ),
      items: items,
      onChanged: isLoading ? null : onChanged,
      hint: isLoading
          ? Row(
              children: [
                SizedBox(
                  width: 16.w,
                  height: 16.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.w,
                    color: color,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  'Đang tải...',
                  style: TextStyle(fontSize: 14.sp),
                ),
              ],
            )
          : Text(
              hintText ?? 'Chọn $label',
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textTertiary,
              ),
            ),
      validator: validator,
    );
  }

  Widget _buildTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Loại hợp đồng'),
        SizedBox(height: 12.h),
        Row(
          children: contractTypes.map((type) {
            final isSelected = selectedContractType == type;
            final color = _contractTypeColor(type);

            return Expanded(
              child: GestureDetector(
                onTap: isExtensionFlow ? null : () => _onContractTypeChanged(type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: EdgeInsets.only(
                    right: type == contractTypes.first ? 6.w : 0,
                    left: type == contractTypes.last ? 6.w : 0,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 16.h,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withOpacity(0.10)
                        : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: isSelected ? color : AppColors.border,
                      width: isSelected ? 1.4.w : 1.w,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? color.withOpacity(0.10)
                            : Colors.black.withOpacity(0.03),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Opacity(
                    opacity: isExtensionFlow ? 0.75 : 1,
                    child: Column(
                      children: [
                        Container(
                          width: 42.w,
                          height: 42.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withOpacity(0.12),
                          ),
                          child: Icon(
                            _contractTypeIcon(type),
                            color: color,
                            size: 20.sp,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          _contractTypeLabel(type),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? color : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (isExtensionFlow) ...[
          SizedBox(height: 8.h),
          Text(
            'Loại hợp đồng bị khóa trong luồng chấp thuận gia hạn.',
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPickerField({
    required String label,
    required IconData icon,
    required String valueText,
    required VoidCallback? onTap,
    required Color accentColor,
    String? helperText,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 42.w,
              height: 42.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withOpacity(0.12),
              ),
              child: Icon(icon, color: accentColor, size: 20.sp),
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
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (helperText != null && helperText.trim().isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      helperText,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: accentColor,
              size: 22.sp,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    final content = isExtensionFlow
        ? 'Bạn đang chỉnh sửa hợp đồng cũ từ một yêu cầu gia hạn đã được xác nhận.'
        : 'Admin tạo hoặc chỉnh sửa hợp đồng cho user hiện tại. Hợp đồng bắt buộc gắn với chi nhánh.';

    return Container(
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
              color: AppColors.primary.withOpacity(0.12),
            ),
            child: Icon(
              isExtensionFlow
                  ? Icons.assignment_turned_in_outlined
                  : (widget.isEdit
                      ? Icons.edit_note_rounded
                      : Icons.playlist_add_circle_outlined),
              color: AppColors.primary,
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              content,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfoCard() {
    return _buildSectionCard(
      children: [
        _buildSectionTitle('Người được gán hợp đồng'),
        SizedBox(height: 12.h),
        if (isLoadingUser)
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 18.w,
                  height: 18.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2.w,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  'Đang tải thông tin user...',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          _buildInfoTile(
            icon: Icons.person_outline_rounded,
            label: 'Thông tin user',
            color: AppColors.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayValue(userData?['name'], fallback: 'Không có tên'),
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  displayValue(userData?['email'], fallback: 'Không có email'),
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'User ID: ${widget.userId}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGuideCard() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGuideItem(
            'Chi nhánh',
            'Bắt buộc chọn từ dữ liệu Firebase để xác định hợp đồng thuộc chi nhánh nào.',
          ),
          SizedBox(height: 8.h),
          _buildGuideItem(
            'Trạng thái',
            'Không cho chọn tay trạng thái chờ gia hạn. Trạng thái này chỉ đến từ luồng yêu cầu gia hạn.',
          ),
          SizedBox(height: 8.h),
          _buildGuideItem(
            'Luồng gia hạn',
            isExtensionFlow
                ? 'Sau khi lưu hợp đồng thành công, hệ thống sẽ tự chấp thuận form gia hạn hiện tại.'
                : 'Nếu đi từ request gia hạn đã xác nhận, form này sẽ dùng để cập nhật hợp đồng cũ.',
          ),
        ],
      ),
    );
  }

  Widget _buildGuideItem(String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.check_circle_rounded,
          size: 16.sp,
          color: AppColors.primary,
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.sp,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextSpan(text: desc),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImageSection() {
    final totalImages = imageUrls.length + selectedImageFiles.length;

    return _buildSectionCard(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildSectionTitle('Hình ảnh xác thực'),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999.r),
                border: Border.all(color: AppColors.info.withOpacity(0.22)),
              ),
              child: Text(
                '$totalImages ảnh',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.info,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50.h,
                child: ElevatedButton.icon(
                  onPressed: isPickingImages ? null : _pickMultipleImages,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18.r),
                    ),
                  ),
                  icon: Icon(
                    Icons.photo_library_outlined,
                    color: Colors.white,
                    size: 18.sp,
                  ),
                  label: Text(
                    'Chọn từ thư viện',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: SizedBox(
                height: 50.h,
                child: ElevatedButton.icon(
                  onPressed: isPickingImages ? null : _pickSingleImageFromCamera,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.warning,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18.r),
                    ),
                  ),
                  icon: Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white,
                    size: 18.sp,
                  ),
                  label: Text(
                    'Chụp ảnh',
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
        SizedBox(height: 12.h),
        if (isUploadingImages)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 18.w,
                  height: 18.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2.w,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  'Đang tải ảnh lên...',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        if (totalImages == 0 && !isUploadingImages)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'Chưa có ảnh nào được chọn. Vui lòng thêm ít nhất 01 ảnh xác thực.',
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ),
        if (imageUrls.isNotEmpty) ...[
          SizedBox(height: 14.h),
          Text(
            'Ảnh hiện có',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 10.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: imageUrls.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10.w,
              mainAxisSpacing: 10.h,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) {
              final url = imageUrls[index];
              return _buildNetworkImageCard(url: url);
            },
          ),
        ],
        if (selectedImageFiles.isNotEmpty) ...[
          SizedBox(height: 14.h),
          Text(
            'Ảnh mới đã chọn',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 10.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: selectedImageFiles.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10.w,
              mainAxisSpacing: 10.h,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) {
              final file = selectedImageFiles[index];
              return _buildLocalImageCard(file: file);
            },
          ),
        ],
      ],
    );
  }

  Widget _buildNetworkImageCard({required String url}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        color: AppColors.secondaryBg,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Center(
              child: Icon(
                Icons.broken_image_outlined,
                color: AppColors.textTertiary,
                size: 26.sp,
              ),
            ),
          ),
          Positioned(
            right: 6.w,
            top: 6.h,
            child: GestureDetector(
              onTap: () => _removeUploadedImageUrl(url),
              child: Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 16.sp,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocalImageCard({required File file}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border),
        color: AppColors.secondaryBg,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.file(file, fit: BoxFit.cover),
          Positioned(
            right: 6.w,
            top: 6.h,
            child: GestureDetector(
              onTap: () => _removeSelectedFile(file),
              child: Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 16.sp,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    final title = isLoading
        ? 'Đang xử lý...'
        : isExtensionFlow
            ? 'Lưu và chấp thuận gia hạn'
            : widget.isEdit
                ? 'Cập nhật hợp đồng'
                : 'Tạo hợp đồng';

    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : _submitContract,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.55),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
        ),
        icon: isLoading
            ? SizedBox(
                width: 18.w,
                height: 18.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                isExtensionFlow
                    ? Icons.assignment_turned_in_outlined
                    : widget.isEdit
                        ? Icons.save_outlined
                        : Icons.add_task_outlined,
                color: Colors.white,
                size: 20.sp,
              ),
        label: Text(
          title,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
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
                  opacity: fadeAnimation,
                  child: SlideTransition(
                    position: slideAnimation,
                    child: Column(
                      children: [
                        _buildHeaderCard(),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                            child: Form(
                              key: formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildInfoCard(),
                                  SizedBox(height: 14.h),
                                  _buildUserInfoCard(),
                                  SizedBox(height: 14.h),
                                  _buildSectionCard(
                                    children: [
                                      _buildTypeSelector(),
                                    ],
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildSectionCard(
                                    children: [
                                      _buildSectionTitle('Thông tin hợp đồng'),
                                      SizedBox(height: 12.h),
                                      _buildGuideCard(),
                                      SizedBox(height: 14.h),
                                      _buildTextField(
                                        controller: nameController,
                                        label: 'Tên hợp đồng',
                                        icon: Icons.badge_outlined,
                                        color: AppColors.primary,
                                        validator: (value) {
                                          if (value == null || value.trim().isEmpty) {
                                            return 'Vui lòng nhập tên hợp đồng';
                                          }
                                          return null;
                                        },
                                      ),
                                      SizedBox(height: 14.h),
                                      _buildTextField(
                                        controller: descriptionController,
                                        label: 'Mô tả chung',
                                        icon: Icons.description_outlined,
                                        color: AppColors.info,
                                        maxLines: 4,
                                        validator: (value) {
                                          if (value == null || value.trim().isEmpty) {
                                            return 'Vui lòng nhập mô tả hợp đồng';
                                          }
                                          return null;
                                        },
                                      ),
                                      SizedBox(height: 14.h),
                                      _buildDropdownField<String>(
                                        label: 'Chi nhánh',
                                        icon: Icons.apartment_outlined,
                                        color: AppColors.warning,
                                        value: selectedBranchId,
                                        items: branches.map((branch) {
                                          return DropdownMenuItem<String>(
                                            value: (branch['id'] ?? '').toString(),
                                            child: Text(
                                              (branch['name'] ?? 'Không rõ chi nhánh')
                                                  .toString(),
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (value) {
                                          if (value == null || value.trim().isEmpty) {
                                            return;
                                          }

                                          safeSetState(() {
                                            selectedBranchId = value;
                                            selectedBranchName =
                                                _resolveBranchNameById(value);
                                          });
                                        },
                                        isLoading: isLoadingBranches,
                                        hintText: 'Chọn chi nhánh từ hệ thống',
                                        validator: (value) {
                                          if (value == null ||
                                              value.toString().trim().isEmpty) {
                                            return 'Vui lòng chọn chi nhánh';
                                          }
                                          return null;
                                        },
                                      ),
                                      SizedBox(height: 14.h),
                                      _buildDropdownField<String>(
                                        label: 'Trạng thái',
                                        icon: Icons.settings_suggest_outlined,
                                        color: AppColors.success,
                                        value: selectedStatus,
                                        items: editableStatuses.map((status) {
                                          return DropdownMenuItem<String>(
                                            value: status,
                                            child: Text(_statusLabel(status)),
                                          );
                                        }).toList(),
                                        onChanged: (value) {
                                          safeSetState(() {
                                            selectedStatus = value ?? 'active';
                                          });
                                        },
                                        isLoading: false,
                                        validator: (value) {
                                          if (value == null ||
                                              value.toString().trim().isEmpty) {
                                            return 'Vui lòng chọn trạng thái';
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                  if (isRentalContract) ...[
                                    SizedBox(height: 14.h),
                                    _buildSectionCard(
                                      children: [
                                        _buildSectionTitle('Thời hạn thuê nhà'),
                                        SizedBox(height: 12.h),
                                        _buildPickerField(
                                          label: 'Ngày vào ở',
                                          icon: Icons.login_outlined,
                                          valueText: _formatDate(selectedMoveInDate),
                                          helperText:
                                              'Ngày bắt đầu hiệu lực cho bên thuê vào ở',
                                          accentColor: AppColors.info,
                                          onTap: () => _pickDate(isMoveIn: true),
                                        ),
                                        SizedBox(height: 12.h),
                                        _buildPickerField(
                                          label: 'Ngày hết hợp đồng',
                                          icon: Icons.event_busy_outlined,
                                          valueText: _formatDate(selectedEndDate),
                                          helperText:
                                              'Ngày hết hiệu lực của hợp đồng thuê nhà',
                                          accentColor: AppColors.warning,
                                          onTap: () => _pickDate(isMoveIn: false),
                                        ),
                                        SizedBox(height: 14.h),
                                        _buildTextField(
                                          controller: durationYearsController,
                                          label: 'Thời hạn hợp đồng (năm)',
                                          icon: Icons.timelapse_outlined,
                                          color: AppColors.primary,
                                          keyboardType: TextInputType.number,
                                          validator: (value) {
                                            if (!isRentalContract) return null;
                                            if (value == null || value.trim().isEmpty) {
                                              return 'Vui lòng nhập thời hạn hợp đồng';
                                            }
                                            final parsed = int.tryParse(value.trim());
                                            if (parsed == null || parsed <= 0) {
                                              return 'Thời hạn hợp đồng phải lớn hơn 0';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                  SizedBox(height: 14.h),
                                  _buildImageSection(),
                                  SizedBox(height: 18.h),
                                  _buildSubmitButton(),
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
            if (isLoading) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }
}