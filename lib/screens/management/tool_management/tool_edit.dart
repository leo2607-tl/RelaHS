import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/tool_services.dart';

class ToolEditScreen extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> toolDoc;

  const ToolEditScreen({
    super.key,
    required this.toolDoc,
  });

  @override
  State<ToolEditScreen> createState() => _ToolEditScreenState();
}

class _ToolEditScreenState extends State<ToolEditScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _imagePicker = ImagePicker();
  final ToolServices _toolServices = ToolServices();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  File? _imageFile;
  String _currentImageUrl = '';

  bool _isLoading = false;
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _branches = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _rooms = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _beds = [];

  String? _selectedBranchId;
  String? _selectedRoomId;
  String? _selectedBedId;
  String? _selectedStatus;

  bool _isLoadingBranches = false;
  bool _isLoadingRooms = false;
  bool _isLoadingBeds = false;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  StreamSubscription<TaskSnapshot>? _uploadSubscription;

  final List<String> _statuses = const [
    'Hoạt động',
    'Đang chờ sửa',
    'Đang sửa',
    'Hỏng',
  ];

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String _displayValue(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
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
    _bindInitialData();
    _loadBranches();
  }

  void _bindInitialData() {
    final data = widget.toolDoc.data() ?? {};

    _nameController.text = _displayValue(data['name']);
    _priceController.text = data['price'] != null ? '${data['price']}' : '';
    _descriptionController.text = _displayValue(data['description']);
    _selectedBranchId = data['branchId']?.toString();
    _selectedRoomId = data['roomId']?.toString();
    _selectedBedId = data['bedId']?.toString();
    _selectedStatus = _displayValue(data['status'], fallback: 'Hoạt động');
    _currentImageUrl = _displayValue(data['imgUrl']);

    if (_selectedRoomId == 'null' || _selectedRoomId == '') {
      _selectedRoomId = null;
    }

    if (_selectedBedId == 'null' || _selectedBedId == '') {
      _selectedBedId = null;
    }
  }

  @override
  void dispose() {
    _uploadSubscription?.cancel();
    _animationController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    _safeSetState(() => _isLoadingBranches = true);

    try {
      final snapshot = await _firestore.collection('branches').get();

      final sortedDocs = snapshot.docs.toList()
        ..sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          return (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
        });

      _safeSetState(() {
        _branches = sortedDocs;
        _isLoadingBranches = false;
      });

      if (_selectedBranchId != null && _selectedBranchId!.isNotEmpty) {
        await _loadRooms(_selectedBranchId!, keepSelectedRoom: true);
      }
    } catch (e) {
      _safeSetState(() => _isLoadingBranches = false);
      _showSnackBar('Lỗi khi tải danh sách cơ sở: $e', isError: true);
    }
  }

  Future<void> _loadRooms(
    String branchId, {
    bool keepSelectedRoom = false,
  }) async {
    final oldRoomId = _selectedRoomId;

    _safeSetState(() {
      _isLoadingRooms = true;
      _rooms = [];
      if (!keepSelectedRoom) {
        _selectedRoomId = null;
      }
      _selectedBedId = null;
      _beds = [];
    });

    try {
      final snapshot = await _firestore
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

      _safeSetState(() {
        _rooms = sortedDocs;
        _isLoadingRooms = false;

        if (keepSelectedRoom) {
          final exists = _rooms.any((room) => room.id == oldRoomId);
          _selectedRoomId = exists ? oldRoomId : null;
        }
      });

      if (_selectedRoomId != null && _selectedRoomId!.isNotEmpty) {
        await _loadBeds(_selectedRoomId!, keepSelectedBed: true);
      }
    } catch (e) {
      _safeSetState(() => _isLoadingRooms = false);
      _showSnackBar('Lỗi khi tải danh sách phòng: $e', isError: true);
    }
  }

  Future<void> _loadBeds(
    String roomId, {
    bool keepSelectedBed = false,
  }) async {
    final oldBedId = _selectedBedId;

    _safeSetState(() {
      _isLoadingBeds = true;
      _beds = [];
      if (!keepSelectedBed) {
        _selectedBedId = null;
      }
    });

    try {
      final snapshot = await _firestore
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();

      final sortedDocs = snapshot.docs.toList()
        ..sort((a, b) {
          final aData = a.data();
          final bData = b.data();
          return (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
        });

      _safeSetState(() {
        _beds = sortedDocs;
        _isLoadingBeds = false;

        if (keepSelectedBed) {
          final exists = _beds.any((bed) => bed.id == oldBedId);
          _selectedBedId = exists ? oldBedId : null;
        }
      });
    } catch (e) {
      _safeSetState(() => _isLoadingBeds = false);
      _showSnackBar('Lỗi khi tải danh sách giường: $e', isError: true);
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );

      if (pickedFile == null) return;

      _safeSetState(() {
        _imageFile = File(pickedFile.path);
      });
    } catch (e) {
      _showSnackBar('Lỗi khi chọn ảnh: $e', isError: true);
    }
  }

  Future<String?> _uploadImage() async {
    if (_imageFile == null) return _currentImageUrl;

    _safeSetState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      final fileName = 'tools/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage.ref().child(fileName);
      final uploadTask = storageRef.putFile(_imageFile!);

      _uploadSubscription?.cancel();
      _uploadSubscription = uploadTask.snapshotEvents.listen((snapshot) {
        final total = snapshot.totalBytes;
        if (total <= 0) return;
        final progress = snapshot.bytesTransferred / total;
        _safeSetState(() {
          _uploadProgress = progress;
        });
      });

      await uploadTask;
      final downloadUrl = await storageRef.getDownloadURL();

      _safeSetState(() {
        _isUploading = false;
      });

      return downloadUrl;
    } catch (e) {
      _safeSetState(() {
        _isUploading = false;
      });
      _showSnackBar('Lỗi khi tải ảnh lên: $e', isError: true);
      return null;
    }
  }

  Future<void> _updateTool() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    if (_selectedBranchId == null || _selectedBranchId!.trim().isEmpty) {
      _showSnackBar('Vui lòng chọn cơ sở', isError: true);
      return;
    }

    _safeSetState(() => _isLoading = true);

    try {
      String? imageUrl = _currentImageUrl;
      if (_imageFile != null) {
        imageUrl = await _uploadImage();
      }

      final result = await _toolServices.updateTool(
        toolId: widget.toolDoc.id,
        data: {
          'name': _nameController.text.trim(),
          'price': double.parse(_priceController.text.trim()),
          'branchId': _selectedBranchId,
          'roomId': (_selectedRoomId == null || _selectedRoomId!.isEmpty)
              ? null
              : _selectedRoomId,
          'bedId': (_selectedRoomId == null || _selectedRoomId!.isEmpty)
              ? null
              : ((_selectedBedId == null || _selectedBedId!.isEmpty)
                  ? null
                  : _selectedBedId),
          'status': _selectedStatus ?? 'Hoạt động',
          'description': _descriptionController.text.trim(),
          'imgUrl': imageUrl ?? '',
        },
      );

      if (!mounted) return;

      if (result.startsWith('Lỗi:')) {
        _showSnackBar(result, isError: true);
        return;
      }

      _showSnackBar(result, isError: false);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Có lỗi xảy ra: $e', isError: true);
    } finally {
      _safeSetState(() => _isLoading = false);
    }
  }

  void _removeSelectedImage() {
    _safeSetState(() {
      _imageFile = null;
      _currentImageUrl = '';
    });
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

  Color _statusColor(String status) {
    switch (status) {
      case 'Hoạt động':
        return AppColors.success;
      case 'Đang chờ sửa':
        return AppColors.warning;
      case 'Đang sửa':
        return AppColors.info;
      case 'Hỏng':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Hoạt động':
        return Icons.check_circle_rounded;
      case 'Đang chờ sửa':
        return Icons.schedule_rounded;
      case 'Đang sửa':
        return Icons.build_circle_rounded;
      case 'Hỏng':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }


  Widget _buildHeaderCard() {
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
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.info.withOpacity(0.12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.info.withOpacity(0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              Icons.handyman_rounded,
              color: AppColors.info,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chỉnh sửa thiết bị',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _nameController.text.trim().isEmpty
                      ? 'Cập nhật thông tin tool'
                      : _nameController.text.trim(),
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

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: 4.h),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGuideCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: AppColors.primary.withOpacity(0.14),
        ),
      ),
      child: Column(
        children: [
          _buildGuideItem('Chỉ chọn cơ sở', 'Thiết bị chung của chi nhánh'),
          SizedBox(height: 10.h),
          _buildGuideItem('Chọn cơ sở + phòng', 'Thiết bị chung của phòng'),
          SizedBox(height: 10.h),
          _buildGuideItem(
            'Chọn cơ sở + phòng + giường',
            'Thiết bị riêng của giường',
          ),
        ],
      ),
    );
  }

  Widget _buildGuideItem(String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22.w,
          height: 22.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.12),
          ),
          child: Icon(
            Icons.check_rounded,
            size: 14.sp,
            color: AppColors.primary,
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5.sp,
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

  Widget _buildStatusChip(String status) {
    final color = _statusColor(status);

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
          Icon(_statusIcon(status), color: color, size: 14.sp),
          SizedBox(width: 6.w),
          Text(
            status,
            style: TextStyle(
              fontSize: 11.5.sp,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePicker() {
    final hasPreview = _imageFile != null || _currentImageUrl.isNotEmpty;

    return _buildSectionCard(
      children: [
        _buildSectionTitle(
          'Hình ảnh thiết bị',
          subtitle: 'Có thể thay ảnh mới hoặc xóa ảnh hiện tại.',
        ),
        SizedBox(height: 14.h),
        GestureDetector(
          onTap: _isUploading ? null : _pickImage,
          child: Container(
            width: double.infinity,
            height: 220.h,
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(
                color: hasPreview ? AppColors.primary : AppColors.border,
                width: 1.5,
              ),
            ),
            child: hasPreview
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(22.r),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_imageFile != null)
                          Image.file(_imageFile!, fit: BoxFit.cover)
                        else
                          Image.network(
                            _currentImageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) {
                              return Container(
                                color: AppColors.secondaryBg,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 56.sp,
                                  color: AppColors.textTertiary,
                                ),
                              );
                            },
                          ),
                        Positioned(
                          top: 12.h,
                          right: 12.w,
                          child: Row(
                            children: [
                              _buildImageActionButton(
                                icon: Icons.photo_library_outlined,
                                onTap: _pickImage,
                              ),
                              SizedBox(width: 8.w),
                              _buildImageActionButton(
                                icon: Icons.close_rounded,
                                color: AppColors.error,
                                onTap: _removeSelectedImage,
                              ),
                            ],
                          ),
                        ),
                        if (_isUploading)
                          Container(
                            color: Colors.black.withOpacity(0.45),
                            child: Center(
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18.w,
                                  vertical: 16.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.16),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 48.w,
                                      height: 48.w,
                                      child: CircularProgressIndicator(
                                        value: _uploadProgress,
                                        strokeWidth: 4,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 12.h),
                                    Text(
                                      'Đang tải ảnh ${(100 * _uploadProgress).toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.sp,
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
                        width: 64.w,
                        height: 64.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withOpacity(0.10),
                        ),
                        child: Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 30.sp,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Chọn ảnh thiết bị',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Ảnh là tùy chọn, chạm để chọn từ thư viện',
                        style: TextStyle(
                          fontSize: 12.sp,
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

  Widget _buildImageActionButton({
    required IconData icon,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999.r),
      child: Container(
        width: 34.w,
        height: 34.w,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.48),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: color, size: 18.sp),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14.sp,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
        ),
        prefixIcon: Icon(icon, color: AppColors.primary, size: 20.sp),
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
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: const BorderSide(color: AppColors.error, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 15.h,
        ),
      ),
      validator: validator,
    );
  }

  Widget _buildDropdownField({
    required String label,
    required IconData icon,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
    required bool isLoading,
  }) {
    return DropdownButtonFormField<String>(
      value: items.any((item) => item.value == value) ? value : null,
      dropdownColor: Colors.white,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14.sp,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
        ),
        prefixIcon: Icon(icon, color: AppColors.primary, size: 20.sp),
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
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 15.h,
        ),
      ),
      items: isLoading ? [] : items,
      onChanged: isLoading ? null : onChanged,
      hint: isLoading
          ? Row(
              children: [
                SizedBox(
                  width: 16.w,
                  height: 16.w,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 10.w),
                Text(
                  'Đang tải...',
                  style: TextStyle(fontSize: 13.sp),
                ),
              ],
            )
          : Text(
              'Chọn $label',
              style: TextStyle(fontSize: 13.sp),
            ),
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: AppColors.textSecondary,
        size: 22.sp,
      ),
    );
  }

  Widget _buildUpdateButton() {
    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _updateTool,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
        ),
        icon: _isLoading
            ? SizedBox(
                width: 20.w,
                height: 20.w,
                child: const CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.6,
                ),
              )
            : Icon(
                Icons.save_outlined,
                size: 20.sp,
                color: Colors.white,
              ),
        label: Text(
          _isLoading ? 'Đang lưu...' : 'Lưu thay đổi',
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentStatus = _selectedStatus ?? 'Hoạt động';

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: Container(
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
                    _buildHeaderCard(),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Trạng thái hiện tại',
                                    subtitle:
                                        'Cập nhật thông tin thiết bị và vị trí hiển thị.',
                                  ),
                                  SizedBox(height: 12.h),
                                  _buildStatusChip(currentStatus),
                                  SizedBox(height: 12.h),
                                  Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.all(14.w),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(18.r),
                                      border: Border.all(
                                        color:
                                            AppColors.primary.withOpacity(0.14),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 38.w,
                                          height: 38.w,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppColors.primary
                                                .withOpacity(0.12),
                                          ),
                                          child: Icon(
                                            Icons.info_outline_rounded,
                                            color: AppColors.primary,
                                            size: 18.sp,
                                          ),
                                        ),
                                        SizedBox(width: 10.w),
                                        Expanded(
                                          child: Text(
                                            'Bạn có thể sửa thiết bị theo 3 cấp: chi nhánh, phòng hoặc giường. Khi đổi chi nhánh, phòng và giường sẽ được cập nhật lại theo dữ liệu hợp lệ.',
                                            style: TextStyle(
                                              fontSize: 12.5.sp,
                                              color: AppColors.textSecondary,
                                              height: 1.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              _buildImagePicker(),
                              SizedBox(height: 14.h),
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Thông tin thiết bị',
                                    subtitle:
                                        'Tên, giá và mô tả hiển thị của tool.',
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildTextField(
                                    controller: _nameController,
                                    label: 'Tên thiết bị',
                                    icon: Icons.build_rounded,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Vui lòng nhập tên thiết bị';
                                      }
                                      if (value.trim().length > 50) {
                                        return 'Tên thiết bị không được quá 50 ký tự';
                                      }
                                      return null;
                                    },
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildTextField(
                                    controller: _priceController,
                                    label: 'Giá (VNĐ)',
                                    icon: Icons.payments_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Vui lòng nhập giá';
                                      }
                                      if (double.tryParse(value.trim()) ==
                                          null) {
                                        return 'Giá phải là số';
                                      }
                                      return null;
                                    },
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildTextField(
                                    controller: _descriptionController,
                                    label: 'Mô tả',
                                    icon: Icons.description_outlined,
                                    maxLines: 4,
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              _buildSectionCard(
                                children: [
                                  _buildSectionTitle(
                                    'Phạm vi thiết bị',
                                    subtitle:
                                        'Chọn đúng cấp quản lý để tránh lệch vị trí.',
                                  ),
                                  SizedBox(height: 12.h),
                                  _buildGuideCard(),
                                  SizedBox(height: 14.h),
                                  _buildDropdownField(
                                    label: 'Cơ sở',
                                    icon: Icons.business_rounded,
                                    value: _selectedBranchId,
                                    items: _branches.map((branch) {
                                      final data = branch.data();
                                      return DropdownMenuItem<String>(
                                        value: branch.id,
                                        child: Text(
                                          _displayValue(
                                            data['name'],
                                            fallback: 'N/A',
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      _safeSetState(() {
                                        _selectedBranchId = value;
                                        _selectedRoomId = null;
                                        _selectedBedId = null;
                                        _rooms = [];
                                        _beds = [];
                                      });

                                      if (value != null && value.isNotEmpty) {
                                        _loadRooms(value);
                                      }
                                    },
                                    isLoading: _isLoadingBranches,
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildDropdownField(
                                    label: 'Phòng',
                                    icon: Icons.meeting_room_rounded,
                                    value: _selectedRoomId ?? '',
                                    items: [
                                      const DropdownMenuItem<String>(
                                        value: '',
                                        child: Text(
                                          'Không có (thiết bị chung của chi nhánh)',
                                        ),
                                      ),
                                      ..._rooms.map((room) {
                                        final data = room.data();
                                        return DropdownMenuItem<String>(
                                          value: room.id,
                                          child: Text(
                                            _displayValue(
                                              data['name'],
                                              fallback: 'N/A',
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                    onChanged: _selectedBranchId == null
                                        ? null
                                        : (value) {
                                            _safeSetState(() {
                                              _selectedRoomId = (value == null ||
                                                      value.isEmpty)
                                                  ? null
                                                  : value;
                                              _selectedBedId = null;
                                              _beds = [];
                                            });

                                            if (value != null &&
                                                value.isNotEmpty) {
                                              _loadBeds(value);
                                            }
                                          },
                                    isLoading: _isLoadingRooms,
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildDropdownField(
                                    label: 'Giường',
                                    icon: Icons.bed_outlined,
                                    value: _selectedBedId ?? '',
                                    items: [
                                      const DropdownMenuItem<String>(
                                        value: '',
                                        child: Text(
                                          'Không có (thiết bị chung của phòng)',
                                        ),
                                      ),
                                      ..._beds.map((bed) {
                                        final data = bed.data();
                                        return DropdownMenuItem<String>(
                                          value: bed.id,
                                          child: Text(
                                            _displayValue(
                                              data['name'],
                                              fallback: 'N/A',
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                    onChanged: (_selectedRoomId == null ||
                                            _selectedRoomId!.isEmpty)
                                        ? null
                                        : (value) {
                                            _safeSetState(() {
                                              _selectedBedId = (value == null ||
                                                      value.isEmpty)
                                                  ? null
                                                  : value;
                                            });
                                          },
                                    isLoading: _isLoadingBeds,
                                  ),
                                  SizedBox(height: 14.h),
                                  _buildDropdownField(
                                    label: 'Trạng thái',
                                    icon: Icons.settings_suggest_rounded,
                                    value: _selectedStatus,
                                    items: _statuses.map((status) {
                                      return DropdownMenuItem<String>(
                                        value: status,
                                        child: Text(status),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      _safeSetState(() {
                                        _selectedStatus = value;
                                      });
                                    },
                                    isLoading: false,
                                  ),
                                ],
                              ),
                              SizedBox(height: 18.h),
                              _buildUpdateButton(),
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
      ),
    );
  }
}