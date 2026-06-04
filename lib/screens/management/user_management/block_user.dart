import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:shimmer/shimmer.dart';

import 'user_detail.dart';

class DisabledUsersScreen extends StatefulWidget {
  final bool isCurrentUserAdmin;

  const DisabledUsersScreen({
    super.key,
    required this.isCurrentUserAdmin,
  });

  @override
  State<DisabledUsersScreen> createState() => DisabledUsersScreenState();
}

class DisabledUsersScreenState extends State<DisabledUsersScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();

  String searchQuery = '';
  bool isGridView = false;

  late final AnimationController animationController;
  late final Animation<double> fadeAnimation;
  late final Animation<Offset> slideAnimation;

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

    searchFocusNode.addListener(safeRefresh);
    searchController.addListener(safeRefresh);
    animationController.forward();
  }

  @override
  void dispose() {
    searchFocusNode.removeListener(safeRefresh);
    searchController.removeListener(safeRefresh);
    animationController.dispose();
    searchController.dispose();
    searchFocusNode.dispose();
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

  Stream<QuerySnapshot<Map<String, dynamic>>> getDisabledUsersStream() {
    return firestore
        .collection('user')
        .where('isDisabled', isEqualTo: true)
        .snapshots();
  }

  String getDisplayValue(dynamic value) {
    if (value == null) return 'Chưa có';
    final text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return 'Chưa có';
    return text;
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> filterUsers(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    if (searchQuery.trim().isEmpty) return users;

    final searchTerm = searchQuery.toLowerCase().trim();

    return users.where((user) {
      final data = user.data();
      final name = (data['name'] ?? '').toString().toLowerCase();
      final email = (data['email'] ?? '').toString().toLowerCase();
      final phone = (data['phone'] ?? '').toString().toLowerCase();

      return name.contains(searchTerm) ||
          email.contains(searchTerm) ||
          phone.contains(searchTerm);
    }).toList();
  }

  Map<String, int> calculateStatistics(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> users,
  ) {
    int admins = 0;
    int warnings = 0;

    for (final user in users) {
      final data = user.data();
      if (data['isAdmin'] == true) admins++;
      final count = data['warningCount'] ?? 0;
      if (count is int && count > 0) warnings++;
    }

    return {
      'total': users.length,
      'admins': admins,
      'warnings': warnings,
    };
  }

  Future<void> navigateToUserDetail(
    QueryDocumentSnapshot<Map<String, dynamic>> userDoc,
  ) async {
    if (!mounted) return;

    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => UserDetailScreen(
          userDoc: userDoc,
          isCurrentUserAdmin: widget.isCurrentUserAdmin,
        ),
        transitionsBuilder: (_, animation, __, child) {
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
    safeRefresh();
  }

  Future<void> onRefresh() async {
    safeRefresh();
    await Future.delayed(const Duration(milliseconds: 250));
  }

  void clearSearch() {
    searchController.clear();
    safeSetState(() {
      searchQuery = '';
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: FocusScope.of(context).unfocus,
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
                    buildHeader(),
                    Expanded(
                      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: getDisabledUsersStream(),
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
                              isSearch: false,
                              title: 'Không có người dùng bị khóa',
                              subtitle:
                                  'Hiện tại chưa có tài khoản nào bị vô hiệu hóa.',
                            );
                          }

                          final stats = calculateStatistics(allUsers);
                          final filteredUsers = filterUsers(allUsers);

                          if (filteredUsers.isEmpty) {
                            return Column(
                              children: [
                                buildStatisticsCards(stats),
                                Expanded(
                                  child: buildEmptyState(
                                    isSearch: true,
                                    title: 'Không tìm thấy kết quả',
                                    subtitle:
                                        'Hãy thử từ khóa khác để tìm người dùng bị khóa.',
                                  ),
                                ),
                              ],
                            );
                          }

                          return RefreshIndicator(
                            color: AppColors.error,
                            onRefresh: onRefresh,
                            child: CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                SliverToBoxAdapter(
                                  child: buildStatisticsCards(stats),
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
                                  child: SizedBox(height: 80.h),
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
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.error.withOpacity(0.12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.error.withOpacity(0.10),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.block_rounded,
                  color: AppColors.error,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Người dùng bị khóa',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Theo dõi các tài khoản đã bị vô hiệu hóa',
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
              SizedBox(width: 10.w),
              buildCircleShadowButton(
                icon: isGridView
                    ? Icons.view_list_rounded
                    : Icons.grid_view_rounded,
                onTap: () => safeSetState(() => isGridView = !isGridView),
                backgroundColor: isGridView ? AppColors.error : Colors.white,
                iconColor: isGridView ? Colors.white : AppColors.textPrimary,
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999.r),
                    border: Border.all(
                      color: searchFocusNode.hasFocus
                          ? AppColors.error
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
                        color: searchFocusNode.hasFocus
                            ? AppColors.error
                            : AppColors.textTertiary,
                        size: 19.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          focusNode: searchFocusNode,
                          onChanged: (value) => safeSetState(() {
                            searchQuery = value.trim();
                          }),
                          textInputAction: TextInputAction.search,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textTertiary,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm người dùng bị khóa...',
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
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: searchController.text.trim().isEmpty
                            ? SizedBox(width: 16.w)
                            : GestureDetector(
                                key: const ValueKey(
                                  'clear-disabled-user-search',
                                ),
                                onTap: clearSearch,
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
            ],
          ),
        ],
      ),
    );
  }

  Widget buildStatisticsCards(Map<String, int> stats) {
    final items = [
      _StatItem(
        label: 'Bị khóa',
        value: '${stats['total'] ?? 0}',
        icon: Icons.block_rounded,
        color: AppColors.error,
      ),
      _StatItem(
        label: 'Admin',
        value: '${stats['admins'] ?? 0}',
        icon: Icons.admin_panel_settings_rounded,
        color: AppColors.warning,
      ),
      _StatItem(
        label: 'Có cảnh báo',
        value: '${stats['warnings'] ?? 0}',
        icon: Icons.warning_amber_rounded,
        color: AppColors.info,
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

  Widget buildStatCard(_StatItem item) {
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
          final avatarUrl = (data['avatarUrl'] ?? '').toString();
          final isAdmin = data['isAdmin'] == true;
          final warningCount = data['warningCount'] ?? 0;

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
                onTap: () => navigateToUserDetail(doc),
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Row(
                    children: [
                      buildAvatar(
                        avatarUrl: avatarUrl,
                        size: 62,
                        iconSize: 30,
                      ),
                      SizedBox(width: 14.w),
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
                                      fontSize: 15.5.sp,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isAdmin) ...[
                                  SizedBox(width: 8.w),
                                  buildTag(
                                    text: 'Admin',
                                    color: AppColors.warning,
                                    filled: true,
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: 8.h),
                            buildInfoLine(
                              icon: Icons.email_rounded,
                              text: email,
                              color: AppColors.info,
                            ),
                            SizedBox(height: 6.h),
                            buildInfoLine(
                              icon: Icons.phone_rounded,
                              text: phone,
                              color: AppColors.success,
                            ),
                            SizedBox(height: 8.h),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 6.h,
                              children: [
                                buildTag(
                                  text: 'Bị khóa',
                                  color: AppColors.error,
                                ),
                                if (warningCount > 0)
                                  buildTag(
                                    text: '$warningCount cảnh báo',
                                    color: AppColors.warning,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.error,
                        size: 24.sp,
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
          final avatarUrl = (data['avatarUrl'] ?? '').toString();
          final isAdmin = data['isAdmin'] == true;
          final warningCount = data['warningCount'] ?? 0;

          return Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.96),
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18.r),
                onTap: () => navigateToUserDetail(doc),
                child: Padding(
                  padding: EdgeInsets.all(14.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      buildAvatar(
                        avatarUrl: avatarUrl,
                        size: 60,
                        iconSize: 30,
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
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
                        runSpacing: 4.h,
                        alignment: WrapAlignment.center,
                        children: [
                          buildTag(
                            text: 'Khóa',
                            color: AppColors.error,
                          ),
                          if (isAdmin)
                            buildTag(
                              text: 'Admin',
                              color: AppColors.warning,
                              filled: true,
                            ),
                          if (warningCount > 0)
                            buildTag(
                              text: '$warningCount CB',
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
        childCount: users.length,
      ),
    );
  }

  Widget buildAvatar({
    required String avatarUrl,
    required double size,
    required double iconSize,
  }) {
    return Container(
      width: size.w,
      height: size.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            AppColors.error.withOpacity(0.22),
            AppColors.error.withOpacity(0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppColors.error.withOpacity(0.28),
          width: 2.w,
        ),
      ),
      child: avatarUrl.trim().isNotEmpty
          ? ClipOval(
              child: CachedNetworkImage(
                imageUrl: avatarUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => Center(
                  child: SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: CircularProgressIndicator(
                      color: AppColors.error,
                      strokeWidth: 2.w,
                    ),
                  ),
                ),
                errorWidget: (_, __, ___) => Icon(
                  Icons.person_rounded,
                  size: iconSize.sp,
                  color: AppColors.error,
                ),
              ),
            )
          : Icon(
              Icons.person_rounded,
              size: iconSize.sp,
              color: AppColors.error,
            ),
    );
  }

  Widget buildInfoLine({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15.sp, color: color),
        SizedBox(width: 7.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.sp,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget buildTag({
    required String text,
    required Color color,
    bool filled = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: filled ? color : color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(
          color: filled ? color : color.withOpacity(0.25),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5.sp,
          fontWeight: FontWeight.w700,
          color: filled ? Colors.white : color,
        ),
      ),
    );
  }

  Widget buildCircleShadowButton({
    required IconData icon,
    required VoidCallback onTap,
    Color backgroundColor = Colors.white,
    Color? iconColor,
    double size = 46,
  }) {
    final ic = iconColor ?? AppColors.textPrimary;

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
            child: Icon(icon, size: 20.sp, color: ic),
          ),
        ),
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
          child: Shimmer.fromColors(
            baseColor: AppColors.elevatedCard,
            highlightColor: Colors.white,
            child: Container(
              height: 112.h,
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

  Widget buildEmptyState({
    required bool isSearch,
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
                color: AppColors.error.withOpacity(0.10),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.error.withOpacity(0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                isSearch ? Icons.search_off_rounded : Icons.block_flipped,
                size: 34.sp,
                color: AppColors.error,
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
              onPressed: safeRefresh,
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