import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/screens/management/user_management/block_user.dart';
import 'user_detail.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();

  String searchQuery = '';
  String filterStatus = 'Tất cả';
  String sortBy = 'name';
  bool sortAscending = true;
  bool isGridView = false;
  String selectedBranchId = 'all';

  Timer? debounce;

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;

  String? currentUserId;
  bool isCurrentUserAdmin = false;

  final Map<String, String> branchNames = {};
  final Map<String, String> roomNames = {};
  final Map<String, String> bedNames = {};

  bool get hasActiveFilters =>
      filterStatus != 'Tất cả' || selectedBranchId != 'all';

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

    currentUserId = auth.currentUser?.uid;
    unawaited(checkAdminStatus());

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

  String removeDiacritics(String str) {
    const withDiacritics =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễđìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄĐÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸ';
    const withoutDiacritics =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeediiiiiooooooooooooooooouuuuuuuuuuuyyyyy'
        'AAAAAAAAAAAAAAAAAEEEEEEEEEEEDIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYY';

    String result = str;
    for (int i = 0; i < withDiacritics.length; i++) {
      result = result.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return result;
  }

  Future<void> checkAdminStatus() async {
    if (currentUserId == null) return;
    try {
      final userDoc = await firestore.collection('user').doc(currentUserId).get();
      if (!mounted) return;
      if (userDoc.exists) {
        safeSetState(() {
          isCurrentUserAdmin = (userDoc.data()?['isAdmin'] ?? false) == true;
        });
      }
    } catch (_) {}
  }

  void onSearchChanged(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      safeSetState(() => searchQuery = value.trim());
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getUsersStream() {
    return firestore.collection('user').snapshots();
  }

  String getDisplayValue(dynamic value) {
    if (value == null) return 'Chưa có';
    final str = value.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return 'Chưa có';
    return str;
  }

  Future<String> getBranchName(String? branchId) async {
    if (branchId == null || branchId.trim().isEmpty) return 'Chưa có';
    if (branchNames.containsKey(branchId)) return branchNames[branchId]!;
    try {
      final doc = await firestore.collection('branches').doc(branchId).get();
      if (doc.exists) {
        final name = getDisplayValue(doc.data()?['name']);
        branchNames[branchId] = name;
        return name;
      }
    } catch (_) {}
    return 'Chưa có';
  }

  Future<String> getRoomName(String? roomId) async {
    if (roomId == null || roomId.trim().isEmpty) return 'Chưa có';
    if (roomNames.containsKey(roomId)) return roomNames[roomId]!;
    try {
      final doc = await firestore.collection('rooms').doc(roomId).get();
      if (doc.exists) {
        final name = getDisplayValue(doc.data()?['name']);
        roomNames[roomId] = name;
        return name;
      }
    } catch (_) {}
    return 'Chưa có';
  }

  Future<String> getBedName(String? bedId) async {
    if (bedId == null || bedId.trim().isEmpty) return 'Chưa có';
    if (bedNames.containsKey(bedId)) return bedNames[bedId]!;
    try {
      final doc = await firestore.collection('beds').doc(bedId).get();
      if (doc.exists) {
        final name = getDisplayValue(doc.data()?['name']);
        bedNames[bedId] = name;
        return name;
      }
    } catch (_) {}
    return 'Chưa có';
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> filterAndSortUsers(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    final filteredUsers = users.where((user) {
      if (user.id == currentUserId) return false;

      final data = user.data();
      final isDisabled = data['isDisabled'] == true;
      final isStaff = data['isStaff'] == true;
      final isAdmin = data['isAdmin'] == true;

      if (isDisabled) return false;
      if (isStaff) return false;

      final name =
          removeDiacritics((data['name'] ?? '').toString().toLowerCase());
      final email = (data['email'] ?? '').toString().toLowerCase();
      final phone = (data['phone'] ?? '').toString().toLowerCase();
      final searchTerm = removeDiacritics(searchQuery.toLowerCase());

      if (searchQuery.isNotEmpty &&
          !name.contains(searchTerm) &&
          !email.contains(searchTerm) &&
          !phone.contains(searchTerm)) {
        return false;
      }

      if (filterStatus == 'Admin' && !isAdmin) return false;
      if (filterStatus == 'Người thường' && (isAdmin || isDisabled)) {
        return false;
      }

      if (selectedBranchId != 'all') {
        final branchId = data['branchId']?.toString() ?? '';
        if (branchId != selectedBranchId) return false;
      }

      return true;
    }).toList();

    filteredUsers.sort((a, b) {
      final aData = a.data();
      final bData = b.data();

      int comparison = 0;
      switch (sortBy) {
        case 'email':
          comparison = (aData['email'] ?? '')
              .toString()
              .compareTo((bData['email'] ?? '').toString());
          break;
        case 'warningCount':
          comparison = (aData['warningCount'] ?? 0)
              .compareTo((bData['warningCount'] ?? 0));
          break;
        case 'name':
        default:
          comparison = (aData['name'] ?? '')
              .toString()
              .compareTo((bData['name'] ?? '').toString());
      }

      return sortAscending ? comparison : -comparison;
    });

    return filteredUsers;
  }

  Map<String, int> calculateStatistics(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    final totalUsers = users.where((user) {
      if (user.id == currentUserId) return false;
      final data = user.data();
      return !(data['isStaff'] ?? false);
    }).length;

    final disabledUsers = users.where((user) {
      if (user.id == currentUserId) return false;
      final data = user.data();
      final isStaff = data['isStaff'] ?? false;
      final isDisabled = data['isDisabled'] ?? false;
      return !isStaff && isDisabled;
    }).length;

    final activeUsers = users.where((user) {
      if (user.id == currentUserId) return false;
      final data = user.data();
      final isStaff = data['isStaff'] ?? false;
      final isDisabled = data['isDisabled'] ?? false;
      return !isStaff && !isDisabled;
    }).length;

    return {
      'total': totalUsers,
      'disabled': disabledUsers,
      'active': activeUsers,
    };
  }

  Future<void> navigateToUserDetail(
    QueryDocumentSnapshot<Map<String, dynamic>> userDoc,
  ) async {
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserDetailScreen(
          userDoc: userDoc,
          isCurrentUserAdmin: isCurrentUserAdmin,
        ),
      ),
    );
    if (!mounted) return;
    safeRefresh();
  }

  Future<void> openDisabledUsersScreen() async {
    if (!mounted) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DisabledUsersScreen(
          isCurrentUserAdmin: isCurrentUserAdmin,
        ),
      ),
    );
    if (!mounted) return;
    if (result == true) safeRefresh();
  }

  Future<void> onRefresh() async {
    safeRefresh();
    await Future.delayed(const Duration(milliseconds: 300));
  }

  String get sortLabel {
    switch (sortBy) {
      case 'email':
        return 'Email';
      case 'warningCount':
        return 'Số cảnh báo';
      case 'name':
      default:
        return 'Tên';
    }
  }

  Future<void> showFilterSheet() async {
    if (!mounted) return;

    String tempFilterStatus = filterStatus;
    String tempSortBy = sortBy;
    bool tempSortAscending = sortAscending;
    String tempSelectedBranchId = selectedBranchId;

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
                        sectionLabel('VAI TRÒ'),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: ['Tất cả', 'Admin', 'Người thường']
                              .map((status) {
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
                        sectionLabel('CHI NHÁNH'),
                        SizedBox(height: 10.h),
                        FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          future: firestore.collection('branches').get(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) {
                              return Padding(
                                padding: EdgeInsets.symmetric(vertical: 8.h),
                                child: Text(
                                  'Đang tải...',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              );
                            }

                            final branches = snapshot.data!.docs;
                            return Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: [
                                buildFilterChip(
                                  label: 'Tất cả',
                                  isSelected: tempSelectedBranchId == 'all',
                                  onTap: () {
                                    setModal(() => tempSelectedBranchId = 'all');
                                  },
                                ),
                                ...branches.map((branch) {
                                  final label =
                                      getDisplayValue(branch.data()['name']);
                                  return buildFilterChip(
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
                            );
                          },
                        ),
                        SizedBox(height: 22.h),
                        sectionLabel('SẮP XẾP'),
                        SizedBox(height: 8.h),
                        buildRadioTile(
                          value: 'name',
                          groupValue: tempSortBy,
                          title: 'Tên người dùng',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile(
                          value: 'email',
                          groupValue: tempSortBy,
                          title: 'Email',
                          onChanged: (v) {
                            if (v == null) return;
                            setModal(() => tempSortBy = v);
                          },
                        ),
                        buildRadioTile(
                          value: 'warningCount',
                          groupValue: tempSortBy,
                          title: 'Số cảnh báo',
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
                                  safeSetState(() {
                                    filterStatus = tempFilterStatus;
                                    sortBy = tempSortBy;
                                    sortAscending = tempSortAscending;
                                    selectedBranchId = tempSelectedBranchId;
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

  Widget buildRadioTile({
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

  Widget buildHeader(BuildContext context) {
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
                  Icons.people_alt_rounded,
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
                      'Quản lý người dùng',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Theo dõi, lọc và kiểm tra người dùng hệ thống',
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
              if (isCurrentUserAdmin) ...[
                SizedBox(width: 8.w),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: firestore
                      .collection('user')
                      .where('isDisabled', isEqualTo: true)
                      .snapshots(),
                  builder: (context, snapshot) {
                    final count = snapshot.data?.docs.length ?? 0;
                    return Stack(
                      children: [
                        buildCircleShadowButton(
                          icon: Icons.block_rounded,
                          onTap: openDisabledUsersScreen,
                          backgroundColor: Colors.white,
                          iconColor: AppColors.error,
                          size: 46,
                        ),
                        if (count > 0)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              constraints: BoxConstraints(
                                minWidth: 18.w,
                                minHeight: 18.w,
                              ),
                              alignment: Alignment.center,
                              padding: EdgeInsets.all(4.r),
                              decoration: BoxDecoration(
                                color: AppColors.warning,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: Text(
                                count > 99 ? '99+' : count.toString(),
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 7.5.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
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
                          hintText: 'Tìm kiếm người dùng...',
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
                              key: const ValueKey('clearusersearch'),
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
                size: 46,
              ),
              SizedBox(width: 10.w),
              buildCircleShadowButton(
                icon: isGridView
                    ? Icons.view_list_rounded
                    : Icons.grid_view_rounded,
                onTap: () => safeSetState(() => isGridView = !isGridView),
                backgroundColor: isGridView ? AppColors.primary : Colors.white,
                iconColor:
                    isGridView ? Colors.white : AppColors.textPrimary,
                size: 46,
              ),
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
                  if (filterStatus != 'Tất cả')
                    buildActiveChip(
                      text: filterStatus,
                      color: AppColors.primary,
                      onRemove: () {
                        safeSetState(() => filterStatus = 'Tất cả');
                      },
                    ),
                  if (selectedBranchId != 'all')
                    FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future:
                          firestore.collection('branches').doc(selectedBranchId).get(),
                      builder: (context, snapshot) {
                        final branchName = snapshot.hasData &&
                                snapshot.data!.exists
                            ? getDisplayValue(snapshot.data!.data()?['name'])
                            : 'Chi nhánh';
                        return buildActiveChip(
                          text: branchName,
                          color: AppColors.info,
                          onRemove: () {
                            safeSetState(() => selectedBranchId = 'all');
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

  Widget buildStatisticsCards(Map<String, int> stats) {
    final items = [
      StatItem(
        label: 'Tổng user',
        value: (stats['total'] ?? 0).toString(),
        icon: Icons.people_alt_rounded,
        color: AppColors.primary,
      ),
      StatItem(
        label: 'Bị khóa',
        value: (stats['disabled'] ?? 0).toString(),
        icon: Icons.block_rounded,
        color: AppColors.error,
      ),
      StatItem(
        label: 'Hoạt động',
        value: (stats['active'] ?? 0).toString(),
        icon: Icons.check_circle_rounded,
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

  Widget buildSkeletonLoader() {
    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
      children: List.generate(
        4,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: Container(
            height: 116.h,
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
                    ? Icons.person_outline_rounded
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

  Widget buildUserAvatar(String? avatarUrl, {double size = 60}) {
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
        child: avatarUrl != null && avatarUrl.trim().isNotEmpty
            ? CachedNetworkImage(
                imageUrl: avatarUrl,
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
                  Icons.person_rounded,
                  size: (size * 0.48).sp,
                  color: AppColors.primary,
                ),
              )
            : Icon(
                Icons.person_rounded,
                size: (size * 0.48).sp,
                color: AppColors.primary,
              ),
      ),
    );
  }

  SliverList buildListView(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = users[index];
          final data = doc.data();

          final name = getDisplayValue(data['name']);
          final email = getDisplayValue(data['email']);
          final phone = getDisplayValue(data['phone']);
          final avatarUrl = data['avatarUrl']?.toString();
          final isDisabled = data['isDisabled'] == true;
          final isAdmin = data['isAdmin'] == true;
          final warningCount = data['warningCount'] ?? 0;

          final branchId = data['branchId']?.toString();
          final roomId = data['roomId']?.toString();
          final bedId = data['bedId']?.toString();

          final isFullyUnassigned =
              (branchId == null || branchId.trim().isEmpty) &&
                  (roomId == null || roomId.trim().isEmpty) &&
                  (bedId == null || bedId.trim().isEmpty);

          final isMissingBed = !isFullyUnassigned &&
              (bedId == null || bedId.trim().isEmpty);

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
                  searchFocusNode.unfocus();
                  unawaited(navigateToUserDetail(doc));
                },
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buildUserAvatar(avatarUrl, size: 60),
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
                                if (isAdmin)
                                  buildStatusChip(
                                    text: 'Admin',
                                    color: AppColors.warning,
                                  ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildInfoRow(
                              icon: Icons.email_rounded,
                              text: email,
                              iconColor: AppColors.primary,
                            ),
                            SizedBox(height: 7.h),
                            buildInfoRow(
                              icon: Icons.phone_rounded,
                              text: phone,
                              iconColor: AppColors.success,
                            ),
                            SizedBox(height: 7.h),
                            FutureBuilder<List<String>>(
                              future: Future.wait([
                                getBranchName(branchId),
                                getRoomName(roomId),
                                getBedName(bedId),
                              ]),
                              builder: (context, snapshot) {
                                final branchName =
                                    snapshot.data?.elementAtOrNull(0) ?? 'Chưa có';
                                final roomName =
                                    snapshot.data?.elementAtOrNull(1) ?? 'Chưa có';
                                final bedName =
                                    snapshot.data?.elementAtOrNull(2) ?? 'Chưa có';

                                final assignmentText = isFullyUnassigned
                                    ? 'Chưa phân phòng'
                                    : '$branchName • $roomName • $bedName';

                                return buildInfoRow(
                                  icon: Icons.business_rounded,
                                  text: assignmentText,
                                  iconColor: AppColors.info,
                                );
                              },
                            ),
                            SizedBox(height: 10.h),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: [
                                if (isDisabled)
                                  buildStatusChip(
                                    text: 'Bị khóa',
                                    color: AppColors.error,
                                    icon: Icons.block_rounded,
                                  ),
                                if (warningCount > 0)
                                  buildStatusChip(
                                    text: '$warningCount cảnh báo',
                                    color: AppColors.warning,
                                    icon: Icons.warning_amber_rounded,
                                  ),
                                if (isFullyUnassigned)
                                  buildStatusChip(
                                    text: 'Chưa phân phòng',
                                    color: AppColors.info,
                                    icon: Icons.info_outline_rounded,
                                  ),
                                if (isMissingBed)
                                  buildStatusChip(
                                    text: 'Thiếu giường',
                                    color: AppColors.error,
                                    icon: Icons.king_bed_outlined,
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
        childCount: users.length,
      ),
    );
  }

  SliverGrid buildGridView(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12.w,
        mainAxisSpacing: 12.h,
        childAspectRatio: 0.78,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final doc = users[index];
          final data = doc.data();

          final name = getDisplayValue(data['name']);
          final email = getDisplayValue(data['email']);
          final avatarUrl = data['avatarUrl']?.toString();
          final isDisabled = data['isDisabled'] == true;
          final isAdmin = data['isAdmin'] == true;
          final warningCount = data['warningCount'] ?? 0;

          final branchId = data['branchId']?.toString();
          final roomId = data['roomId']?.toString();
          final bedId = data['bedId']?.toString();

          final isFullyUnassigned =
              (branchId == null || branchId.trim().isEmpty) &&
                  (roomId == null || roomId.trim().isEmpty) &&
                  (bedId == null || bedId.trim().isEmpty);

          final isMissingBed = !isFullyUnassigned &&
              (bedId == null || bedId.trim().isEmpty);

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
                  searchFocusNode.unfocus();
                  unawaited(navigateToUserDetail(doc));
                },
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      buildUserAvatar(avatarUrl, size: 58),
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
                        email,
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 6.w,
                        runSpacing: 6.h,
                        alignment: WrapAlignment.center,
                        children: [
                          if (isAdmin)
                            buildStatusChip(
                              text: 'Admin',
                              color: AppColors.warning,
                            ),
                          if (isDisabled)
                            buildStatusChip(
                              text: 'Khóa',
                              color: AppColors.error,
                            ),
                          if (warningCount > 0)
                            buildStatusChip(
                              text: '$warningCount CB',
                              color: AppColors.warning,
                            ),
                          if (isFullyUnassigned)
                            buildStatusChip(
                              text: 'Chưa phân',
                              color: AppColors.info,
                            ),
                          if (isMissingBed)
                            buildStatusChip(
                              text: 'Thiếu giường',
                              color: AppColors.error,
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
        childCount: users.length,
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
                      stream: getUsersStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return buildSkeletonLoader();
                        }

                        if (snapshot.hasError) {
                          return buildErrorState(snapshot.error?.toString());
                        }

                        final allUsers = snapshot.data?.docs ?? [];

                        if (allUsers.isEmpty) {
                          return buildEmptyState(
                            isEmpty: true,
                            title: 'Chưa có người dùng nào',
                            subtitle:
                                'Hiện chưa có dữ liệu người dùng phù hợp để hiển thị.',
                          );
                        }

                        final statistics = calculateStatistics(allUsers);
                        final filteredUsers = filterAndSortUsers(allUsers);

                        if (filteredUsers.isEmpty) {
                          return Column(
                            children: [
                              buildStatisticsCards(statistics),
                              Expanded(
                                child: buildEmptyState(
                                  isEmpty: false,
                                  title: 'Không tìm thấy người dùng',
                                  subtitle:
                                      'Hãy thử thay đổi từ khóa hoặc bộ lọc.',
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
                                sliver: isGridView
                                    ? buildGridView(filteredUsers)
                                    : buildListView(filteredUsers),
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

extension _ListElementAtOrNull<T> on List<T> {
  T? elementAtOrNull(int index) {
    if (index < 0 || index >= length) return null;
    return this[index];
  }
}