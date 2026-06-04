import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/branch_management/room_management/bed_management/bed_detail.dart';
import 'package:homestay/screens/management/branch_management/room_management/bed_management/bed_edit.dart';
import 'package:homestay/services/bed_services.dart';
import 'package:homestay/services/require_services.dart';
import 'package:shimmer/shimmer.dart';

class BedManagementScreen extends StatefulWidget {
  final String roomId;
  final String branchId;

  const BedManagementScreen({
    super.key,
    required this.roomId,
    required this.branchId,
  });

  @override
  State<BedManagementScreen> createState() => _BedManagementScreenState();
}

class _BedManagementScreenState extends State<BedManagementScreen>
    with SingleTickerProviderStateMixin {
  final BedService _bedService = BedService();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  String _selectedStatus = 'Tất cả';
  String _sortBy = 'name';
  bool _sortAscending = true;

  bool _isAdmin = false;
  String _currentUserId = '';
  String _currentUserName = '';
  String _branchName = '';
  String _roomName = '';

  Timer? _debounce;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;

  static const List<String> _statusOptions = [
    'Tất cả',
    'Trống',
    'Đã thuê',
  ];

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

    _searchFocusNode.addListener(_safeRefresh);
    _searchController.addListener(_safeRefresh);

    unawaited(_loadCurrentUser());
    _animationController.forward();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocusNode.removeListener(_safeRefresh);
    _searchController.removeListener(_safeRefresh);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  void _safeRefresh() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _loadCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final db = FirebaseFirestore.instance;

    try {
      final results = await Future.wait([
        db.collection('user').doc(user.uid).get(),
        db.collection('branches').doc(widget.branchId).get(),
        db.collection('rooms').doc(widget.roomId).get(),
      ]);

      if (!mounted) return;

      final userData = results[0].data();
      final branchData = results[1].data();
      final roomData = results[2].data();

      _safeSetState(() {
        _isAdmin = userData?['isAdmin'] == true;
        _currentUserId = user.uid;
        _currentUserName = (userData?['name'] ?? '').toString().trim();
        _branchName = (branchData?['name'] ?? '').toString().trim();
        _roomName = (roomData?['name'] ?? '').toString().trim();
      });
    } catch (e) {
      debugPrint('Error loading user info: $e');
    }
  }

  String _removeDiacritics(String str) {
    const withDiacritics =
        'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệđìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆĐÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴ';
    const withoutDiacritics =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeediiiiiooooooooooooooooouuuuuuuuuuuyyyyyAAAAAAAAAAAAAAAAAEEEEEEEEEEEDIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYY';

    String result = str;
    for (int i = 0; i < withDiacritics.length; i++) {
      result = result.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return result;
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      _safeSetState(() {
        _searchQuery = value.trim();
      });
    });
  }

  Future<void> _navigateToEdit({DocumentSnapshot? bed}) async {
    if (!_isAdmin || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BedEditScreen(
          bed: bed,
          roomId: widget.roomId,
          branchId: widget.branchId,
        ),
      ),
    );

    if (!mounted) return;
    _safeRefresh();
  }

  Future<void> _navigateToDetail({
    required DocumentSnapshot bed,
  }) async {
    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BedDetailScreen(
          bed: bed,
          bedId: bed.id,
          roomId: widget.roomId,
          branchId: widget.branchId,
        ),
      ),
    );

    if (!mounted) return;
    _safeRefresh();
  }

  Future<void> _handleRefresh() async {
    if (!mounted) return;
    _safeRefresh();
    await Future.delayed(const Duration(milliseconds: 250));
  }

  List<QueryDocumentSnapshot> _filterAndSortBeds(
    List<QueryDocumentSnapshot> beds,
  ) {
    List<QueryDocumentSnapshot> filtered = List.from(beds);

    if (_searchQuery.isNotEmpty) {
      final normalizedQuery =
          _removeDiacritics(_searchQuery.toLowerCase()).trim();

      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final bedName = _removeDiacritics(
          (data['name'] ?? '').toString().toLowerCase(),
        );
        final bedCode = _removeDiacritics(
          (data['bedCode'] ?? '').toString().toLowerCase(),
        );
        final description = _removeDiacritics(
          (data['description'] ?? '').toString().toLowerCase(),
        );

        return bedName.contains(normalizedQuery) ||
            bedCode.contains(normalizedQuery) ||
            description.contains(normalizedQuery);
      }).toList();
    }

    if (_selectedStatus != 'Tất cả') {
      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return (data['status'] ?? '').toString() == _selectedStatus;
      }).toList();
    }

    filtered.sort((a, b) {
      final dataA = a.data() as Map<String, dynamic>;
      final dataB = b.data() as Map<String, dynamic>;

      int comparison = 0;

      switch (_sortBy) {
        case 'bedCode':
          comparison = (dataA['bedCode'] ?? '')
              .toString()
              .toLowerCase()
              .compareTo((dataB['bedCode'] ?? '').toString().toLowerCase());
          break;
        case 'price':
          comparison =
              (dataA['price'] ?? 0).compareTo(dataB['price'] ?? 0);
          break;
        case 'status':
          comparison = (dataA['status'] ?? '')
              .toString()
              .toLowerCase()
              .compareTo((dataB['status'] ?? '').toString().toLowerCase());
          break;
        case 'name':
        default:
          comparison = (dataA['name'] ?? '')
              .toString()
              .toLowerCase()
              .compareTo((dataB['name'] ?? '').toString().toLowerCase());
      }

      return _sortAscending ? comparison : -comparison;
    });

    return filtered;
  }

