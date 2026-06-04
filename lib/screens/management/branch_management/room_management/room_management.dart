import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/branch_management/room_management/room_detail.dart';
import 'package:homestay/screens/management/branch_management/room_management/room_edit.dart';
import 'package:homestay/services/room_services.dart';
import 'package:shimmer/shimmer.dart';
import 'package:firebase_auth/firebase_auth.dart';

const Color _maleColor = Color(0xFF3498DB);
const Color _femaleColor = Color(0xFFE91E63);
const Color _mixedColor = Color(0xFF9B59B6);
const Color _fanRoomColor = Color(0xFFF39C12);
const Color _acRoomColor = Color(0xFF3498DB);

class RoomManagementScreen extends StatefulWidget {
  final String branchId;

  const RoomManagementScreen({
    super.key,
    required this.branchId,
  });

  @override
  State<RoomManagementScreen> createState() => _RoomManagementScreenState();
}

class _RoomManagementScreenState extends State<RoomManagementScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final RoomService _roomService = RoomService();

  bool _checkingPermission = true;
  bool _isAdmin = false;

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

  String _searchQuery = '';
  String _selectedStatus = 'Tất cả';
  String _selectedRoomType = 'Tất cả';
  String _selectedGenderType = 'Tất cả';
  String _sortBy = 'name';
  bool _sortAscending = true;

  Timer? _debounce;
  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;

  bool get _hasActiveFilters =>
      _selectedStatus != 'Tất cả' ||
      _selectedRoomType != 'Tất cả' ||
      _selectedGenderType != 'Tất cả';

