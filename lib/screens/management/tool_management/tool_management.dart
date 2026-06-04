import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:shimmer/shimmer.dart';
import 'tool_create.dart';
import 'tool_detail.dart';

class ToolManagementScreen extends StatefulWidget {
  const ToolManagementScreen({super.key});

  @override
  State<ToolManagementScreen> createState() => _ToolManagementScreenState();
}

class _ToolManagementScreenState extends State<ToolManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  String _filterStatus = 'Tất cả';
  String _sortBy = 'name';
  bool _sortAscending = true;
  bool _isGridView = false;

  String _selectedBranchId = 'all';
  String _selectedRoomId = 'all';
  String _selectedBedId = 'all';

  Timer? _debounce;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  String? currentUserId;
  bool isCurrentUserAdmin = false;

  final Map<String, String> _branchNames = {};
  final Map<String, String> _roomNames = {};
  final Map<String, String> _bedCodes = {};

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _branches = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _rooms = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _beds = [];

  bool _isLoadingBranches = false;
  bool _isLoadingRooms = false;
  bool _isLoadingBeds = false;

  bool get _hasActiveFilters =>
      _filterStatus != 'Tất cả' ||
      _selectedBranchId != 'all' ||
      _selectedRoomId != 'all' ||
      _selectedBedId != 'all';

  String get _sortLabel {
    switch (_sortBy) {
      case 'price':
        return 'Giá';
      case 'status':
        return 'Trạng thái';
      case 'name':
      default:
        return 'Tên';
    }
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  void _safeRefresh() {
    if (!mounted) return;
    setState(() {});
  }

  String _displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
    return text;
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
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    currentUserId = _auth.currentUser?.uid;
    unawaited(_checkAdminStatus());
    unawaited(_loadBranches());

    _searchController.addListener(_safeRefresh);
    _searchFocusNode.addListener(_safeRefresh);

    _animationController.forward();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _animationController.dispose();
    _searchController.removeListener(_safeRefresh);
    _searchFocusNode.removeListener(_safeRefresh);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _checkAdminStatus() async {
    if (currentUserId == null) return;
    try {
      final userDoc =
          await _firestore.collection('user').doc(currentUserId).get();

      if (!mounted) return;

      if (userDoc.exists) {
        _safeSetState(() {
          isCurrentUserAdmin = (userDoc.data()?['isAdmin'] ?? false) == true;
        });
      }
    } catch (e) {
      debugPrint('Error checking admin status: $e');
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
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _safeSetState(() {
        _searchQuery = value.trim();
      });
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _getToolsStream() {
    return _firestore.collection('tools').snapshots();
  }

  Future<void> _loadBranches() async {
    _safeSetState(() => _isLoadingBranches = true);

    try {
      final snapshot = await _firestore.collection('branches').get();
      final docs = snapshot.docs.toList()
        ..sort((a, b) {
          final aName = (a.data()['name'] ?? '').toString();
          final bName = (b.data()['name'] ?? '').toString();
          return aName.compareTo(bName);
        });

      for (final branch in docs) {
        _branchNames[branch.id] = _displayValue(branch.data()['name']);
      }

      _safeSetState(() {
        _branches = docs;
        _isLoadingBranches = false;
      });
    } catch (e) {
      debugPrint('Error loading branches for filter: $e');
      _safeSetState(() => _isLoadingBranches = false);
    }
  }

  Future<void> _loadRoomsForFilter(String branchId) async {
    _safeSetState(() {
      _isLoadingRooms = true;
      _rooms = [];
      _selectedRoomId = 'all';
      _beds = [];
      _selectedBedId = 'all';
    });

    try {
      final snapshot = await _firestore
          .collection('rooms')
          .where('branchId', isEqualTo: branchId)
          .get();

      final docs = snapshot.docs.toList()
        ..sort((a, b) {
          final aName = (a.data()['name'] ?? '').toString();
          final bName = (b.data()['name'] ?? '').toString();
          return aName.compareTo(bName);
        });

      for (final room in docs) {
        _roomNames[room.id] = _displayValue(room.data()['name']);
      }

      _safeSetState(() {
        _rooms = docs;
        _isLoadingRooms = false;
      });
    } catch (e) {
      debugPrint('Error loading rooms for filter: $e');
      _safeSetState(() => _isLoadingRooms = false);
    }
  }

  Future<void> _loadBedsForFilter(String roomId) async {
    _safeSetState(() {
      _isLoadingBeds = true;
      _beds = [];
      _selectedBedId = 'all';
    });

    try {
      final snapshot = await _firestore
          .collection('beds')
          .where('roomId', isEqualTo: roomId)
          .get();

      final docs = snapshot.docs.toList()
        ..sort((a, b) {
          final aCode = (a.data()['bedCode'] ?? '').toString();
          final bCode = (b.data()['bedCode'] ?? '').toString();
          return aCode.compareTo(bCode);
        });

      for (final bed in docs) {
        _bedCodes[bed.id] =
            _displayValue(bed.data()['bedCode'], fallback: 'N/A');
      }

      _safeSetState(() {
        _beds = docs;
        _isLoadingBeds = false;
      });
    } catch (e) {
      debugPrint('Error loading beds for filter: $e');
      _safeSetState(() => _isLoadingBeds = false);
    }
  }

  List<DocumentSnapshot<Map<String, dynamic>>> _filterAndSortTools(
    List<DocumentSnapshot<Map<String, dynamic>>> tools,
  ) {
    final filteredTools = tools.where((tool) {
      final data = tool.data() as Map<String, dynamic>;

      final name =
          _removeDiacritics(data['name']?.toString().toLowerCase() ?? '');
      final description =
          _removeDiacritics(data['description']?.toString().toLowerCase() ?? '');
      final searchTerm = _removeDiacritics(_searchQuery.toLowerCase());

      if (_searchQuery.isNotEmpty &&
          !(name.contains(searchTerm) || description.contains(searchTerm))) {
        return false;
      }

      if (_filterStatus != 'Tất cả' && data['status'] != _filterStatus) {
        return false;
      }

      if (_selectedBranchId != 'all' && data['branchId'] != _selectedBranchId) {
        return false;
      }

      if (_selectedRoomId != 'all' && data['roomId'] != _selectedRoomId) {
        return false;
      }

      if (_selectedBedId != 'all' && data['bedId'] != _selectedBedId) {
        return false;
      }

      return true;
    }).toList();

    filteredTools.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;
      int comparison = 0;

      switch (_sortBy) {
        case 'name':
          comparison = (aData['name'] ?? '').compareTo(bData['name'] ?? '');
          break;
        case 'price':
          comparison = (aData['price'] ?? 0).compareTo(bData['price'] ?? 0);
          break;
        case 'status':
          comparison = (aData['status'] ?? '').compareTo(bData['status'] ?? '');
          break;
      }

      return _sortAscending ? comparison : -comparison;
    });

    return filteredTools;
  }

  Map<String, int> _calculateStatistics(
    List<DocumentSnapshot<Map<String, dynamic>>> tools,
  ) {
    final totalTools = tools.length;
    final workingTools = tools.where((tool) {
      final data = tool.data() as Map<String, dynamic>;
      return data['status'] == 'Hoạt động';
    }).length;

    final reportedTools = tools.where((tool) {
      final data = tool.data() as Map<String, dynamic>;
      return data['reportStatus'] == true;
    }).length;

    final brokenTools = tools.where((tool) {
      final data = tool.data() as Map<String, dynamic>;
      return data['status'] == 'Hỏng';
    }).length;

    return {
      'total': totalTools,
      'working': workingTools,
      'reported': reportedTools,
      'broken': brokenTools,
    };
  }

  Future<String> _getBranchName(String? branchId) async {
    if (branchId == null || branchId.trim().isEmpty) return 'Chưa có';
    if (_branchNames.containsKey(branchId)) return _branchNames[branchId]!;

    try {
      final doc = await _firestore.collection('branches').doc(branchId).get();
      if (doc.exists) {
        final name = _displayValue(doc.data()?['name']);
        _branchNames[branchId] = name;
        return name;
      }
    } catch (e) {
      debugPrint('Error loading branch name: $e');
    }

    return 'Chưa có';
  }

  Future<String> _getRoomName(String? roomId) async {
    if (roomId == null || roomId.trim().isEmpty) return 'Chưa có';
    if (_roomNames.containsKey(roomId)) return _roomNames[roomId]!;

    try {
      final doc = await _firestore.collection('rooms').doc(roomId).get();
      if (doc.exists) {
        final name = _displayValue(doc.data()?['name']);
        _roomNames[roomId] = name;
        return name;
      }
    } catch (e) {
      debugPrint('Error loading room name: $e');
    }

    return 'Chưa có';
  }

  Future<String> _getBedCode(String? bedId) async {
    if (bedId == null || bedId.trim().isEmpty) return '';
    if (_bedCodes.containsKey(bedId)) return _bedCodes[bedId]!;

    try {
      final doc = await _firestore.collection('beds').doc(bedId).get();
      if (doc.exists) {
        final code = _displayValue(doc.data()?['bedCode'], fallback: '');
        _bedCodes[bedId] = code;
        return code;
      }
    } catch (e) {
      debugPrint('Error loading bed code: $e');
    }

    return '';
  }

  Color _getStatusColor(String status) {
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

  IconData _getStatusIcon(String status) {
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

  Future<void> _navigateToToolDetail(
    DocumentSnapshot<Map<String, dynamic>> toolDoc,
  ) async {
    if (!mounted) return;

    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => ToolDetailScreen(
          toolDoc: toolDoc,
          isCurrentUserAdmin: isCurrentUserAdmin,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        },
      ),
    );

    if (!mounted) return;
  }

  Future<void> _onRefresh() async {
    _safeSetState(() {});
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
  }

  Future<String> _buildLocationText(
    String? branchId,
    String? roomId,
    String? bedId,
  ) async {
    final branchName = await _getBranchName(branchId);
    final roomName = await _getRoomName(roomId);
    final bedCode = await _getBedCode(bedId);

    final parts = <String>[];

    if (branchName.trim().isNotEmpty && branchName != 'Chưa có') {
      parts.add(branchName);
    }
    if (roomName.trim().isNotEmpty && roomName != 'Chưa có') {
      parts.add(roomName);
    }
    if (bedCode.trim().isNotEmpty) {
      parts.add(bedCode);
    }

    return parts.isEmpty ? 'Chưa có vị trí' : parts.join(' • ');
  }

  Future<void> _showFilterBottomSheet(BuildContext context) async {
    String tempFilterStatus = _filterStatus;
    String tempSortBy = _sortBy;
    bool tempSortAscending = _sortAscending;
    String tempSelectedBranchId = _selectedBranchId;
    String tempSelectedRoomId = _selectedRoomId;
    String tempSelectedBedId = _selectedBedId;

    List<QueryDocumentSnapshot<Map<String, dynamic>>> tempRooms =
        List.from(_rooms);
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tempBeds = List.from(_beds);

    bool tempIsLoadingRooms = _isLoadingRooms;
    bool tempIsLoadingBeds = _isLoadingBeds;

    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            Future<void> handleBranchChange(String value) async {
              setModal(() {
                tempSelectedBranchId = value;
                tempSelectedRoomId = 'all';
                tempSelectedBedId = 'all';
                tempRooms = [];
                tempBeds = [];
                tempIsLoadingRooms = value != 'all';
                tempIsLoadingBeds = false;
              });

              _safeSetState(() {
                _selectedBranchId = value;
                _selectedRoomId = 'all';
                _selectedBedId = 'all';
                _rooms = [];
                _beds = [];
              });

              if (value != 'all') {
                await _loadRoomsForFilter(value);
                if (!mounted) return;
                setModal(() {
                  tempRooms = List.from(_rooms);
                  tempIsLoadingRooms = _isLoadingRooms;
                });
              }
            }

            Future<void> handleRoomChange(String value) async {
              setModal(() {
                tempSelectedRoomId = value;
                tempSelectedBedId = 'all';
                tempBeds = [];
                tempIsLoadingBeds = value != 'all';
              });

              _safeSetState(() {
                _selectedRoomId = value;
                _selectedBedId = 'all';
                _beds = [];
              });

              if (value != 'all') {
                await _loadBedsForFilter(value);
                if (!mounted) return;
                setModal(() {
                  tempBeds = List.from(_beds);
                  tempIsLoadingBeds = _isLoadingBeds;
                });
              }
            }

            return AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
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
                    maxHeight: MediaQuery.of(sheetCtx).size.height * 0.88,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h),
                    child: Column(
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
                          'Bộ lọc sắp xếp',
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 18.h),
                        _sectionLabel('TRẠNG THÁI'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            'Tất cả',
                            'Hoạt động',
                            'Đang chờ sửa',
                            'Đang sửa',
                            'Hỏng',
                          ].map((status) {
                            final isSelected = tempFilterStatus == status;
                            return ChoiceChip(
                              label: Text(status),
                              selected: isSelected,
                              onSelected: (_) {
                                setModal(() => tempFilterStatus = status);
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
                        _sectionLabel('VỊ TRÍ'),
                        SizedBox(height: 10.h),
                        _buildFilterDropdown(
                          label: 'Chi nhánh',
                          icon: Icons.business_rounded,
                          value: tempSelectedBranchId,
                          isLoading: _isLoadingBranches,
                          items: [
                            const DropdownMenuItem<String>(
                              value: 'all',
                              child: Text('Tất cả chi nhánh'),
                            ),
                            ..._branches.map((branch) {
                              final data = branch.data();
                              return DropdownMenuItem<String>(
                                value: branch.id,
                                child: Text((data['name'] ?? 'N/A').toString()),
                              );
                            }),
                          ],
                          onChanged: (value) async {
                            if (value == null) return;
                            await handleBranchChange(value);
                          },
                        ),
                        _buildFilterDropdown(
                          label: 'Phòng',
                          icon: Icons.meeting_room_rounded,
                          value: tempSelectedRoomId,
                          isLoading: tempIsLoadingRooms,
                          items: [
                            const DropdownMenuItem<String>(
                              value: 'all',
                              child: Text('Tất cả phòng'),
                            ),
                            ...tempRooms.map((room) {
                              final data = room.data();
                              return DropdownMenuItem<String>(
                                value: room.id,
                                child: Text((data['name'] ?? 'N/A').toString()),
                              );
                            }),
                          ],
                          onChanged: tempSelectedBranchId == 'all'
                              ? null
                              : (value) async {
                                  if (value == null) return;
                                  await handleRoomChange(value);
                                },
                        ),
                        _buildFilterDropdown(
                          label: 'Giường',
                          icon: Icons.bed_outlined,
                          value: tempSelectedBedId,
                          isLoading: tempIsLoadingBeds,
                          items: [
                            const DropdownMenuItem<String>(
                              value: 'all',
                              child: Text('Tất cả giường'),
                            ),
                            ...tempBeds.map((bed) {
                              final data = bed.data();
                              return DropdownMenuItem<String>(
                                value: bed.id,
                                child:
                                    Text((data['bedCode'] ?? 'N/A').toString()),
                              );
                            }),
                          ],
                          onChanged: tempSelectedRoomId == 'all'
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setModal(() => tempSelectedBedId = value);
                                },
                        ),
                        SizedBox(height: 8.h),
                        _sectionLabel('SẮP XẾP'),
                        SizedBox(height: 8.h),
                        _buildRadioTile(
                          value: 'name',
                          groupValue: tempSortBy,
                          title: 'Tên thiết bị',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'price',
                          groupValue: tempSortBy,
                          title: 'Giá',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'status',
                          groupValue: tempSortBy,
                          title: 'Trạng thái',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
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
                                  ? 'A-Z hoặc nhỏ đến lớn'
                                  : 'Z-A hoặc lớn đến nhỏ',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            onChanged: (v) {
                              setModal(() => tempSortAscending = v);
                            },
                          ),
                        ),
                        SizedBox(height: 20.h),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  setModal(() {
                                    tempFilterStatus = 'Tất cả';
                                    tempSortBy = 'name';
                                    tempSortAscending = true;
                                    tempSelectedBranchId = 'all';
                                    tempSelectedRoomId = 'all';
                                    tempSelectedBedId = 'all';
                                    tempRooms = [];
                                    tempBeds = [];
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
                                  Navigator.pop(sheetCtx);
                                  _safeSetState(() {
                                    _filterStatus = tempFilterStatus;
                                    _sortBy = tempSortBy;
                                    _sortAscending = tempSortAscending;
                                    _selectedBranchId = tempSelectedBranchId;
                                    _selectedRoomId = tempSelectedRoomId;
                                    _selectedBedId = tempSelectedBedId;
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

  Widget _buildFilterDropdown({
    required String label,
    required IconData icon,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
    bool isLoading = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      child: DropdownButtonFormField<String>(
        value: items.any((item) => item.value == value) ? value : null,
        dropdownColor: Colors.white,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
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
            borderRadius: BorderRadius.circular(16.r),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16.r),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16.r),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
          contentPadding:
              EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
        ),
        items: isLoading ? const [] : items,
        onChanged: isLoading ? null : onChanged,
        hint: Text(
          isLoading ? 'Đang tải...' : 'Chọn $label',
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveChip({
    required String text,
    required Color color,
    required VoidCallback onRemove,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11.sp,
            ),
          ),
          SizedBox(width: 6.w),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close, size: 16.sp, color: color),
          ),
        ],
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
            child: Icon(icon, size: 20.sp, color: iconColor),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip({
    required String text,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: color.withOpacity(0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.sp, color: color),
            SizedBox(width: 5.w),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String text,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15.sp, color: iconColor),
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

  Widget _buildToolAvatar(String? imageUrl, {double size = 60}) {
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withOpacity(0.10),
        border: Border.all(
          color: AppColors.primary.withOpacity(0.18),
        ),
      ),
      child: ClipOval(
        child: imageUrl != null && imageUrl.trim().isNotEmpty
            ? CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => Center(
                  child: SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 2,
                    ),
                  ),
                ),
                errorWidget: (_, __, ___) => Icon(
                  Icons.build_rounded,
                  size: (size * 0.46).sp,
                  color: AppColors.primary,
                ),
              )
            : Icon(
                Icons.build_rounded,
                size: (size * 0.46).sp,
                color: AppColors.primary,
              ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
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
                  Icons.build_rounded,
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
                      'Quản lý thiết bị',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Theo dõi, lọc và kiểm tra thiết bị trong hệ thống',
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
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    'Lọc',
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
                    color: _searchFocusNode.hasFocus
                        ? AppColors.primary.withOpacity(0.06)
                        : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: _searchFocusNode.hasFocus
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _searchFocusNode.hasFocus
                            ? AppColors.primary.withOpacity(0.08)
                            : Colors.black.withOpacity(0.03),
                        blurRadius: _searchFocusNode.hasFocus ? 14 : 10,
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
                          cursorColor: AppColors.primary,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm kiếm thiết bị...',
                            hintStyle: TextStyle(
                              fontSize: 12.5.sp,
                              color: AppColors.textTertiary,
                              fontWeight: FontWeight.w500,
                            ),
                            isCollapsed: true,
                            isDense: true,
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: _searchController.text.trim().isEmpty
                            ? SizedBox(width: 16.w)
                            : GestureDetector(
                                key: const ValueKey('cleartoolsearch'),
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
                                    color: Colors.white.withOpacity(0.9),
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
                onTap: () => _showFilterBottomSheet(context),
                backgroundColor:
                    _hasActiveFilters ? AppColors.primary : Colors.white,
                iconColor:
                    _hasActiveFilters ? Colors.white : AppColors.textPrimary,
              ),
              SizedBox(width: 10.w),
              _buildCircleShadowButton(
                icon: _isGridView
                    ? Icons.view_list_rounded
                    : Icons.grid_view_rounded,
                onTap: () => _safeSetState(() => _isGridView = !_isGridView),
                backgroundColor: _isGridView ? AppColors.primary : Colors.white,
                iconColor:
                    _isGridView ? Colors.white : AppColors.textPrimary,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Sắp xếp theo ${_sortLabel.toLowerCase()} • ${_sortAscending ? 'tăng dần' : 'giảm dần'}',
              style: TextStyle(
                fontSize: 11.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_hasActiveFilters) ...[
            SizedBox(height: 12.h),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  if (_filterStatus != 'Tất cả')
                    _buildActiveChip(
                      text: _filterStatus,
                      color: AppColors.primary,
                      onRemove: () {
                        _safeSetState(() => _filterStatus = 'Tất cả');
                      },
                    ),
                  if (_selectedBranchId != 'all')
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future:
                          _firestore.collection('branches').doc(_selectedBranchId).get(),
                      builder: (context, snapshot) {
                        final branchName = snapshot.hasData && snapshot.data!.exists
                            ? _displayValue(snapshot.data!.data()?['name'])
                            : 'Chi nhánh';
                        return _buildActiveChip(
                          text: branchName,
                          color: AppColors.info,
                          onRemove: () {
                            _safeSetState(() {
                              _selectedBranchId = 'all';
                              _selectedRoomId = 'all';
                              _selectedBedId = 'all';
                            });
                          },
                        );
                      },
                    ),
                  if (_selectedRoomId != 'all')
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future:
                          _firestore.collection('rooms').doc(_selectedRoomId).get(),
                      builder: (context, snapshot) {
                        final roomName = snapshot.hasData && snapshot.data!.exists
                            ? _displayValue(snapshot.data!.data()?['name'])
                            : 'Phòng';
                        return _buildActiveChip(
                          text: roomName,
                          color: AppColors.warning,
                          onRemove: () {
                            _safeSetState(() {
                              _selectedRoomId = 'all';
                              _selectedBedId = 'all';
                            });
                          },
                        );
                      },
                    ),
                  if (_selectedBedId != 'all')
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future: _firestore.collection('beds').doc(_selectedBedId).get(),
                      builder: (context, snapshot) {
                        final bedName = snapshot.hasData && snapshot.data!.exists
                            ? _displayValue(snapshot.data!.data()?['bedCode'])
                            : 'Giường';
                        return _buildActiveChip(
                          text: bedName,
                          color: AppColors.success,
                          onRemove: () {
                            _safeSetState(() => _selectedBedId = 'all');
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatisticsCards(Map<String, int> stats) {
    final items = [
      _ToolStatItem(
        label: 'Thiết bị',
        value: (stats['total'] ?? 0).toString(),
        icon: Icons.build_rounded,
        color: AppColors.primary,
      ),
      _ToolStatItem(
        label: 'Hoạt động',
        value: (stats['working'] ?? 0).toString(),
        icon: Icons.check_circle_rounded,
        color: AppColors.success,
      ),
      _ToolStatItem(
        label: 'Báo cáo',
        value: (stats['reported'] ?? 0).toString(),
        icon: Icons.report_problem_rounded,
        color: AppColors.warning,
      ),
      _ToolStatItem(
        label: 'Hỏng',
        value: (stats['broken'] ?? 0).toString(),
        icon: Icons.cancel_rounded,
        color: AppColors.error,
      ),
    ];

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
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
      ),
    );
  }

  Widget _buildStatCard(_ToolStatItem item) {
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
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
      itemCount: 4,
      itemBuilder: (context, index) {
        return Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: Shimmer.fromColors(
            baseColor: AppColors.cardBg,
            highlightColor: AppColors.secondaryBg,
            child: Container(
              height: 116.h,
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(22.r),
              ),
            ),
          ),
        );
      },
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
        child: FadeTransition(
          opacity: _fadeAnimation,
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
                  isEmpty ? Icons.build_outlined : Icons.search_off_rounded,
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
                  : 'Xảy ra lỗi không xác định.',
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

  SliverList _buildListView(
    List<DocumentSnapshot<Map<String, dynamic>>> tools,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = tools[index];
          final data = doc.data() as Map<String, dynamic>;

          final name = _displayValue(data['name']);
          final num price = data['price'] ?? 0;
          final status = _displayValue(data['status']);
          final reportStatus = data['reportStatus'] ?? false;
          final imgUrl = data['imgUrl']?.toString() ?? '';
          final description = _displayValue(data['description'], fallback: '');
          final branchId = data['branchId']?.toString();
          final roomId = data['roomId']?.toString();
          final bedId = data['bedId']?.toString();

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
                  unawaited(_navigateToToolDetail(doc));
                },
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildToolAvatar(imgUrl, size: 60),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                _buildStatusChip(
                                  text: status,
                                  color: _getStatusColor(status),
                                  icon: _getStatusIcon(status),
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            _buildInfoRow(
                              icon: Icons.attach_money_rounded,
                              text: '${price.toStringAsFixed(0)} VNĐ',
                              iconColor: AppColors.primary,
                            ),
                            SizedBox(height: 7.h),
                            _buildInfoRow(
                              icon: Icons.description_outlined,
                              text: description.isEmpty ? 'Chưa có mô tả' : description,
                              iconColor: AppColors.warning,
                            ),
                            SizedBox(height: 7.h),
                            FutureBuilder<String>(
                              future: _buildLocationText(branchId, roomId, bedId),
                              builder: (context, snapshot) {
                                return _buildInfoRow(
                                  icon: Icons.location_on_rounded,
                                  text: snapshot.data ?? 'Chưa có vị trí',
                                  iconColor: AppColors.info,
                                );
                              },
                            ),
                            SizedBox(height: 10.h),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: [
                                if (reportStatus)
                                  _buildStatusChip(
                                    text: 'Có báo cáo',
                                    color: AppColors.warning,
                                    icon: Icons.report_problem_rounded,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: AppColors.textTertiary,
                        size: 16.sp,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        childCount: tools.length,
      ),
    );
  }

  SliverGrid _buildGridView(
    List<DocumentSnapshot<Map<String, dynamic>>> tools,
  ) {
    final screenWidth = 1.sw;
    final aspectRatio = screenWidth < 360
        ? 0.62
        : (screenWidth < 400 ? 0.68 : 0.74);

    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12.w,
        mainAxisSpacing: 12.h,
        childAspectRatio: aspectRatio,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = tools[index];
          final data = doc.data() as Map<String, dynamic>;

          final name = _displayValue(data['name']);
          final num price = data['price'] ?? 0;
          final status = _displayValue(data['status']);
          final reportStatus = data['reportStatus'] ?? false;
          final imgUrl = data['imgUrl']?.toString() ?? '';

          return Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.96),
              borderRadius: BorderRadius.circular(22.r),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22.r),
                onTap: () {
                  _searchFocusNode.unfocus();
                  unawaited(_navigateToToolDetail(doc));
                },
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _buildToolAvatar(imgUrl, size: 58),
                          if (reportStatus)
                            Positioned(
                              right: -2.w,
                              top: -2.h,
                              child: Container(
                                width: 18.w,
                                height: 18.w,
                                decoration: BoxDecoration(
                                  color: AppColors.warning,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: Icon(
                                  Icons.priority_high_rounded,
                                  size: 10.sp,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '${price.toStringAsFixed(0)} VNĐ',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 6.w,
                        runSpacing: 6.h,
                        alignment: WrapAlignment.center,
                        children: [
                          _buildStatusChip(
                            text: status,
                            color: _getStatusColor(status),
                          ),
                          if (reportStatus)
                            _buildStatusChip(
                              text: 'Báo cáo',
                              color: AppColors.warning,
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
        childCount: tools.length,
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
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildHeader(context),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _getToolsStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return _buildSkeletonLoader();
                        }

                        if (snapshot.hasError) {
                          return _buildErrorState(snapshot.error?.toString());
                        }

                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return Column(
                            children: [
                              _buildStatisticsCards(const {
                                'total': 0,
                                'working': 0,
                                'reported': 0,
                                'broken': 0,
                              }),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: true,
                                  title: 'Chưa có thiết bị nào',
                                  subtitle:
                                      'Hiện chưa có dữ liệu thiết bị phù hợp để hiển thị.',
                                ),
                              ),
                            ],
                          );
                        }

                        final allTools = snapshot.data!.docs;
                        final statistics = _calculateStatistics(allTools);
                        final filteredTools = _filterAndSortTools(allTools);

                        if (filteredTools.isEmpty) {
                          return Column(
                            children: [
                              _buildStatisticsCards(statistics),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy thiết bị',
                                  subtitle:
                                      'Hãy thử thay đổi từ khóa hoặc bộ lọc.',
                                ),
                              ),
                            ],
                          );
                        }

                        return RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: _onRefresh,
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
                                padding: EdgeInsets.fromLTRB(
                                  16.w,
                                  14.h,
                                  16.w,
                                  16.h,
                                ),
                                sliver: _isGridView
                                    ? _buildGridView(filteredTools)
                                    : _buildListView(filteredTools),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(height: 24.h),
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
        floatingActionButton: isCurrentUserAdmin
            ? Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.24),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: FloatingActionButton(
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                  child: Icon(
                    Icons.add_rounded,
                    size: 26.sp,
                    color: Colors.white,
                  ),
                  onPressed: () async {
                    _searchFocusNode.unfocus();
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ToolCreateScreen(),
                      ),
                    );
                    if (!mounted) return;
                    if (result == true) {
                      _safeSetState(() {});
                    }
                  },
                ),
              )
            : null,
      ),
    );
  }
}

class _ToolStatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _ToolStatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}