Map<String, dynamic> _calculateStatistics(
  List<QueryDocumentSnapshot> beds,
) {
  final total = beds.length;

  final available = beds.where((doc) {
    final data = doc.data() as Map<String, dynamic>;
    return (data['status'] ?? 'Trống') == 'Trống';
  }).length;

  final rented = beds.where((doc) {
    final data = doc.data() as Map<String, dynamic>;
    return (data['status'] ?? 'Trống') == 'Đã thuê';
  }).length;


  final totalRevenue = beds.fold<double>(0.0, (sum, doc) {
    final data = doc.data() as Map<String, dynamic>;
    if ((data['status'] ?? 'Trống') == 'Đã thuê') {
      final price = data['price'] ?? 0.0;
      if (price is num) return sum + price.toDouble();
    }
    return sum;
  });

  return {
    'total': total,
    'available': available,
    'rented': rented,
    'revenue': totalRevenue,
  };
}

  Color _statusColor(String status) {
    final normalized = status.toLowerCase();
    if (normalized == 'trống') return AppColors.success;
    if (normalized == 'Đã thuê') return AppColors.error;
    return AppColors.textSecondary;
  }

  IconData _statusIcon(String status) {
    final normalized = status.toLowerCase();
    if (normalized == 'trống') return Icons.check_circle_rounded;
    if (normalized == 'Đã thuê') return Icons.person_rounded;
    return Icons.help_outline_rounded;
  }

  String _sortLabel() {
    switch (_sortBy) {
      case 'bedCode':
        return 'Mã giường';
      case 'price':
        return 'Giá thuê';
      case 'status':
        return 'Trạng thái';
      case 'name':
      default:
        return 'Tên';
    }
  }

  String _formatPrice(num value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(value % 1000000 == 0 ? 0 : 1)} triệu';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value % 1000 == 0 ? 0 : 1)}k';
    }
    return value.toStringAsFixed(0);
  }

  Future<void> _showFilterSheet() async {
    if (!mounted) return;

    String tempSelectedStatus = _selectedStatus;
    String tempSortBy = _sortBy;
    bool tempSortAscending = _sortAscending;

    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28.r),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(sheetContext).size.height * 0.82,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 46.w,
                            height: 5.h,
                            decoration: BoxDecoration(
                              color: AppColors.border,
                              borderRadius: BorderRadius.circular(999.r),
                            ),
                          ),
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'Bộ lọc & sắp xếp',
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 18.h),
                        Text(
                          'TRẠNG THÁI',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textTertiary,
                            letterSpacing: 1.0,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: _statusOptions.map((status) {
                            final isSelected = tempSelectedStatus == status;
                            return ChoiceChip(
                              label: Text(status),
                              selected: isSelected,
                              onSelected: (_) {
                                setModalState(() {
                                  tempSelectedStatus = status;
                                });
                              },
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.secondaryBg,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999.r),
                                side: BorderSide(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                              ),
                              elevation: 0,
                              pressElevation: 0,
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 22.h),
                        Text(
                          'SẮP XẾP',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textTertiary,
                            letterSpacing: 1.0,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        _buildRadioTile(
                          value: 'name',
                          groupValue: tempSortBy,
                          title: 'Tên giường',
                          onChanged: (v) {
                            if (v == null) return;
                            setModalState(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'bedCode',
                          groupValue: tempSortBy,
                          title: 'Mã giường',
                          onChanged: (v) {
                            if (v == null) return;
                            setModalState(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'price',
                          groupValue: tempSortBy,
                          title: 'Giá thuê',
                          onChanged: (v) {
                            if (v == null) return;
                            setModalState(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'status',
                          groupValue: tempSortBy,
                          title: 'Trạng thái',
                          onChanged: (v) {
                            if (v == null) return;
                            setModalState(() => tempSortBy = v);
                          },
                        ),
                        SizedBox(height: 6.h),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.secondaryBg,
                            borderRadius: BorderRadius.circular(18.r),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: SwitchListTile(
                            value: tempSortAscending,
                            activeColor: AppColors.primary,
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 14.w),
                            title: Text(
                              'Sắp xếp tăng dần',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              tempSortAscending
                                  ? 'A → Z hoặc nhỏ → lớn'
                                  : 'Z → A hoặc lớn → nhỏ',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            onChanged: (v) {
                              setModalState(() => tempSortAscending = v);
                            },
                          ),
                        ),
                        SizedBox(height: 20.h),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  setModalState(() {
                                    tempSelectedStatus = 'Tất cả';
                                    tempSortBy = 'name';
                                    tempSortAscending = true;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16.r),
                                  ),
                                  padding:
                                      EdgeInsets.symmetric(vertical: 14.h),
                                ),
                                child: Text(
                                  'Đặt lại',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                  _safeSetState(() {
                                    _selectedStatus = tempSelectedStatus;
                                    _sortBy = tempSortBy;
                                    _sortAscending = tempSortAscending;
                                  });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16.r),
                                  ),
                                  padding:
                                      EdgeInsets.symmetric(vertical: 14.h),
                                ),
                                child: Text(
                                  'Áp dụng',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w800,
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
            );
          },
        );
      },
    );
  }

  Future<void> _showBedChangeRequestSheet(
    BuildContext context,
    Map<String, dynamic> bedData,
    String bedId,
  ) async {
    if (_currentUserId.isEmpty) return;

    final noteController = TextEditingController();
    final bedName = (bedData['name'] ?? '').toString();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        bool isSubmitting = false;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28.r),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 46.w,
                          height: 5.h,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(999.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Yêu cầu đổi giường',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      _sheetInfoRow(
                        Icons.bed_rounded,
                        'Giường',
                        bedName,
                      ),
                      SizedBox(height: 8.h),
                      _sheetInfoRow(
                        Icons.apartment_rounded,
                        'Chi nhánh',
                        _branchName,
                      ),
                      SizedBox(height: 8.h),
                      _sheetInfoRow(
                        Icons.meeting_room_rounded,
                        'Phòng',
                        _roomName,
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Ghi chú (tùy chọn)',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: noteController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Lý do hoặc ghi chú thêm...',
                          hintStyle: TextStyle(
                            fontSize: 12.5.sp,
                            color: AppColors.textTertiary,
                          ),
                          filled: true,
                          fillColor: AppColors.secondaryBg,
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
                            borderSide:
                                const BorderSide(color: AppColors.primary),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 12.h,
                          ),
                        ),
                      ),
                      SizedBox(height: 18.h),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  setSheetState(() => isSubmitting = true);

                                  final result =
                                      await RequireService().createRequest(
                                    userId: _currentUserId,
                                    userName: _currentUserName,
                                    branchId: widget.branchId,
                                    branchName: _branchName,
                                    roomId: widget.roomId,
                                    roomName: _roomName,
                                    bedId: bedId,
                                    bedName: bedName,
                                    note: noteController.text,
                                  );

                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(result)),
                                  );
                                },
                          icon: isSubmitting
                              ? SizedBox(
                                  width: 16.w,
                                  height: 16.w,
                                  child: const CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.swap_horiz_rounded),
                          label: Text(
                            isSubmitting ? 'Đang gửi...' : 'Gửi yêu cầu',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetInfoRow(IconData icon, String label, String value) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17.sp, color: AppColors.primary),
          SizedBox(width: 10.w),
          Text(
            '$label:',
            style: TextStyle(
              fontSize: 12.5.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRadioTile({
    required String value,
    required String groupValue,
    required String title,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.border),
      ),
      child: RadioListTile<String>(
        value: value,
        groupValue: groupValue,
        activeColor: AppColors.primary,
        contentPadding: EdgeInsets.symmetric(horizontal: 8.w),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pagePadding = EdgeInsets.fromLTRB(
      context.horizontalPadding.w,
      14.h,
      context.horizontalPadding.w,
      16.h,
    );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: AppColors.primaryBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.pageGradient,
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildHeader(context),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: _bedService.getBedsByRoom(widget.roomId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return _buildSkeletonLoader();
                        }

                        if (snapshot.hasError) {
                          return _buildErrorState(snapshot.error?.toString());
                        }

                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return _buildEmptyState(
                            isEmpty: true,
                            title: 'Chưa có giường nào',
                            subtitle: _isAdmin
                                ? 'Nhấn nút thêm mới để tạo giường đầu tiên.'
                                : 'Hiện chưa có dữ liệu giường để hiển thị.',
                          );
                        }

                        final allBeds =
                            snapshot.data!.docs.cast<QueryDocumentSnapshot>();
                        final statistics = _calculateStatistics(allBeds);
                        final filteredBeds = _filterAndSortBeds(allBeds);

                        if (filteredBeds.isEmpty) {
                          return Column(
                            children: [
                              _buildStatisticsCards(statistics),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy giường',
                                  subtitle:
                                      'Hãy thử thay đổi từ khóa hoặc bộ lọc.',
                                ),
                              ),
                            ],
                          );
                        }

                        return RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: _handleRefresh,
                          child: CustomScrollView(
                            controller: _scrollController,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: _buildStatisticsCards(statistics),
                              ),
                              SliverPadding(
                                padding: pagePadding,
                                sliver: _buildListView(filteredBeds),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(height: _isAdmin ? 96.h : 24.h),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: _isAdmin
            ? Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: FloatingActionButton(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  elevation: 0,
                  onPressed: () {
                    _searchFocusNode.unfocus();
                    _navigateToEdit();
                  },
                  child: Icon(Icons.add_rounded, size: 24.sp),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final roleText = _isAdmin
        ? 'Toàn quyền quản lý giường'
        : 'Chế độ xem và gửi yêu cầu đổi giường';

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
                  Icons.bed_rounded,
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
                      'Quản lý giường',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      _roomName.isNotEmpty
                          ? '$_branchName · $_roomName'
                          : roleText,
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
              if (_selectedStatus != 'Tất cả')
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    _selectedStatus,
                    style: TextStyle(
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 46.h,
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: _searchFocusNode.hasFocus
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: _searchFocusNode.hasFocus
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 19.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onChanged: _onSearchChanged,
                          textInputAction: TextInputAction.search,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm giường...',
                            hintStyle: TextStyle(
                              fontSize: 12.5.sp,
                              color: AppColors.textTertiary,
                              fontWeight: FontWeight.w500,
                            ),
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            filled: false,
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: _searchController.text.trim().isEmpty
                            ? SizedBox(width: 16.w)
                            : GestureDetector(
                                key: const ValueKey('clear_search'),
                                onTap: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                  _safeRefresh();
                                },
                                child: Container(
                                  width: 24.w,
                                  height: 24.w,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 14.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              _buildRoundActionButton(
                icon: Icons.tune_rounded,
                onTap: _showFilterSheet,
                highlighted: _selectedStatus != 'Tất cả',
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Sắp xếp theo ${_sortLabel().toLowerCase()}'
              '${_sortAscending ? ' · tăng dần' : ' · giảm dần'}',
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

  Widget _buildRoundActionButton({
    required IconData icon,
    required VoidCallback onTap,
    bool highlighted = false,
  }) {
    return _buildCircleShadowButton(
      icon: icon,
      onTap: onTap,
      backgroundColor: highlighted ? AppColors.primary : Colors.white,
      iconColor: highlighted ? Colors.white : AppColors.textPrimary,
      size: 46,
    );
  }

  Widget _buildChipLabel(
    String text, {
    bool active = false,
    IconData? icon,
    Color? activeColor,
  }) {
    final chipColor = activeColor ?? AppColors.primary;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: active ? chipColor.withOpacity(0.10) : AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(
          color: active ? chipColor.withOpacity(0.18) : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 13.sp,
              color: active ? chipColor : AppColors.textSecondary,
            ),
            SizedBox(width: 6.w),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              color: active ? chipColor : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsCards(Map<String, dynamic> stats) {
    final items = [
      _StatItem(
        label: 'Tổng giường',
        value: '${stats['total'] ?? 0}',
        icon: Icons.bed_rounded,
        color: AppColors.primary,
      ),
      _StatItem(
        label: 'Đang trống',
        value: '${stats['available'] ?? 0}',
        icon: Icons.check_circle_rounded,
        color: AppColors.success,
      ),
      _StatItem(
        label: 'Đã thuê',
        value: '${stats['rented'] ?? 0}',
        icon: Icons.person_rounded,
        color: AppColors.error,
      ),
    ];

    final horizontal = context.horizontalPadding.w;

    return Column(
      children: [
        Container(
          margin: EdgeInsets.fromLTRB(horizontal, 12.h, horizontal, 0),
          child: Row(
            children: items
                .asMap()
                .entries
                .map(
                  (entry) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: entry.key == items.length - 1 ? 0 : 10.w,
                      ),
                      child: _buildStatCard(entry.value),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        Container(
          margin: EdgeInsets.fromLTRB(horizontal, 10.h, horizontal, 0),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            borderRadius: BorderRadius.circular(22.r),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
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
                  color: AppColors.primary.withOpacity(0.12),
                ),
                child: Icon(
                  Icons.payments_rounded,
                  size: 19.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doanh thu giường đang thuê',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '${_formatPrice((stats['revenue'] ?? 0) as num)}/tháng',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(_StatItem item) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: item.color.withOpacity(0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 38.w,
            height: 38.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.color.withOpacity(0.12),
            ),
            child: Icon(
              item.icon,
              size: 18.sp,
              color: item.color,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            item.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.1,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            item.label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        context.horizontalPadding.w,
        14.h,
        context.horizontalPadding.w,
        24.h,
      ),
      children: [
        ...List.generate(
          4,
          (index) => Padding(
            padding: EdgeInsets.only(bottom: 12.h),
            child: Shimmer.fromColors(
              baseColor: AppColors.elevatedCard,
              highlightColor: Colors.white,
              child: Container(
                height: 120.h,
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(22.r),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

Widget _buildEmptyState({
  required bool isEmpty,
  required String title,
  required String subtitle,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(22.w, 24.h, 22.w, 24.h),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight,
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 78.w,
                  height: 78.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withOpacity(0.10),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Icon(
                    isEmpty ? Icons.bed_outlined : Icons.search_off_rounded,
                    size: 34.sp,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(height: 16.h),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (isEmpty && _isAdmin) ...[
                  SizedBox(height: 16.h),
                  ElevatedButton.icon(
                    onPressed: () => _navigateToEdit(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(
                        horizontal: 18.w,
                        vertical: 13.h,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999.r),
                      ),
                      shadowColor: Colors.transparent,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      'Tạo giường đầu tiên',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

  Widget _buildErrorState(String? error) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 78.w,
              height: 78.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.error.withOpacity(0.10),
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 34.sp,
                color: AppColors.error,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Không thể tải dữ liệu',
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              error?.trim().isNotEmpty == true
                  ? error!
                  : 'Đã xảy ra lỗi không xác định.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            SizedBox(height: 16.h),
            OutlinedButton.icon(
              onPressed: _safeRefresh,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.border),
                padding: EdgeInsets.symmetric(
                  horizontal: 18.w,
                  vertical: 12.h,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999.r),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                'Thử lại',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverList _buildListView(List<QueryDocumentSnapshot> beds) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = beds[index];
          final data = doc.data() as Map<String, dynamic>;
          final statusText = (data['status'] ?? '').toString();
          final statusColor = _statusColor(statusText);

          return Container(
            margin: EdgeInsets.only(bottom: 12.h),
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
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24.r),
                onTap: () {
                  _searchFocusNode.unfocus();
                  _navigateToDetail(bed: doc);
                },
                child: Padding(
                  padding: EdgeInsets.all(12.w),
                  child: context.isMobile
                      ? _buildMobileBedCard(
                          data: data,
                          statusText: statusText,
                          statusColor: statusColor,
                          doc: doc,
                        )
                      : _buildWideBedCard(
                          data: data,
                          statusText: statusText,
                          statusColor: statusColor,
                          doc: doc,
                        ),
                ),
              ),
            ),
          );
        },
        childCount: beds.length,
      ),
    );
  }

  Widget _buildMobileBedCard({
    required Map<String, dynamic> data,
    required String statusText,
    required Color statusColor,
    required DocumentSnapshot doc,
  }) {
    final price = (data['price'] ?? 0);
    final numPrice = price is num ? price : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBedImage(
          data: data,
          statusText: statusText,
          statusColor: statusColor,
          height: 168.h,
        ),
        SizedBox(height: 12.h),
        Text(
          (data['name'] ?? '').toString().isNotEmpty
              ? data['name'].toString()
              : 'Không có tên giường',
          style: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: 8.h),
        _buildInfoRow(
          icon: Icons.qr_code_2_rounded,
          text: (data['bedCode'] ?? '').toString(),
        ),
        SizedBox(height: 8.h),
        _buildInfoRow(
          icon: Icons.description_rounded,
          text: (data['description'] ?? '').toString(),
        ),
        SizedBox(height: 10.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            _buildChipLabel(
              '${_formatPrice(numPrice)}/tháng',
              active: true,
              icon: Icons.payments_rounded,
            ),
            _buildChipLabel(
              statusText.isNotEmpty ? statusText : 'Không rõ',
              icon: _statusIcon(statusText),
              active: true,
              activeColor: statusColor,
            ),
          ],
        ),
        if (!_isAdmin && statusText == 'Trống') ...[
          SizedBox(height: 12.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () =>
                  _showBedChangeRequestSheet(context, data, doc.id),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(vertical: 13.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.r),
                ),
              ),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(
                'Yêu cầu đổi giường',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWideBedCard({
    required Map<String, dynamic> data,
    required String statusText,
    required Color statusColor,
    required DocumentSnapshot doc,
  }) {
    final price = (data['price'] ?? 0);
    final numPrice = price is num ? price : 0;

    return Row(
      children: [
        SizedBox(
          width: 156.w,
          child: _buildBedImage(
            data: data,
            statusText: statusText,
            statusColor: statusColor,
            height: 144.h,
          ),
        ),
        SizedBox(width: 14.w),
        Expanded(
          child: SizedBox(
            height: 144.h,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (data['name'] ?? '').toString().isNotEmpty
                      ? data['name'].toString()
                      : 'Không có tên giường',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 8.h),
                _buildInfoRow(
                  icon: Icons.qr_code_2_rounded,
                  text: (data['bedCode'] ?? '').toString(),
                ),
                SizedBox(height: 8.h),
                _buildInfoRow(
                  icon: Icons.description_rounded,
                  text: (data['description'] ?? '').toString(),
                ),
                const Spacer(),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    _buildChipLabel(
                      '${_formatPrice(numPrice)}/tháng',
                      active: true,
                      icon: Icons.payments_rounded,
                    ),
                    _buildChipLabel(
                      statusText.isNotEmpty ? statusText : 'Không rõ',
                      icon: _statusIcon(statusText),
                      active: true,
                      activeColor: statusColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Column(
          children: [
            if (_isAdmin) ...[
              _buildCardRoundButton(
                icon: Icons.edit_rounded,
                onTap: () => _navigateToEdit(bed: doc),
                backgroundColor: Colors.white,
                iconColor: AppColors.warning,
              ),
              SizedBox(height: 10.h),
            ] else if (statusText == 'Trống') ...[
              _buildCardRoundButton(
                icon: Icons.swap_horiz_rounded,
                onTap: () => _showBedChangeRequestSheet(context, data, doc.id),
                backgroundColor: Colors.white,
                iconColor: AppColors.primary,
              ),
              SizedBox(height: 10.h),
            ],
            _buildCardRoundButton(
              icon: Icons.arrow_forward_rounded,
              onTap: () => _navigateToDetail(bed: doc),
              backgroundColor: AppColors.primary,
              iconColor: Colors.white,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardRoundButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color iconColor,
  }) {
    return _buildCircleShadowButton(
      icon: icon,
      onTap: onTap,
      backgroundColor: backgroundColor,
      iconColor: iconColor,
      size: 44,
    );
  }

  Widget _buildBedImage({
    required Map<String, dynamic> data,
    required String statusText,
    required Color statusColor,
    required double height,
  }) {
    final imageUrl = (data['imgUrl'] ?? '').toString();

    return ClipRRect(
      borderRadius: BorderRadius.circular(20.r),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  color: AppColors.elevatedCard,
                ),
                errorWidget: (_, __, ___) => _buildBedFallbackIcon(),
              )
            else
              _buildBedFallbackIcon(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.03),
                    Colors.black.withOpacity(0.24),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 10.h,
              right: 10.w,
              child: _buildStatusBadge(statusText, statusColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBedFallbackIcon() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.secondary.withOpacity(0.10),
            AppColors.tertiaryBg,
            AppColors.elevatedCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 64.w,
          height: 64.w,
          decoration: BoxDecoration(
            color: AppColors.cardBg.withOpacity(0.94),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.bed_rounded,
            size: 30.sp,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999.r),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.20),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _statusIcon(text),
            size: 11.sp,
            color: Colors.white,
          ),
          SizedBox(width: 4.w),
          Text(
            text.isEmpty ? 'Không rõ' : text,
            style: TextStyle(
              fontSize: 10.sp,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String text,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 15.sp,
          color: AppColors.primary,
        ),
        SizedBox(width: 7.w),
        Expanded(
          child: Text(
            text.isNotEmpty ? text : 'Chưa có dữ liệu',
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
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
            color: backgroundColor.withOpacity(
              backgroundColor == Colors.white ? 0.10 : 0.22,
            ),
            blurRadius: 18,
            spreadRadius: 0,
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

class _StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}