@override
void initState() {
  super.initState();
  _loadPermission();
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

  void _safeRefresh() {
    if (!mounted) return;
    setState(() {});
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
      _safeSetState(() => _searchQuery = value.trim());
    });
  }

  Future<void> _navigateToEdit({DocumentSnapshot? room}) async {
    if (!_isAdmin) return;
    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomEditScreen(
          room: room,
          branchId: widget.branchId,
        ),
      ),
    );

    if (!mounted) return;
    _safeRefresh();
  }

  Future<void> _navigateToDetail({required DocumentSnapshot room}) async {
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomDetailScreen(
          room: room,
          roomId: room.id,
          branchId: widget.branchId,
        ),
      ),
    );
    if (!mounted) return;
    _safeRefresh();
  }

  Color _genderColor(String? g) {
    if (g == 'Nam') return _maleColor;
    if (g == 'Nữ') return _femaleColor;
    if (g == 'Hỗn hợp') return _mixedColor;
    return AppColors.inactive;
  }

  IconData _genderIcon(String? g) {
    if (g == 'Nam') return Icons.male;
    if (g == 'Nữ') return Icons.female;
    if (g == 'Hỗn hợp') return Icons.people_alt_outlined;
    return Icons.wc;
  }

  String _genderLabel(String? g) {
    if (g == 'Nam') return 'Nam';
    if (g == 'Nữ') return 'Nữ';
    if (g == 'Hỗn hợp') return 'Hỗn hợp';
    return 'Khác';
  }

  List<DocumentSnapshot> _filterAndSortRooms(List<DocumentSnapshot> rooms) {
    List<DocumentSnapshot> filtered = List.from(rooms);

    if (_searchQuery.isNotEmpty) {
      final q = _removeDiacritics(_searchQuery.toLowerCase().trim());
      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return _removeDiacritics((data['name'] ?? '').toString().toLowerCase())
                .contains(q) ||
            _removeDiacritics((data['floor'] ?? '').toString().toLowerCase())
                .contains(q) ||
            _removeDiacritics((data['roomType'] ?? '').toString().toLowerCase())
                .contains(q);
      }).toList();
    }

    if (_selectedStatus != 'Tất cả') {
      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final avail = data['availableBeds'] ?? 0;
        if (_selectedStatus == 'Phòng trống') return avail > 0;
        if (_selectedStatus == 'Đầy') return avail == 0;
        return true;
      }).toList();
    }

    if (_selectedRoomType != 'Tất cả') {
      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return (data['roomType'] ?? '').toString() == _selectedRoomType;
      }).toList();
    }

    if (_selectedGenderType != 'Tất cả') {
      filtered = filtered.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return (data['genderType'] ?? '').toString() == _selectedGenderType;
      }).toList();
    }

    filtered.sort((a, b) {
      final dA = a.data() as Map<String, dynamic>;
      final dB = b.data() as Map<String, dynamic>;
      int cmp = 0;
      switch (_sortBy) {
        case 'name':
          cmp = (dA['name'] ?? '').toString().compareTo((dB['name'] ?? '').toString());
          break;
        case 'floor':
          cmp = (dA['floor'] ?? '').toString().compareTo((dB['floor'] ?? '').toString());
          break;
        case 'bedQuantity':
          cmp = (dA['bedQuantity'] ?? 0).compareTo(dB['bedQuantity'] ?? 0);
          break;
        case 'availableBeds':
          cmp = (dA['availableBeds'] ?? 0).compareTo(dB['availableBeds'] ?? 0);
          break;
      }
      return _sortAscending ? cmp : -cmp;
    });

    return filtered;
  }

  Map<String, int> _calculateStatistics(List<DocumentSnapshot> rooms) {
    int available = 0;
    int occupied = 0;
    for (final room in rooms) {
      final data = room.data() as Map<String, dynamic>;
      if ((data['availableBeds'] ?? 0) > 0) {
        available++;
      } else {
        occupied++;
      }
    }
    return {'total': rooms.length, 'available': available, 'occupied': occupied};
  }

  String _sortLabel() {
    switch (_sortBy) {
      case 'floor':
        return 'Tầng';
      case 'bedQuantity':
        return 'Số giường';
      case 'availableBeds':
        return 'Giường trống';
      default:
        return 'Tên';
    }
  }

  Future<void> _showFilterSheet() async {
    if (!mounted) return;

    String tempStatus = _selectedStatus;
    String tempRoomType = _selectedRoomType;
    String tempGenderType = _selectedGenderType;
    String tempSortBy = _sortBy;
    bool tempSortAscending = _sortAscending;

    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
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
                    maxHeight: MediaQuery.of(sheetCtx).size.height * 0.88,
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
                        _sectionLabel('TRẠNG THÁI PHÒNG'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: ['Tất cả', 'Phòng trống', 'Đầy'].map((s) {
                            final sel = tempStatus == s;
                            return ChoiceChip(
                              label: Text(s),
                              selected: sel,
                              onSelected: (_) => setModal(() => tempStatus = s),
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.secondaryBg,
                              labelStyle: TextStyle(
                                color: sel ? Colors.white : AppColors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999.r),
                                side: BorderSide(
                                  color: sel ? AppColors.primary : AppColors.border,
                                ),
                              ),
                              elevation: 0,
                              pressElevation: 0,
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 22.h),
                        _sectionLabel('LOẠI PHÒNG'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: ['Tất cả', 'Phòng quạt', 'Phòng máy lạnh'].map((t) {
                            final sel = tempRoomType == t;
                            return ChoiceChip(
                              label: Text(t),
                              selected: sel,
                              onSelected: (_) => setModal(() => tempRoomType = t),
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.secondaryBg,
                              labelStyle: TextStyle(
                                color: sel ? Colors.white : AppColors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999.r),
                                side: BorderSide(
                                  color: sel ? AppColors.primary : AppColors.border,
                                ),
                              ),
                              elevation: 0,
                              pressElevation: 0,
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 22.h),
                        _sectionLabel('GIỚI TÍNH PHÒNG'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: ['Tất cả', 'Nam', 'Nữ', 'Hỗn hợp'].map((gt) {
                            final sel = tempGenderType == gt;
                            final color = gt == 'Nam'
                                ? _maleColor
                                : gt == 'Nữ'
                                    ? _femaleColor
                                    : gt == 'Hỗn hợp'
                                        ? _mixedColor
                                        : AppColors.primary;
                            return ChoiceChip(
                              label: Text(gt),
                              selected: sel,
                              onSelected: (_) => setModal(() => tempGenderType = gt),
                              selectedColor: color,
                              backgroundColor: AppColors.secondaryBg,
                              labelStyle: TextStyle(
                                color: sel ? Colors.white : AppColors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999.r),
                                side: BorderSide(
                                  color: sel ? color : AppColors.border,
                                ),
                              ),
                              elevation: 0,
                              pressElevation: 0,
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 22.h),
                        _sectionLabel('SẮP XẾP'),
                        SizedBox(height: 8.h),
                        _buildRadioTile(
                          value: 'name',
                          groupValue: tempSortBy,
                          title: 'Tên phòng',
                          onChanged: (v) {
                            if (v != null) setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'floor',
                          groupValue: tempSortBy,
                          title: 'Tầng',
                          onChanged: (v) {
                            if (v != null) setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'bedQuantity',
                          groupValue: tempSortBy,
                          title: 'Số giường',
                          onChanged: (v) {
                            if (v != null) setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'availableBeds',
                          groupValue: tempSortBy,
                          title: 'Giường trống',
                          onChanged: (v) {
                            if (v != null) setModal(() => tempSortBy = v);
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
                            contentPadding: EdgeInsets.symmetric(horizontal: 14.w),
                            title: Text(
                              'Sắp xếp tăng dần',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              tempSortAscending ? 'A → Z hoặc nhỏ → lớn' : 'Z → A hoặc lớn → nhỏ',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            onChanged: (v) => setModal(() => tempSortAscending = v),
                          ),
                        ),
                        SizedBox(height: 20.h),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  setModal(() {
                                    tempStatus = 'Tất cả';
                                    tempRoomType = 'Tất cả';
                                    tempGenderType = 'Tất cả';
                                    tempSortBy = 'name';
                                    tempSortAscending = true;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16.r),
                                  ),
                                  padding: EdgeInsets.symmetric(vertical: 14.h),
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
                                  Navigator.pop(sheetCtx);
                                  _safeSetState(() {
                                    _selectedStatus = tempStatus;
                                    _selectedRoomType = tempRoomType;
                                    _selectedGenderType = tempGenderType;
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
                                  padding: EdgeInsets.symmetric(vertical: 14.h),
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

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.sp,
        fontWeight: FontWeight.w800,
        color: AppColors.textTertiary,
        letterSpacing: 1.0,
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

  Future<void> _handleRefresh() async {
    if (!mounted) return;
    _safeRefresh();
    await Future.delayed(const Duration(milliseconds: 250));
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
          decoration: const BoxDecoration(gradient: AppColors.pageGradient),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildHeader(context),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: _roomService.getRoomsByBranch(widget.branchId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return _buildSkeletonLoader();
                        }

                        if (snapshot.hasError) {
                          return _buildErrorState(snapshot.error?.toString());
                        }

                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return _buildEmptyState(
                            isEmpty: true,
                            title: 'Chưa có phòng nào',
                            subtitle: 'Nhấn nút thêm để tạo phòng mới.',
                          );
                        }

                        final allRooms = snapshot.data!.docs;
                        final statistics = _calculateStatistics(allRooms);
                        final filtered = _filterAndSortRooms(allRooms);

                        if (filtered.isEmpty) {
                          return Column(
                            children: [
                              _buildStatisticsCards(statistics),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy phòng',
                                  subtitle: 'Hãy thử thay đổi từ khóa hoặc bộ lọc.',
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
                                sliver: _buildRoomList(filtered),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(height: 96.h),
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
      floatingActionButton: (!_checkingPermission && _isAdmin)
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
                  Icons.meeting_room_rounded,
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
                      'Quản lý phòng',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Quản lý và theo dõi các phòng',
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
              if (_hasActiveFilters)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    'Đã lọc',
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
                            hintText: 'Tìm kiếm phòng...',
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
                                key: const ValueKey('clear_room_search'),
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
              _buildCircleShadowButton(
                icon: Icons.tune_rounded,
                onTap: _showFilterSheet,
                backgroundColor: _hasActiveFilters ? AppColors.primary : Colors.white,
                iconColor: _hasActiveFilters ? Colors.white : AppColors.textPrimary,
                size: 46,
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

  Widget _buildStatisticsCards(Map<String, int> stats) {
    final items = [
      _StatItem(
        label: 'Tổng phòng',
        value: '${stats['total'] ?? 0}',
        icon: Icons.meeting_room_rounded,
        color: AppColors.primary,
      ),
      _StatItem(
        label: 'Còn trống',
        value: '${stats['available'] ?? 0}',
        icon: Icons.door_front_door_outlined,
        color: AppColors.success,
      ),
      _StatItem(
        label: 'Đã đầy',
        value: '${stats['occupied'] ?? 0}',
        icon: Icons.hotel_rounded,
        color: AppColors.error,
      ),
    ];

    final h = context.horizontalPadding.w;

    return Container(
      margin: EdgeInsets.fromLTRB(h, 12.h, h, 0),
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
            child: Icon(item.icon, size: 18.sp, color: item.color),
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
      children: List.generate(
        4,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: Shimmer.fromColors(
            baseColor: AppColors.elevatedCard,
            highlightColor: Colors.white,
            child: Container(
              height: 200.h,
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24.r),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required bool isEmpty,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 22.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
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
                isEmpty ? Icons.meeting_room_outlined : Icons.search_off_rounded,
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
          ],
        ),
      ),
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
              child: Icon(Icons.error_outline_rounded, size: 34.sp, color: AppColors.error),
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
              error?.trim().isNotEmpty == true ? error! : 'Đã xảy ra lỗi không xác định.',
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
                padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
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

  SliverList _buildRoomList(List<DocumentSnapshot> rooms) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = rooms[index];
          final data = doc.data() as Map<String, dynamic>;

          final isFanRoom = (data['roomType'] ?? 'Phòng quạt') == 'Phòng quạt';
          final roomTypeColor = isFanRoom ? _fanRoomColor : _acRoomColor;

          final availableBeds = (data['availableBeds'] ?? 0) as int;
          final totalBeds = (data['bedQuantity'] ?? 0) as int;
          final availabilityColor = availableBeds > 0 ? AppColors.success : AppColors.error;

          final gColor = _genderColor(data['genderType']?.toString());
          final gIcon = _genderIcon(data['genderType']?.toString());
          final gLabel = _genderLabel(data['genderType']?.toString());
          final imageUrl = (data['imgUrl'] ?? '').toString();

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
                  _navigateToDetail(room: doc);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                      child: SizedBox(
                        height: 160.h,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imageUrl.isNotEmpty)
                              CachedNetworkImage(
                                imageUrl: imageUrl,
                                fit: BoxFit.cover,
                                placeholder: (_, __) =>
                                    Container(color: AppColors.elevatedCard),
                                errorWidget: (_, __, ___) =>
                                    _buildRoomFallbackIcon(),
                              )
                            else
                              _buildRoomFallbackIcon(),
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
                              child: _buildImageBadge(
                                icon: availableBeds > 0
                                    ? Icons.check_circle_rounded
                                    : Icons.block_rounded,
                                label: availableBeds > 0
                                    ? '$availableBeds trống'
                                    : 'Đã đầy',
                                color: availabilityColor,
                              ),
                            ),
                            Positioned(
                              top: 10.h,
                              left: 10.w,
                              child: _buildImageBadge(
                                icon: gIcon,
                                label: gLabel,
                                color: gColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 14.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (data['name'] ?? '').toString().isNotEmpty
                                ? data['name'].toString()
                                : 'Không có tên phòng',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 8.h),
                          Row(
                            children: [
                              Icon(
                                Icons.stairs_rounded,
                                size: 15.sp,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 7.w),
                              Text(
                                'Tầng ${data['floor'] ?? ''}',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AppColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 10.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            children: [
                              _buildChipLabel(
                                '$totalBeds giường',
                                active: true,
                                icon: Icons.bed_rounded,
                              ),
                              _buildChipLabel(
                                '$availableBeds trống',
                                icon: Icons.door_front_door_outlined,
                                color: availabilityColor,
                              ),
                              _buildChipLabel(
                                isFanRoom ? 'Phòng quạt' : 'Phòng máy lạnh',
                                icon: isFanRoom ? Icons.air : Icons.ac_unit,
                                color: roomTypeColor,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        childCount: rooms.length,
      ),
    );
  }

  Widget _buildImageBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999.r),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.sp, color: Colors.white),
          SizedBox(width: 4.w),
          Text(
            label,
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

  Widget _buildRoomFallbackIcon() {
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
          child: Icon(Icons.meeting_room_rounded, size: 30.sp, color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _buildChipLabel(
    String text, {
    bool active = false,
    IconData? icon,
    Color? color,
  }) {
    final c = color ?? (active ? AppColors.primary : AppColors.textSecondary);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: c.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: c.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.sp, color: c),
            SizedBox(width: 6.w),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              color: c,
            ),
          ),
        ],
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
          child: Icon(icon, size: 20.sp, color: iconColor),
        ),
      ),
    ),
  );
}
