// lib/screens/management/task_management.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/task_services.dart';
import 'package:shimmer/shimmer.dart';

import 'task_detail.dart';
import 'task_edit.dart';

class TaskManagementScreen extends StatefulWidget {
  const TaskManagementScreen({super.key});

  @override
  State<TaskManagementScreen> createState() => _TaskManagementScreenState();
}

class _TaskManagementScreenState extends State<TaskManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TaskServices _taskServices = TaskServices();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  String _filterStatus = 'Tất cả';
  String _filterType = 'all';
  String _sortBy = 'updatedAt';
  bool _sortAscending = false;
  String _selectedBranchId = 'all';

  Timer? _debounce;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;

  String? _currentUserId;
  bool _isCurrentUserAdmin = false;

  final Map<String, String> _branchNames = {};
  final Map<String, String> _userNames = {};
  final Map<String, String> _toolNames = {};

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _branches = [];
  bool _isLoadingBranches = false;

  bool get _hasActiveFilters =>
      _filterStatus != 'Tất cả' ||
      _filterType != 'all' ||
      _selectedBranchId != 'all';

  String get _sortLabel {
    switch (_sortBy) {
      case 'title':
        return 'Tiêu đề';
      case 'status':
        return 'Trạng thái';
      case 'type':
        return 'Loại task';
      case 'createdAt':
        return 'Ngày tạo';
      case 'updatedAt':
      default:
        return 'Cập nhật gần nhất';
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

    _currentUserId = _auth.currentUser?.uid;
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
    if (_currentUserId == null) return;

    try {
      final userDoc =
          await _firestore.collection('user').doc(_currentUserId).get();

      if (!mounted) return;

      if (userDoc.exists) {
        _safeSetState(() {
          _isCurrentUserAdmin = userDoc.data()?['isAdmin'] == true;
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
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _safeSetState(() {
        _searchQuery = value.trim();
      });
    });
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
      debugPrint('Error loading branches: $e');
      _safeSetState(() => _isLoadingBranches = false);
    }
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterAndSortTasks(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final filtered = tasks.where((task) {
      final data = task.data();

      if (data['isDeleted'] == true) return false;

      final title =
          _removeDiacritics((data['title'] ?? '').toString().toLowerCase());
      final description = _removeDiacritics(
        (data['description'] ?? '').toString().toLowerCase(),
      );
      final searchTerm = _removeDiacritics(_searchQuery.toLowerCase());

      if (_searchQuery.isNotEmpty &&
          !(title.contains(searchTerm) || description.contains(searchTerm))) {
        return false;
      }

      if (_filterStatus != 'Tất cả' &&
          (data['status'] ?? '').toString() != _filterStatus) {
        return false;
      }

      if (_filterType != 'all' &&
          (data['type'] ?? '').toString() != _filterType) {
        return false;
      }

      if (_selectedBranchId != 'all' &&
          (data['branchId'] ?? '').toString() != _selectedBranchId) {
        return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      final aData = a.data();
      final bData = b.data();
      int comparison = 0;

      switch (_sortBy) {
        case 'title':
          comparison = (aData['title'] ?? '')
              .toString()
              .compareTo((bData['title'] ?? '').toString());
          break;
        case 'status':
          comparison = (aData['status'] ?? '')
              .toString()
              .compareTo((bData['status'] ?? '').toString());
          break;
        case 'type':
          comparison = (aData['type'] ?? '')
              .toString()
              .compareTo((bData['type'] ?? '').toString());
          break;
        case 'createdAt':
          final aTime = aData['createdAt'] as Timestamp?;
          final bTime = bData['createdAt'] as Timestamp?;
          comparison = (aTime?.millisecondsSinceEpoch ?? 0)
              .compareTo(bTime?.millisecondsSinceEpoch ?? 0);
          break;
        case 'updatedAt':
        default:
          final aTime = aData['updatedAt'] as Timestamp?;
          final bTime = bData['updatedAt'] as Timestamp?;
          comparison = (aTime?.millisecondsSinceEpoch ?? 0)
              .compareTo(bTime?.millisecondsSinceEpoch ?? 0);
          break;
      }

      return _sortAscending ? comparison : -comparison;
    });

    return filtered;
  }

  Map<String, int> _calculateStatistics(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final activeTasks = tasks.where((task) {
      final data = task.data();
      final isDeleted = data['isDeleted'] == true;
      final status = (data['status'] ?? '').toString();
      return !isDeleted && status != 'Hoàn thành' && status != 'Hủy';
    }).toList();

    final total = activeTasks.length;

    final freeTask = activeTasks.where((task) {
      final data = task.data();
      return (data['type'] ?? '').toString() == 'free_task';
    }).length;

    final fixTool = activeTasks.where((task) {
      final data = task.data();
      return (data['type'] ?? '').toString() == 'fix_tool';
    }).length;

    final inProgress = activeTasks.where((task) {
      final data = task.data();
      return (data['status'] ?? '').toString() == 'Đang làm';
    }).length;

    return {
      'total': total,
      'freeTask': freeTask,
      'fixTool': fixTool,
      'inProgress': inProgress,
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

  Future<String> _getUserName(String userId) async {
    if (_userNames.containsKey(userId)) return _userNames[userId]!;

    try {
      final doc = await _firestore.collection('user').doc(userId).get();
      if (doc.exists) {
        final name = _displayValue(doc.data()?['name'], fallback: 'Nhân sự');
        _userNames[userId] = name;
        return name;
      }
    } catch (e) {
      debugPrint('Error loading user name: $e');
    }

    return 'Nhân sự';
  }

  Future<String> _getToolName(String toolId) async {
    if (_toolNames.containsKey(toolId)) return _toolNames[toolId]!;

    try {
      final doc = await _firestore.collection('tools').doc(toolId).get();
      if (doc.exists) {
        final name = _displayValue(doc.data()?['name'], fallback: 'Thiết bị');
        _toolNames[toolId] = name;
        return name;
      }
    } catch (e) {
      debugPrint('Error loading tool name: $e');
    }

    return 'Thiết bị';
  }

  String _getTaskTypeLabel(String type) {
    switch (type) {
      case 'fix_tool':
        return 'Fix tool';
      case 'free_task':
        return 'Task tự do';
      default:
        return 'Không xác định';
    }
  }

  Color _getTaskTypeColor(String type) {
    switch (type) {
      case 'fix_tool':
        return AppColors.warning;
      case 'free_task':
        return AppColors.info;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getTaskTypeIcon(String type) {
    switch (type) {
      case 'fix_tool':
        return Icons.build_circle_rounded;
      case 'free_task':
        return Icons.task_alt_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Mới tạo':
        return AppColors.primary;
      case 'Đang làm':
        return AppColors.info;
      case 'Tạm dừng':
        return AppColors.warning;
      case 'Hoàn thành':
        return AppColors.success;
      case 'Hủy':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'Mới tạo':
        return Icons.fiber_new_rounded;
      case 'Đang làm':
        return Icons.autorenew_rounded;
      case 'Tạm dừng':
        return Icons.pause_circle_rounded;
      case 'Hoàn thành':
        return Icons.check_circle_rounded;
      case 'Hủy':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Future<void> _navigateToTaskDetail(
    DocumentSnapshot<Map<String, dynamic>> taskDoc,
  ) async {
    FocusScope.of(context).unfocus();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          taskDoc: taskDoc,
          isCurrentUserAdmin: _isCurrentUserAdmin,
        ),
      ),
    );
  }

  Future<void> _navigateToCreateTask() async {
    FocusScope.of(context).unfocus();

    if (!_isCurrentUserAdmin) {
      _showSnackBar('Bạn không có quyền tạo task', isError: true);
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const TaskEditScreen(),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      _showSnackBar('Tạo task thành công');
    }
  }

  Future<void> _onRefresh() async {
    _safeSetState(() {});
    await Future.delayed(const Duration(milliseconds: 500));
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
          borderRadius: BorderRadius.circular(12.r),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
  }

  Widget _sectionLabel(String text) {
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

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.10)
              : AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppColors.primary : AppColors.textPrimary,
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

  Future<void> _showFilterBottomSheet() async {
    String tempFilterStatus = _filterStatus;
    String tempFilterType = _filterType;
    String tempSortBy = _sortBy;
    bool tempSortAscending = _sortAscending;
    String tempSelectedBranchId = _selectedBranchId;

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
                          children: const [
                            'Tất cả',
                            'Mới tạo',
                            'Đang làm',
                            'Tạm dừng',
                            'Hoàn thành',
                            'Hủy',
                          ].map((status) {
                            return status;
                          }).map((status) {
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
                        _sectionLabel('LOẠI TASK'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            {'value': 'all', 'label': 'Tất cả'},
                            {'value': 'free_task', 'label': 'Task tự do'},
                            {'value': 'fix_tool', 'label': 'Fix tool'},
                          ].map((item) {
                            final typeValue = item['value']!;
                            final typeLabel = item['label']!;
                            return _buildFilterChip(
                              label: typeLabel,
                              isSelected: tempFilterType == typeValue,
                              onTap: () {
                                setModal(() => tempFilterType = typeValue);
                              },
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 22.h),
                        _sectionLabel('CHI NHÁNH'),
                        SizedBox(height: 10.h),
                        if (_isLoadingBranches)
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.h),
                            child: Text(
                              'Đang tải...',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            children: [
                              _buildFilterChip(
                                label: 'Tất cả',
                                isSelected: tempSelectedBranchId == 'all',
                                onTap: () {
                                  setModal(() => tempSelectedBranchId = 'all');
                                },
                              ),
                              ..._branches.map((branch) {
                                final label =
                                    _displayValue(branch.data()['name']);
                                return _buildFilterChip(
                                  label: label,
                                  isSelected:
                                      tempSelectedBranchId == branch.id,
                                  onTap: () {
                                    setModal(() {
                                      tempSelectedBranchId = branch.id;
                                    });
                                  },
                                );
                              }),
                            ],
                          ),
                        SizedBox(height: 22.h),
                        _sectionLabel('SẮP XẾP'),
                        SizedBox(height: 8.h),
                        _buildRadioTile(
                          value: 'updatedAt',
                          groupValue: tempSortBy,
                          title: 'Cập nhật gần nhất',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'createdAt',
                          groupValue: tempSortBy,
                          title: 'Ngày tạo',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        _buildRadioTile(
                          value: 'title',
                          groupValue: tempSortBy,
                          title: 'Tiêu đề',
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
                        _buildRadioTile(
                          value: 'type',
                          groupValue: tempSortBy,
                          title: 'Loại task',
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
                                  ? 'A-Z hoặc cũ đến mới'
                                  : 'Z-A hoặc mới đến cũ',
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
                                    tempFilterType = 'all';
                                    tempSortBy = 'updatedAt';
                                    tempSortAscending = false;
                                    tempSelectedBranchId = 'all';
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
                                    _filterType = tempFilterType;
                                    _sortBy = tempSortBy;
                                    _sortAscending = tempSortAscending;
                                    _selectedBranchId = tempSelectedBranchId;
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

  Widget _buildHeader() {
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
                  Icons.assignment_rounded,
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
                      'Quản lý nhiệm vụ',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Theo dõi, lọc và kiểm tra task trong hệ thống',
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
                            hintText: 'Tìm kiếm task...',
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
                                key: const ValueKey('cleartasksearch'),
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
                onTap: _showFilterBottomSheet,
                backgroundColor:
                    _hasActiveFilters ? AppColors.primary : Colors.white,
                iconColor:
                    _hasActiveFilters ? Colors.white : AppColors.textPrimary,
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
                  if (_filterType != 'all')
                    _buildActiveChip(
                      text: _getTaskTypeLabel(_filterType),
                      color: AppColors.warning,
                      onRemove: () {
                        _safeSetState(() => _filterType = 'all');
                      },
                    ),
                  if (_selectedBranchId != 'all')
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future: _firestore
                          .collection('branches')
                          .doc(_selectedBranchId)
                          .get(),
                      builder: (context, snapshot) {
                        final branchName = snapshot.hasData &&
                                snapshot.data!.exists
                            ? _displayValue(snapshot.data!.data()?['name'])
                            : 'Chi nhánh';
                        return _buildActiveChip(
                          text: branchName,
                          color: AppColors.info,
                          onRemove: () {
                            _safeSetState(() => _selectedBranchId = 'all');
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
      _TaskStatItem(
        label: 'Chưa xong',
        value: (stats['total'] ?? 0).toString(),
        icon: Icons.assignment_late_rounded,
        color: AppColors.primary,
      ),
      _TaskStatItem(
        label: 'Task tự do',
        value: (stats['freeTask'] ?? 0).toString(),
        icon: Icons.task_alt_rounded,
        color: AppColors.info,
      ),
      _TaskStatItem(
        label: 'Fix tool',
        value: (stats['fixTool'] ?? 0).toString(),
        icon: Icons.build_circle_rounded,
        color: AppColors.warning,
      ),
      _TaskStatItem(
        label: 'Đang làm',
        value: (stats['inProgress'] ?? 0).toString(),
        icon: Icons.autorenew_rounded,
        color: AppColors.success,
      ),
    ];

    return Container(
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
    );
  }

  Widget _buildStatCard(_TaskStatItem item) {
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

  Future<String> _buildAssigneePreview(List assigneeIds) async {
    if (assigneeIds.isEmpty) return 'Chưa phân công';

    final ids = assigneeIds.map((e) => e.toString()).toList();
    final names = <String>[];

    for (final id in ids.take(2)) {
      names.add(await _getUserName(id));
    }

    if (ids.length > 2) {
      return '${names.join(', ')} +${ids.length - 2}';
    }

    return names.join(', ');
  }

  Future<String> _buildToolPreview(List toolIds) async {
    if (toolIds.isEmpty) return 'Không có tool';

    if (toolIds.length == 1) {
      return await _getToolName(toolIds.first.toString());
    }

    return '${toolIds.length} tools liên quan';
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'N/A';

    try {
      DateTime dateTime;
      if (timestamp is Timestamp) {
        dateTime = timestamp.toDate();
      } else {
        return 'N/A';
      }

      final hh = dateTime.hour.toString().padLeft(2, '0');
      final mm = dateTime.minute.toString().padLeft(2, '0');
      final dd = dateTime.day.toString().padLeft(2, '0');
      final MM = dateTime.month.toString().padLeft(2, '0');
      final yyyy = dateTime.year.toString();

      return '$dd/$MM/$yyyy • $hh:$mm';
    } catch (_) {
      return 'N/A';
    }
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

  Widget _buildMiniChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5.sp,
              color: color,
              fontWeight: FontWeight.w700,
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
                isEmpty
                    ? Icons.assignment_outlined
                    : Icons.search_off_rounded,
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
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = tasks[index];
          final data = doc.data();

          final title = _displayValue(data['title']);
          final status = _displayValue(data['status']);
          final type = (data['type'] ?? '').toString();
          final branchId = data['branchId']?.toString();
          final assigneeIds = List.from(data['assigneeIds'] ?? []);
          final toolIds = List.from(data['toolIds'] ?? []);
          final updatedAt = data['updatedAt'];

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
                onTap: () => _navigateToTaskDetail(doc),
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 60.w,
                        height: 60.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _getStatusColor(status).withOpacity(0.10),
                          border: Border.all(
                            color: _getStatusColor(status).withOpacity(0.18),
                          ),
                        ),
                        child: Icon(
                          _getStatusIcon(status),
                          size: 28.sp,
                          color: _getStatusColor(status),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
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
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: [
                                _buildStatusChip(
                                  text: _getTaskTypeLabel(type),
                                  color: _getTaskTypeColor(type),
                                  icon: _getTaskTypeIcon(type),
                                ),
                                if (toolIds.isNotEmpty)
                                  _buildMiniChip(
                                    icon: Icons.precision_manufacturing_rounded,
                                    label: '${toolIds.length} tool',
                                    color: AppColors.warning,
                                  ),
                                _buildMiniChip(
                                  icon: Icons.group_rounded,
                                  label: '${assigneeIds.length} người',
                                  color: AppColors.info,
                                ),
                              ],
                            ),
                            SizedBox(height: 10.h),
                            FutureBuilder<String>(
                              future: _getBranchName(branchId),
                              builder: (context, snapshot) {
                                return _buildInfoRow(
                                  icon: Icons.business_rounded,
                                  text: snapshot.data ?? 'Đang tải chi nhánh...',
                                  iconColor: AppColors.primary,
                                );
                              },
                            ),
                            SizedBox(height: 7.h),
                            FutureBuilder<String>(
                              future: _buildAssigneePreview(assigneeIds),
                              builder: (context, snapshot) {
                                return _buildInfoRow(
                                  icon: Icons.person_outline_rounded,
                                  text: snapshot.data ??
                                      'Đang tải người thực hiện...',
                                  iconColor: AppColors.info,
                                );
                              },
                            ),
                            if (type == 'fix_tool') ...[
                              SizedBox(height: 7.h),
                              FutureBuilder<String>(
                                future: _buildToolPreview(toolIds),
                                builder: (context, snapshot) {
                                  return _buildInfoRow(
                                    icon: Icons.build_outlined,
                                    text: snapshot.data ?? 'Đang tải tool...',
                                    iconColor: AppColors.warning,
                                  );
                                },
                              ),
                            ],
                            SizedBox(height: 7.h),
                            _buildInfoRow(
                              icon: Icons.update_rounded,
                              text: 'Cập nhật: ${_formatTimestamp(updatedAt)}',
                              iconColor: AppColors.textSecondary,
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
        childCount: tasks.length,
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
                  _buildHeader(),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _taskServices.getTasksStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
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
                                'freeTask': 0,
                                'fixTool': 0,
                                'inProgress': 0,
                              }),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: true,
                                  title: 'Chưa có task nào',
                                  subtitle:
                                      'Hiện chưa có dữ liệu nhiệm vụ phù hợp để hiển thị.',
                                ),
                              ),
                            ],
                          );
                        }

                        final allTasks = snapshot.data!.docs;
                        final statistics = _calculateStatistics(allTasks);
                        final filteredTasks = _filterAndSortTasks(allTasks);

                        if (filteredTasks.isEmpty) {
                          return Column(
                            children: [
                              _buildStatisticsCards(statistics),
                              Expanded(
                                child: _buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy task',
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
                                sliver: _buildListView(filteredTasks),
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
        floatingActionButton: _isCurrentUserAdmin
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
                  onPressed: _navigateToCreateTask,
                  child: Icon(
                    Icons.add_rounded,
                    size: 26.sp,
                    color: Colors.white,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _TaskStatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _TaskStatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}