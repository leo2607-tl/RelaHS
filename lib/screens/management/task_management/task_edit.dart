// lib/screens/management/task_edit.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/task_services.dart';

class TaskEditScreen extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>>? taskDoc;

  const TaskEditScreen({
    super.key,
    this.taskDoc,
  });

  bool get isEdit => taskDoc != null;

  @override
  State<TaskEditScreen> createState() => _TaskEditScreenState();
}

class _TaskEditScreenState extends State<TaskEditScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final TaskServices taskServices = TaskServices();

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;
  late final Animation<Offset> slideAnimation;

  bool isLoading = false;
  bool isLoadingBranches = false;
  bool isLoadingStaffs = false;
  bool isLoadingTools = false;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> branches = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> staffs = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> tools = [];

  String? selectedBranchId;
  String selectedTaskType = 'free_task';
  String selectedStatus = 'Mới tạo';

  List<String> selectedAssigneeIds = [];
  List<String> selectedToolIds = [];

  final List<String> taskTypes = const [
    'free_task',
    'fix_tool',
  ];

  void safeSetState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  String displayValue(dynamic value, {String fallback = 'N/A'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  bool get isFixTool => selectedTaskType == 'fix_tool';

  bool get isEditMode => widget.isEdit;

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
    _loadBranches();
  }

  @override
  void dispose() {
    animationController.dispose();
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  void _bindInitialData() {
    if (!widget.isEdit) return;

    final data = widget.taskDoc?.data() ?? {};

    titleController.text = displayValue(data['title'], fallback: '');
    descriptionController.text = displayValue(data['description'], fallback: '');
    selectedBranchId = data['branchId']?.toString();
    selectedTaskType = displayValue(
      data['type'],
      fallback: 'free_task',
    );
    selectedStatus = displayValue(
      data['status'],
      fallback: 'Mới tạo',
    );
    selectedAssigneeIds =
        List<String>.from((data['assigneeIds'] ?? []).map((e) => '$e'));
    selectedToolIds =
        List<String>.from((data['toolIds'] ?? []).map((e) => '$e'));
  }

  Future<void> _loadBranches() async {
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

      if (selectedBranchId != null && selectedBranchId!.isNotEmpty) {
        await Future.wait([
          _loadStaffByBranch(selectedBranchId!, keepSelection: true),
          _loadBrokenToolsByBranch(selectedBranchId!, keepSelection: true),
        ]);
      }
    } catch (e) {
      safeSetState(() => isLoadingBranches = false);
      _showSnackBar('Lỗi khi tải danh sách chi nhánh: $e', isError: true);
    }
  }

  Future<void> _loadStaffByBranch(
    String branchId, {
    bool keepSelection = false,
  }) async {
    final oldSelectedIds = List<String>.from(selectedAssigneeIds);

    safeSetState(() {
      isLoadingStaffs = true;
      staffs = [];
      if (!keepSelection) {
        selectedAssigneeIds = [];
      }
    });

    try {
      final staffSnapshot = await firestore
          .collection('user')
          .where('branchId', isEqualTo: branchId)
          .get();

      final filteredDocs = staffSnapshot.docs.where((doc) {
        final data = doc.data();
        return data['isStaff'] == true || data['isAdmin'] == true;
      }).toList()
        ..sort((a, b) {
          final aName = (a.data()['name'] ?? '').toString();
          final bName = (b.data()['name'] ?? '').toString();
          return aName.compareTo(bName);
        });

      safeSetState(() {
        staffs = filteredDocs;
        isLoadingStaffs = false;

        if (keepSelection) {
          final availableIds = staffs.map((e) => e.id).toSet();
          selectedAssigneeIds =
              oldSelectedIds.where(availableIds.contains).toList();
        }
      });
    } catch (e) {
      safeSetState(() => isLoadingStaffs = false);
      _showSnackBar('Lỗi khi tải danh sách nhân sự: $e', isError: true);
    }
  }

  Future<void> _loadBrokenToolsByBranch(
    String branchId, {
    bool keepSelection = false,
  }) async {
    final oldSelectedIds = List<String>.from(selectedToolIds);

    safeSetState(() {
      isLoadingTools = true;
      tools = [];
      if (!keepSelection) {
        selectedToolIds = [];
      }
    });

    try {
      final toolsSnapshot = await firestore
          .collection('tools')
          .where('branchId', isEqualTo: branchId)
          .get();

      final busyTaskSnapshot = await firestore
          .collection('tasks')
          .where('branchId', isEqualTo: branchId)
          .where('type', isEqualTo: 'fix_tool')
          .where('isDeleted', isEqualTo: false)
          .get();

      final currentTaskId = widget.taskDoc?.id;
      final busyToolIds = <dynamic>{};

      for (final doc in busyTaskSnapshot.docs) {
        if (currentTaskId != null && doc.id == currentTaskId) {
          continue;
        }

        final data = doc.data();
        final status = (data['status'] ?? '').toString();

        final isOpenTask =
            status == 'Mới tạo' || status == 'Đang làm' || status == 'Tạm dừng';

        if (!isOpenTask) continue;

        final taskToolIds = List.from(data['toolIds'] ?? []);
        busyToolIds.addAll(taskToolIds);
      }

      final selectedIdSet = oldSelectedIds.toSet();

      final filteredDocs = toolsSnapshot.docs.where((doc) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString();

        final isBroken = status == 'Đang chờ sửa' || status == 'Hỏng';
        if (!isBroken) {
          return widget.isEdit && selectedIdSet.contains(doc.id);
        }

        final isBusyInAnotherTask = busyToolIds.contains(doc.id);
        final isSelectedInCurrentTask = selectedIdSet.contains(doc.id);

        if (widget.isEdit) {
          return !isBusyInAnotherTask || isSelectedInCurrentTask;
        }

        return !isBusyInAnotherTask;
      }).toList()
        ..sort((a, b) {
          final aName = (a.data()['name'] ?? '').toString();
          final bName = (b.data()['name'] ?? '').toString();
          return aName.compareTo(bName);
        });

      safeSetState(() {
        tools = filteredDocs;
        isLoadingTools = false;

        if (keepSelection) {
          final availableIds = tools.map((e) => e.id).toSet();
          selectedToolIds = oldSelectedIds.where(availableIds.contains).toList();
        }
      });
    } catch (e) {
      safeSetState(() => isLoadingTools = false);
      _showSnackBar('Lỗi khi tải danh sách tool lỗi: $e', isError: true);
    }
  }

  Future<void> _onBranchChanged(String? branchId) async {
    if (isEditMode) return;

    safeSetState(() {
      selectedBranchId = branchId;
      selectedAssigneeIds = [];
      selectedToolIds = [];
      staffs = [];
      tools = [];
    });

    if (branchId == null || branchId.trim().isEmpty) return;

    await Future.wait([
      _loadStaffByBranch(branchId),
      _loadBrokenToolsByBranch(branchId),
    ]);
  }

  void _onTaskTypeChanged(String type) {
    if (isEditMode) return;

    safeSetState(() {
      selectedTaskType = type;
      if (selectedTaskType == 'free_task') {
        selectedToolIds = [];
      }
    });
  }

  String? _validateForm() {
    if (titleController.text.trim().isEmpty) {
      return 'Vui lòng nhập tiêu đề task';
    }

    if (widget.isEdit) {
      return null;
    }

    if (selectedBranchId == null || selectedBranchId!.trim().isEmpty) {
      return 'Vui lòng chọn chi nhánh';
    }

    if (selectedAssigneeIds.isEmpty) {
      return 'Vui lòng chọn ít nhất 01 người thực hiện';
    }

    if (selectedTaskType == 'fix_tool' && selectedToolIds.isEmpty) {
      return 'Task fix tool phải có ít nhất 01 tool đang chờ sửa hoặc hỏng';
    }

    return null;
  }

  Future<void> _submitTask() async {
    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final validationError = _validateForm();
    if (validationError != null) {
      _showSnackBar(validationError, isError: true);
      return;
    }

    safeSetState(() => isLoading = true);

    try {
      String result;

      if (widget.isEdit) {
        result = await taskServices.updateTask(
          taskId: widget.taskDoc!.id,
          data: {
            'title': titleController.text.trim(),
            'description': descriptionController.text.trim(),
          },
        );
      } else {
        result = await taskServices.createTask(
          title: titleController.text.trim(),
          branchId: selectedBranchId!,
          type: selectedTaskType,
          assigneeIds: List.from(selectedAssigneeIds),
          toolIds:
              selectedTaskType == 'fix_tool' ? List.from(selectedToolIds) : [],
          description: descriptionController.text.trim(),
        );
      }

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

  String _taskTypeLabel(String type) {
    return type == 'fix_tool' ? 'Task fix tool' : 'Task tự do';
  }

  Color _taskTypeColor(String type) {
    return type == 'fix_tool' ? AppColors.warning : AppColors.info;
  }

  IconData _taskTypeIcon(String type) {
    return type == 'fix_tool'
        ? Icons.build_circle_rounded
        : Icons.task_alt_rounded;
  }

  String _selectedStaffText() {
    if (selectedAssigneeIds.isEmpty) return 'Chưa chọn người thực hiện';

    final selectedDocs =
        staffs.where((doc) => selectedAssigneeIds.contains(doc.id)).toList();

    if (selectedDocs.isEmpty) return 'Chưa chọn người thực hiện';
    if (selectedDocs.length == 1) {
      return displayValue(selectedDocs.first.data()['name'], fallback: 'Nhân sự');
    }

    if (selectedDocs.length == 2) {
      return '${displayValue(selectedDocs[0].data()['name'])}, ${displayValue(selectedDocs[1].data()['name'])}';
    }

    return '${displayValue(selectedDocs[0].data()['name'])}, ${displayValue(selectedDocs[1].data()['name'])} +${selectedDocs.length - 2}';
  }

  String _selectedToolText() {
    if (selectedToolIds.isEmpty) return 'Chưa chọn tool';

    final selectedDocs =
        tools.where((doc) => selectedToolIds.contains(doc.id)).toList();

    if (selectedDocs.isEmpty) {
      return 'Đã có tool trong task nhưng chưa tải được tên tool';
    }

    if (selectedDocs.length == 1) {
      return displayValue(selectedDocs.first.data()['name'], fallback: 'Tool');
    }

    if (selectedDocs.length == 2) {
      return '${displayValue(selectedDocs[0].data()['name'])}, ${displayValue(selectedDocs[1].data()['name'])}';
    }

    return '${displayValue(selectedDocs[0].data()['name'])}, ${displayValue(selectedDocs[1].data()['name'])} +${selectedDocs.length - 2}';
  }

  Future<void> _showStaffMultiSelectSheet() async {
    if (isEditMode) return;

    if (selectedBranchId == null || selectedBranchId!.isEmpty) {
      _showSnackBar('Vui lòng chọn chi nhánh trước', isError: true);
      return;
    }

    final tempSelected = List<String>.from(selectedAssigneeIds);

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(maxHeight: 0.85.sh),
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
              child: Column(
                children: [
                  SizedBox(height: 12.h),
                  Container(
                    width: 48.w,
                    height: 5.h,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Row(
                      children: [
                        Container(
                          width: 42.w,
                          height: 42.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.info.withOpacity(0.12),
                          ),
                          child: Icon(
                            Icons.groups_rounded,
                            color: AppColors.info,
                            size: 20.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            'Chọn người thực hiện',
                            style: TextStyle(
                              fontSize: 17.sp,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: isLoadingStaffs
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : staffs.isEmpty
                            ? Center(
                                child: Text(
                                  'Không có nhân sự phù hợp trong chi nhánh',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 20.w,
                                  vertical: 8.h,
                                ),
                                itemCount: staffs.length,
                                separatorBuilder: (_, __) =>
                                    SizedBox(height: 8.h),
                                itemBuilder: (context, index) {
                                  final staff = staffs[index];
                                  final data = staff.data();
                                  final isSelected =
                                      tempSelected.contains(staff.id);

                                  return InkWell(
                                    onTap: () {
                                      setModalState(() {
                                        if (isSelected) {
                                          tempSelected.remove(staff.id);
                                        } else {
                                          tempSelected.add(staff.id);
                                        }
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(18.r),
                                    child: Container(
                                      padding: EdgeInsets.all(14.w),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.info.withOpacity(0.08)
                                            : AppColors.secondaryBg,
                                        borderRadius:
                                            BorderRadius.circular(18.r),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.info
                                              : AppColors.border,
                                          width: 1.2.w,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .radio_button_unchecked_rounded,
                                            color: isSelected
                                                ? AppColors.info
                                                : AppColors.textTertiary,
                                          ),
                                          SizedBox(width: 12.w),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  displayValue(
                                                    data['name'],
                                                    fallback: 'Nhân sự',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 14.sp,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                                SizedBox(height: 3.h),
                                                Text(
                                                  displayValue(
                                                    data['email'],
                                                    fallback: 'Không có email',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 12.sp,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size(double.infinity, 48.h),
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                            child: Text(
                              'Hủy',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              safeSetState(() {
                                selectedAssigneeIds = List<String>.from(
                                  tempSelected,
                                );
                              });
                              Navigator.pop(sheetContext);
                            },
                            style: ElevatedButton.styleFrom(
                              minimumSize: Size(double.infinity, 48.h),
                              backgroundColor: AppColors.primary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                            child: Text(
                              'Xác nhận',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showToolMultiSelectSheet() async {
    if (isEditMode) return;

    if (selectedBranchId == null || selectedBranchId!.isEmpty) {
      _showSnackBar('Vui lòng chọn chi nhánh trước', isError: true);
      return;
    }

    if (!isFixTool) return;

    final tempSelected = List<String>.from(selectedToolIds);

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(maxHeight: 0.85.sh),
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
              child: Column(
                children: [
                  SizedBox(height: 12.h),
                  Container(
                    width: 48.w,
                    height: 5.h,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Row(
                      children: [
                        Container(
                          width: 42.w,
                          height: 42.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.warning.withOpacity(0.12),
                          ),
                          child: Icon(
                            Icons.build_circle_rounded,
                            color: AppColors.warning,
                            size: 20.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            'Chọn tool cần fix',
                            style: TextStyle(
                              fontSize: 17.sp,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: isLoadingTools
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : tools.isEmpty
                            ? Center(
                                child: Padding(
                                  padding:
                                      EdgeInsets.symmetric(horizontal: 24.w),
                                  child: Text(
                                    'Không có tool nào đang chờ sửa hoặc hỏng tại chi nhánh này',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 20.w,
                                  vertical: 8.h,
                                ),
                                itemCount: tools.length,
                                separatorBuilder: (_, __) =>
                                    SizedBox(height: 8.h),
                                itemBuilder: (context, index) {
                                  final tool = tools[index];
                                  final data = tool.data();
                                  final isSelected =
                                      tempSelected.contains(tool.id);
                                  final status = displayValue(
                                    data['status'],
                                    fallback: 'N/A',
                                  );

                                  return InkWell(
                                    onTap: () {
                                      setModalState(() {
                                        if (isSelected) {
                                          tempSelected.remove(tool.id);
                                        } else {
                                          tempSelected.add(tool.id);
                                        }
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(18.r),
                                    child: Container(
                                      padding: EdgeInsets.all(14.w),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.warning
                                                .withOpacity(0.08)
                                            : AppColors.secondaryBg,
                                        borderRadius:
                                            BorderRadius.circular(18.r),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.warning
                                              : AppColors.border,
                                          width: 1.2.w,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .radio_button_unchecked_rounded,
                                            color: isSelected
                                                ? AppColors.warning
                                                : AppColors.textTertiary,
                                          ),
                                          SizedBox(width: 12.w),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  displayValue(
                                                    data['name'],
                                                    fallback: 'Thiết bị',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 14.sp,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                                SizedBox(height: 4.h),
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: 8.w,
                                                    vertical: 4.h,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: status == 'Hỏng'
                                                        ? AppColors.error
                                                            .withOpacity(0.10)
                                                        : AppColors.warning
                                                            .withOpacity(0.10),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      999.r,
                                                    ),
                                                    border: Border.all(
                                                      color: status == 'Hỏng'
                                                          ? AppColors.error
                                                          : AppColors.warning,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    status,
                                                    style: TextStyle(
                                                      fontSize: 11.sp,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: status == 'Hỏng'
                                                          ? AppColors.error
                                                          : AppColors.warning,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size(double.infinity, 48.h),
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                            child: Text(
                              'Hủy',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              safeSetState(() {
                                selectedToolIds =
                                    List<String>.from(tempSelected);
                              });
                              Navigator.pop(sheetContext);
                            },
                            style: ElevatedButton.styleFrom(
                              minimumSize: Size(double.infinity, 48.h),
                              backgroundColor: AppColors.primary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                            child: Text(
                              'Xác nhận',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget buildSectionCard({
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

  Widget buildTextField({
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
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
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
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: const BorderSide(color: AppColors.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: const BorderSide(color: AppColors.error, width: 1.6),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 14.h,
        ),
      ),
      validator: validator,
    );
  }

  Widget buildDropdownField({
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
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(icon, color: AppColors.primary, size: 20.sp),
        filled: true,
        fillColor: onChanged == null ? AppColors.cardBg : AppColors.secondaryBg,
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
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.r),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16.w,
          vertical: 14.h,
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
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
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
              'Chọn $label',
              style: TextStyle(fontSize: 14.sp),
            ),
    );
  }

  Widget buildInfoCard() {
    return Container(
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
              widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.playlist_add_circle_rounded,
              color: AppColors.primary,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              widget.isEdit
                  ? 'Khi chỉnh sửa task, bạn chỉ được cập nhật tiêu đề và mô tả. Các thông tin phân công, chi nhánh, loại task, tool và trạng thái được khóa để đảm bảo đúng nghiệp vụ.'
                  : 'Task tự do không cần tool. Task fix tool bắt buộc phải chọn ít nhất 01 tool đang chờ sửa hoặc hỏng tại đúng chi nhánh.',
              style: TextStyle(
                fontSize: 13.sp,
                color: AppColors.textSecondary,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTaskTypeSelector() {
    final bool isLocked = isEditMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildSectionTitle('Loại task'),
        SizedBox(height: 12.h),
        Row(
          children: taskTypes.map((type) {
            final isSelected = selectedTaskType == type;
            final color = _taskTypeColor(type);

            return Expanded(
              child: GestureDetector(
                onTap: isLocked ? null : () => _onTaskTypeChanged(type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: EdgeInsets.only(
                    right: type == taskTypes.first ? 8.w : 0,
                    left: type == taskTypes.last ? 8.w : 0,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 16.h,
                  ),
                  decoration: BoxDecoration(
                    color: isLocked
                        ? AppColors.cardBg
                        : isSelected
                            ? color.withOpacity(0.10)
                            : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(
                      color: isLocked
                          ? AppColors.border
                          : isSelected
                              ? color
                              : AppColors.border,
                      width: isSelected && !isLocked ? 1.4.w : 1.w,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isLocked
                            ? Colors.black.withOpacity(0.02)
                            : isSelected
                                ? color.withOpacity(0.10)
                                : Colors.black.withOpacity(0.03),
                        blurRadius: 12.r,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _taskTypeIcon(type),
                        color: isLocked ? AppColors.textSecondary : color,
                        size: 24.sp,
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        _taskTypeLabel(type),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: isLocked
                              ? AppColors.textSecondary
                              : isSelected
                                  ? color
                                  : AppColors.textPrimary,
                        ),
                      ),
                      if (isLocked) ...[
                        SizedBox(height: 6.h),
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14.sp,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget buildGuideCard() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: AppColors.border,
          width: 1.w,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildGuideItem(
            'Task tự do:',
            'Không cần chọn tool, ví dụ quét nhà, kiểm tra khu vực, hỗ trợ vận hành.',
          ),
          SizedBox(height: 8.h),
          buildGuideItem(
            'Task fix tool:',
            'Phải chọn tool bị lỗi/chờ sửa để xác định đúng chi nhánh và thiết bị liên quan.',
          ),
          SizedBox(height: 8.h),
          buildGuideItem(
            isEditMode ? 'Chỉnh sửa task:' : 'Đổi chi nhánh:',
            isEditMode
                ? 'Chỉ được sửa tiêu đề và mô tả. Muốn đổi chi nhánh, nhân sự hoặc tool, hãy tạo task mới.'
                : 'Hệ thống sẽ reset người thực hiện và tool đã chọn để tránh lệch dữ liệu.',
          ),
        ],
      ),
    );
  }

  Widget buildGuideItem(String title, String desc) {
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
                  text: '$title ',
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

  Widget buildPickerField({
    required String label,
    required IconData icon,
    required String valueText,
    required VoidCallback? onTap,
    required Color accentColor,
    String? helperText,
  }) {
    final bool isReadOnly = onTap == null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: isReadOnly ? AppColors.cardBg : AppColors.secondaryBg,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isReadOnly ? AppColors.border : accentColor.withOpacity(0.35),
            width: 1.w,
          ),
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
              child: Icon(
                icon,
                color: accentColor,
                size: 20.sp,
              ),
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
                  SizedBox(height: 4.h),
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
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              isReadOnly
                  ? Icons.lock_outline_rounded
                  : Icons.chevron_right_rounded,
              color: isReadOnly ? AppColors.textTertiary : accentColor,
              size: 22.sp,
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSelectedChipList({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> source,
    required List<String> selectedIds,
    required String Function(Map<String, dynamic>) labelBuilder,
    required Color color,
    required void Function(String id)? onRemove,
    String emptyText = 'Chưa có dữ liệu được chọn',
    bool readOnly = false,
  }) {
    final selectedDocs =
        source.where((doc) => selectedIds.contains(doc.id)).toList();

    if (selectedDocs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          emptyText,
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: selectedDocs.map((doc) {
        final data = doc.data();
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: 10.w,
            vertical: 8.h,
          ),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(
              color: color.withOpacity(0.35),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                labelBuilder(data),
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              if (!readOnly) ...[
                SizedBox(width: 6.w),
                GestureDetector(
                  onTap: () => onRemove?.call(doc.id),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16.sp,
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget buildStatusInfoCard() {
    final String shownStatus = isEditMode
        ? displayValue(widget.taskDoc?.data()?['status'], fallback: 'Mới tạo')
        : 'Mới tạo';

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: AppColors.primary.withOpacity(0.16),
          width: 1.w,
        ),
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
              Icons.settings_suggest_rounded,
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
                  'TRẠNG THÁI',
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  shownStatus,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isEditMode
                      ? 'Trạng thái được cập nhật theo tiến độ xử lý của staff, không chỉnh sửa tại đây.'
                      : 'Task mới tạo sẽ mặc định có trạng thái Mới tạo.',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildSubmitButton() {
    final isEdit = widget.isEdit;

    return SizedBox(
      width: double.infinity,
      height: 54.h,
      child: ElevatedButton(
        onPressed: isLoading ? null : _submitTask,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.textTertiary.withOpacity(0.4),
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
                  color: Colors.white,
                  strokeWidth: 2.8,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isEdit
                        ? Icons.save_outlined
                        : Icons.add_circle_outline_rounded,
                    size: 21.sp,
                    color: Colors.white,
                  ),
                  SizedBox(width: 10.w),
                  Text(
                    isEdit ? 'Lưu thay đổi' : 'Tạo task',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget buildHeaderCard(bool isEdit) {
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
              isEdit ? Icons.edit_note_rounded : Icons.playlist_add_rounded,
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
                  isEdit ? 'Chỉnh sửa task' : 'Tạo task mới',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isEdit
                      ? 'Cập nhật tiêu đề và mô tả theo quy trình hiện tại'
                      : 'Tạo và phân công nhiệm vụ theo chi nhánh',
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

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.isEdit;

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
              opacity: fadeAnimation,
              child: SlideTransition(
                position: slideAnimation,
                child: Column(
                  children: [
                    buildHeaderCard(isEdit),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                        child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              buildSectionCard(
                                children: [
                                  buildInfoCard(),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              buildSectionCard(
                                children: [
                                  buildTaskTypeSelector(),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              buildSectionCard(
                                children: [
                                  buildSectionTitle('Thông tin task'),
                                  SizedBox(height: 16.h),
                                  buildTextField(
                                    controller: titleController,
                                    label: 'Tiêu đề task',
                                    icon: Icons.task_alt_rounded,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Vui lòng nhập tiêu đề task';
                                      }
                                      return null;
                                    },
                                  ),
                                  SizedBox(height: 16.h),
                                  buildTextField(
                                    controller: descriptionController,
                                    label: 'Mô tả chi tiết',
                                    icon: Icons.description_outlined,
                                    maxLines: 4,
                                  ),
                                ],
                              ),
                              SizedBox(height: 14.h),
                              buildSectionCard(
                                children: [
                                  buildSectionTitle('Phân công & phạm vi'),
                                  SizedBox(height: 12.h),
                                  buildGuideCard(),
                                  SizedBox(height: 16.h),
                                  buildDropdownField(
                                    label: 'Chi nhánh',
                                    icon: Icons.business_rounded,
                                    value: selectedBranchId,
                                    items: branches.map((branch) {
                                      final data = branch.data();
                                      return DropdownMenuItem<String>(
                                        value: branch.id,
                                        child: Text(displayValue(data['name'])),
                                      );
                                    }).toList(),
                                    onChanged: isEdit
                                        ? null
                                        : (value) {
                                            _onBranchChanged(value);
                                          },
                                    isLoading: isLoadingBranches,
                                  ),
                                  SizedBox(height: 16.h),
                                  buildStatusInfoCard(),
                                  SizedBox(height: 16.h),
                                  buildPickerField(
                                    label: 'Người thực hiện',
                                    icon: Icons.groups_rounded,
                                    valueText: _selectedStaffText(),
                                    helperText: isEdit
                                        ? 'Không thể thay đổi khi chỉnh sửa. Muốn đổi nhân sự, hãy tạo task mới.'
                                        : 'Có thể chọn nhiều người theo chi nhánh',
                                    accentColor: AppColors.info,
                                    onTap: isEdit
                                        ? null
                                        : _showStaffMultiSelectSheet,
                                  ),
                                  SizedBox(height: 12.h),
                                  buildSelectedChipList(
                                    source: staffs,
                                    selectedIds: selectedAssigneeIds,
                                    labelBuilder: (data) => displayValue(
                                      data['name'],
                                      fallback: 'Nhân sự',
                                    ),
                                    color: AppColors.info,
                                    onRemove: isEdit
                                        ? null
                                        : (id) {
                                            safeSetState(() {
                                              selectedAssigneeIds.remove(id);
                                            });
                                          },
                                    readOnly: isEdit,
                                    emptyText: 'Chưa chọn người thực hiện',
                                  ),
                                  if (isFixTool) ...[
                                    SizedBox(height: 20.h),
                                    buildPickerField(
                                      label: 'Tool liên quan',
                                      icon: Icons.build_circle_outlined,
                                      valueText: _selectedToolText(),
                                      helperText: isEdit
                                          ? 'Không thể thay đổi khi chỉnh sửa. Muốn đổi tool, hãy tạo task mới.'
                                          : 'Chỉ hiển thị tool đang chờ sửa hoặc hỏng của chi nhánh',
                                      accentColor: AppColors.warning,
                                      onTap: isEdit
                                          ? null
                                          : _showToolMultiSelectSheet,
                                    ),
                                    SizedBox(height: 12.h),
                                    buildSelectedChipList(
                                      source: tools,
                                      selectedIds: selectedToolIds,
                                      labelBuilder: (data) => displayValue(
                                        data['name'],
                                        fallback: 'Tool',
                                      ),
                                      color: AppColors.warning,
                                      onRemove: isEdit
                                          ? null
                                          : (id) {
                                              safeSetState(() {
                                                selectedToolIds.remove(id);
                                              });
                                            },
                                      readOnly: isEdit,
                                      emptyText: 'Chưa chọn tool cần fix',
                                    ),
                                  ],
                                ],
                              ),
                              SizedBox(height: 18.h),
                              buildSubmitButton(),
                              SizedBox(height: 10.h),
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