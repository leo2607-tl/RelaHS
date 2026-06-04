import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/contract_management/contract_detail.dart';
import 'package:homestay/screens/management/contract_management/contract_edit.dart';

enum ContractSortBy {
  updatedAt,
  createdAt,
  moveInDate,
  endDate,
  status,
}

class ContractManagementScreen extends StatefulWidget {
  final String userId;
  final String? userName;
  final bool isCurrentUserAdmin;

  const ContractManagementScreen({
    super.key,
    required this.userId,
    this.userName,
    this.isCurrentUserAdmin = false,
  });

  @override
  State<ContractManagementScreen> createState() =>
      _ContractManagementScreenState();
}

class _ContractManagementScreenState extends State<ContractManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();

  Timer? debounce;

  String searchQuery = '';
  String? selectedStatus;
  ContractSortBy sortBy = ContractSortBy.updatedAt;
  bool sortAscending = false;

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;

  static const List<String> validStatuses = [
    'active',
    'expired',
    'terminated',
    'pending_extension',
  ];

  bool get hasActiveFilters => selectedStatus != null;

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

    searchFocusNode.addListener(safeRefresh);
    searchController.addListener(safeRefresh);

    animationController.forward();
  }

  @override
  void dispose() {
    debounce?.cancel();
    animationController.dispose();
    searchController.removeListener(safeRefresh);
    searchFocusNode.removeListener(safeRefresh);
    searchController.dispose();
    searchFocusNode.dispose();
    scrollController.dispose();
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

  Stream<QuerySnapshot<Map<String, dynamic>>> contractsStream() {
    return firestore
        .collection('contracts')
        .where('userId', isEqualTo: widget.userId)
        .where('isDeleted', isEqualTo: false)
        .snapshots();
  }

  void onSearchChanged(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      safeSetState(() => searchQuery = value.trim());
    });
  }

  String removeDiacritics(String input) {
    const withDiacritics =
        'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệđìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆĐÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴđĐ';
    const withoutDiacritics =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeediiiiiooooooooooooooooouuuuuuuuuuuyyyyyAAAAAAAAAAAAAAAAAEEEEEEEEEEEDIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYdD';

    var result = input;
    for (int i = 0; i < withDiacritics.length; i++) {
      result = result.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return result;
  }

  String displayValue(dynamic value, {String fallback = 'Chưa có'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String contractName(Map<String, dynamic> data) {
    return displayValue(data['name'], fallback: 'Hợp đồng không tên');
  }

  String contractDescription(Map<String, dynamic> data) {
    return displayValue(data['description'], fallback: '');
  }

  String normalizeStatus(dynamic raw) {
    final status = (raw ?? '').toString().trim();
    if (validStatuses.contains(status)) return status;
    return '';
  }

  String statusLabel(String status) {
    switch (normalizeStatus(status)) {
      case 'active':
        return 'Đang hiệu lực';
      case 'expired':
        return 'Đã hết hạn';
      case 'terminated':
        return 'Đã chấm dứt';
      case 'pending_extension':
        return 'Chờ gia hạn';
      default:
        return 'Không rõ';
    }
  }

  Color statusColor(String status) {
    switch (normalizeStatus(status)) {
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

  IconData statusIcon(String status) {
    switch (normalizeStatus(status)) {
      case 'active':
        return Icons.verified_outlined;
      case 'expired':
        return Icons.event_busy;
      case 'terminated':
        return Icons.cancel_outlined;
      case 'pending_extension':
        return Icons.hourglass_bottom;
      default:
        return Icons.description_outlined;
    }
  }

  String typeLabel(String type) {
    switch (type.toString().trim()) {
      case 'rental_contract':
        return 'Hợp đồng thuê nhà';
      case 'other_contract':
        return 'Hợp đồng khác';
      default:
        return 'Không rõ loại';
    }
  }

  Color typeColor(String type) {
    switch (type.toString().trim()) {
      case 'rental_contract':
        return AppColors.info;
      case 'other_contract':
        return AppColors.warning;
      default:
        return AppColors.textSecondary;
    }
  }

  DateTime? toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String formatDateOnly(dynamic value) {
    final date = toDateTime(value);
    if (date == null) return 'Chưa có';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd/$mm/$yyyy';
  }

  String formatDateTime(dynamic value) {
    final date = toDateTime(value);
    if (date == null) return 'N/A';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    final hh = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy • $hh:$min';
  }

  int compareDate(dynamic a, dynamic b) {
    final aTime = toDateTime(a)?.millisecondsSinceEpoch ?? 0;
    final bTime = toDateTime(b)?.millisecondsSinceEpoch ?? 0;
    return aTime.compareTo(bTime);
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> filterAndSortContracts(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final searchTerm = removeDiacritics(searchQuery.toLowerCase());

    final filtered = docs.where((doc) {
      final data = doc.data();

      final name = removeDiacritics(contractName(data).toLowerCase());
      final description =
          removeDiacritics(contractDescription(data).toLowerCase());
      final status = normalizeStatus(data['status']);

      final matchesSearch = searchQuery.isEmpty ||
          name.contains(searchTerm) ||
          description.contains(searchTerm);

      final matchesStatus =
          selectedStatus == null ? true : status == selectedStatus;

      return matchesSearch && matchesStatus;
    }).toList();

    filtered.sort((a, b) {
      final aData = a.data();
      final bData = b.data();

      int comparison = 0;
      switch (sortBy) {
        case ContractSortBy.updatedAt:
          comparison = compareDate(aData['updatedAt'], bData['updatedAt']);
          break;
        case ContractSortBy.createdAt:
          comparison = compareDate(aData['createdAt'], bData['createdAt']);
          break;
        case ContractSortBy.moveInDate:
          comparison = compareDate(aData['moveInDate'], bData['moveInDate']);
          break;
        case ContractSortBy.endDate:
          comparison = compareDate(aData['endDate'], bData['endDate']);
          break;
        case ContractSortBy.status:
          comparison =
              statusLabel(aData['status']).compareTo(statusLabel(bData['status']));
          break;
      }

      return sortAscending ? comparison : -comparison;
    });

    return filtered;
  }

  Map<String, int> calculateStatistics(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    int total = docs.length;
    int active = 0;
    int expired = 0;
    int terminated = 0;
    int pendingExtension = 0;

    for (final doc in docs) {
      final status = normalizeStatus(doc.data()['status']);
      switch (status) {
        case 'active':
          active++;
          break;
        case 'expired':
          expired++;
          break;
        case 'terminated':
          terminated++;
          break;
        case 'pending_extension':
          pendingExtension++;
          break;
      }
    }

    return {
      'total': total,
      'active': active,
      'expired': expired,
      'terminated': terminated,
      'pending_extension': pendingExtension,
    };
  }

  Future<void> onRefresh() async {
    safeRefresh();
    await Future.delayed(const Duration(milliseconds: 300));
  }

  void showSnackBar(String message, {bool isError = false}) {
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

  Future<void> openCreateScreen() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractEditScreen(userId: widget.userId),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      showSnackBar('Tạo hợp đồng thành công');
      safeRefresh();
    }
  }

  Future<void> openDetailScreen(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractDetailScreen(
          userId: widget.userId,
          contractDoc: doc,
          isCurrentUserAdmin: widget.isCurrentUserAdmin,
        ),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      showSnackBar('Đã cập nhật hợp đồng');
      safeRefresh();
    }
  }

  String get sortLabel {
    switch (sortBy) {
      case ContractSortBy.updatedAt:
        return 'Cập nhật';
      case ContractSortBy.createdAt:
        return 'Ngày tạo';
      case ContractSortBy.moveInDate:
        return 'Ngày vào ở';
      case ContractSortBy.endDate:
        return 'Ngày hết hạn';
      case ContractSortBy.status:
        return 'Trạng thái';
    }
  }

  Future<void> showFilterSheet() async {
    if (!mounted) return;

    String? tempSelectedStatus = selectedStatus;
    ContractSortBy tempSortBy = sortBy;
    bool tempSortAscending = sortAscending;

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
                          'Bộ lọc sắp xếp',
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 18.h),
                        sectionLabel('TRẠNG THÁI'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            buildFilterChip(
                              label: 'Tất cả',
                              isSelected: tempSelectedStatus == null,
                              onTap: () {
                                setModal(() => tempSelectedStatus = null);
                              },
                            ),
                            ...[
                              {'value': 'active', 'label': 'Đang hiệu lực'},
                              {'value': 'expired', 'label': 'Đã hết hạn'},
                              {'value': 'terminated', 'label': 'Đã chấm dứt'},
                              {
                                'value': 'pending_extension',
                                'label': 'Chờ gia hạn'
                              },
                            ].map(
                              (item) => buildFilterChip(
                                label: item['label']!,
                                isSelected: tempSelectedStatus == item['value'],
                                onTap: () {
                                  setModal(() {
                                    tempSelectedStatus = item['value'];
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 22.h),
                        sectionLabel('SẮP XẾP'),
                        SizedBox(height: 8.h),
                        buildRadioTile<ContractSortBy>(
                          value: ContractSortBy.updatedAt,
                          groupValue: tempSortBy,
                          title: 'Cập nhật gần nhất',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile<ContractSortBy>(
                          value: ContractSortBy.createdAt,
                          groupValue: tempSortBy,
                          title: 'Ngày tạo',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile<ContractSortBy>(
                          value: ContractSortBy.moveInDate,
                          groupValue: tempSortBy,
                          title: 'Ngày vào ở',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile<ContractSortBy>(
                          value: ContractSortBy.endDate,
                          groupValue: tempSortBy,
                          title: 'Ngày hết hợp đồng',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile<ContractSortBy>(
                          value: ContractSortBy.status,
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
                                  ? 'Cũ đến mới hoặc A-Z'
                                  : 'Mới đến cũ hoặc Z-A',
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
                                    tempSelectedStatus = null;
                                    tempSortBy = ContractSortBy.updatedAt;
                                    tempSortAscending = false;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.border),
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
                                  safeSetState(() {
                                    selectedStatus = tempSelectedStatus;
                                    sortBy = tempSortBy;
                                    sortAscending = tempSortAscending;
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

  Widget sectionLabel(String text) {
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

  Widget buildRadioTile<T>({
    required T value,
    required T groupValue,
    required String title,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: AppColors.secondaryBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.border),
      ),
      child: RadioListTile<T>(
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

  Widget buildFilterChip({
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

  Widget buildActiveChip({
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

  Widget buildCircleShadowButton({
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

  Widget buildHeader(BuildContext context) {
    final titleName = (widget.userName ?? '').trim().isEmpty
        ? 'Người dùng'
        : widget.userName!.trim();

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
                  Icons.description_rounded,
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
                      'Hợp đồng của $titleName',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Theo dõi, lọc và quản lý hợp đồng của người dùng',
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
              if (hasActiveFilters)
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
                    color: searchFocusNode.hasFocus
                        ? AppColors.primary.withOpacity(0.06)
                        : AppColors.secondaryBg,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: searchFocusNode.hasFocus
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: searchFocusNode.hasFocus
                            ? AppColors.primary.withOpacity(0.08)
                            : Colors.black.withOpacity(0.03),
                        blurRadius: searchFocusNode.hasFocus ? 14 : 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: searchFocusNode.hasFocus
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        size: 19.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          focusNode: searchFocusNode,
                          onChanged: onSearchChanged,
                          textInputAction: TextInputAction.search,
                          cursorColor: AppColors.primary,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm kiếm hợp đồng...',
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
                        child: searchController.text.trim().isEmpty
                            ? SizedBox(width: 16.w)
                            : GestureDetector(
                                key: const ValueKey('clearcontractsearch'),
                                onTap: () {
                                  searchController.clear();
                                  onSearchChanged('');
                                  safeRefresh();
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
              buildCircleShadowButton(
                icon: Icons.tune_rounded,
                onTap: showFilterSheet,
                backgroundColor:
                    hasActiveFilters ? AppColors.primary : Colors.white,
                iconColor:
                    hasActiveFilters ? Colors.white : AppColors.textPrimary,
              ),
              SizedBox(width: 10.w),
            ],
          ),
          SizedBox(height: 12.h),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Sắp xếp theo ${sortLabel.toLowerCase()} • ${sortAscending ? 'tăng dần' : 'giảm dần'}',
              style: TextStyle(
                fontSize: 11.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (hasActiveFilters) ...[
            SizedBox(height: 12.h),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  if (selectedStatus != null)
                    buildActiveChip(
                      text: statusLabel(selectedStatus!),
                      color: statusColor(selectedStatus!),
                      onRemove: () {
                        safeSetState(() => selectedStatus = null);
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

  Widget buildStatisticsCards(Map<String, int> stats) {
    final items = [
      StatItem(
        label: 'Tổng số',
        value: (stats['total'] ?? 0).toString(),
        icon: Icons.description_outlined,
        color: AppColors.primary,
      ),
      StatItem(
        label: 'Hiệu lực',
        value: (stats['active'] ?? 0).toString(),
        icon: Icons.verified_outlined,
        color: AppColors.success,
      ),
      StatItem(
        label: 'Gia hạn',
        value: (stats['pending_extension'] ?? 0).toString(),
        icon: Icons.hourglass_bottom,
        color: AppColors.warning,
      ),
      StatItem(
        label: 'Hết hạn',
        value: (stats['expired'] ?? 0).toString(),
        icon: Icons.event_busy,
        color: AppColors.error,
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
                  child: buildStatCard(entry.value),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget buildStatCard(StatItem item) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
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

  Widget buildInfoRow({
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

  Widget buildSkeletonLoader() {
    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
      children: List.generate(
        4,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: Container(
            height: 132.h,
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(22.r),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildEmptyState({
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
                    ? Icons.description_outlined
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

  Widget buildErrorState(String? error) {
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
              onPressed: safeRefresh,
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

  SliverList buildListView(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> contracts,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = contracts[index];
          final data = doc.data();

          final name = contractName(data);
          final type = (data['type'] ?? '').toString();
          final status = normalizeStatus(data['status']);
          final moveInDate = data['moveInDate'];
          final endDate = data['endDate'];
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
                onTap: () => openDetailScreen(doc),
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
                          color: AppColors.primary.withOpacity(0.10),
                          border: Border.all(
                            color: AppColors.primary.withOpacity(0.18),
                          ),
                        ),
                        child: Icon(
                          Icons.description_rounded,
                          size: 28.sp,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 8.h),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: [
                                buildStatusChip(
                                  text: statusLabel(status),
                                  color: statusColor(status),
                                  icon: statusIcon(status),
                                ),
                                buildStatusChip(
                                  text: typeLabel(type),
                                  color: typeColor(type),
                                ),
                              ],
                            ),
                            SizedBox(height: 10.h),
                            buildInfoRow(
                              icon: Icons.login_outlined,
                              text: 'Ngày vào ở: ${formatDateOnly(moveInDate)}',
                              iconColor: AppColors.success,
                            ),
                            SizedBox(height: 7.h),
                            buildInfoRow(
                              icon: Icons.event_busy_outlined,
                              text: 'Ngày hết hợp đồng: ${formatDateOnly(endDate)}',
                              iconColor: AppColors.error,
                            ),
                            SizedBox(height: 7.h),
                            buildInfoRow(
                              icon: Icons.update_rounded,
                              text: 'Cập nhật: ${formatDateTime(updatedAt)}',
                              iconColor: AppColors.info,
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
        childCount: contracts.length,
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
                  buildHeader(context),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: contractsStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return buildSkeletonLoader();
                        }

                        if (snapshot.hasError) {
                          return buildErrorState(snapshot.error?.toString());
                        }

                        final allContracts = snapshot.data?.docs ?? [];
                        final statistics = calculateStatistics(allContracts);
                        final filteredContracts =
                            filterAndSortContracts(allContracts);

                        if (allContracts.isEmpty) {
                          return Column(
                            children: [
                              buildStatisticsCards(const {
                                'total': 0,
                                'active': 0,
                                'expired': 0,
                                'terminated': 0,
                                'pending_extension': 0,
                              }),
                              Expanded(
                                child: buildEmptyState(
                                  isEmpty: true,
                                  title: 'Chưa có hợp đồng nào',
                                  subtitle:
                                      'Người dùng này chưa có dữ liệu hợp đồng.',
                                ),
                              ),
                            ],
                          );
                        }

                        if (filteredContracts.isEmpty) {
                          return Column(
                            children: [
                              buildStatisticsCards(statistics),
                              Expanded(
                                child: buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy hợp đồng',
                                  subtitle:
                                      'Hãy thử đổi từ khóa tìm kiếm hoặc bộ lọc.',
                                ),
                              ),
                            ],
                          );
                        }

                        return RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: onRefresh,
                          child: CustomScrollView(
                            controller: scrollController,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: buildStatisticsCards(statistics),
                              ),
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  16.w,
                                  14.h,
                                  16.w,
                                  16.h,
                                ),
                                sliver: buildListView(filteredContracts),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(height: 90.h),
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
        floatingActionButton: widget.isCurrentUserAdmin
            ? Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(18.r),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: FloatingActionButton(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  onPressed: openCreateScreen,
                  child: Icon(
                    Icons.add_rounded,
                    size: 28.sp,
                    color: Colors.white,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}