import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/user_services.dart';

import 'package:homestay/screens/management/branch_management/branch_management.dart';
import 'package:homestay/screens/management/contract_management/contract_extension_management.dart';
import 'package:homestay/screens/management/contract_management/contract_management.dart';
import 'package:homestay/screens/management/monthly_billing/admin_payment_requests_screen.dart';
import 'package:homestay/screens/management/monthly_billing/monthly_billing_management.dart';
import 'package:homestay/screens/management/monthly_billing/user_bill_screen.dart';
import 'package:homestay/screens/management/notifi_management/notifi_management.dart';
import 'package:homestay/screens/management/require_management/require_management.dart';
import 'package:homestay/screens/management/staff_management/staff_management.dart';
import 'package:homestay/screens/management/staff_task_management/staff_task_complete_history.dart';
import 'package:homestay/screens/management/staff_task_management/staff_task_management.dart';
import 'package:homestay/screens/management/task_management/task_management.dart';
import 'package:homestay/screens/management/tool_management/tool_management.dart';
import 'package:homestay/screens/management/user_management/user_management.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<Map<String, dynamic>?> _userFuture;
  String? _selectedGroupId;

  @override
  void initState() {
    super.initState();
    _userFuture = UserServices().getUserDoc().then(
      (doc) => doc?.data() as Map<String, dynamic>?,
    );
  }

  void _selectGroup(String id) {
    setState(() {
      _selectedGroupId = _selectedGroupId == id ? null : id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;
    final topGap = context.isTablet ? 16.h : 12.h;
    final sectionGap = context.isTablet ? 22.h : 18.h;

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryBg,
              AppColors.secondaryBg,
              AppColors.primaryBg,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _userFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Text(
                    'Lỗi tải dữ liệu: ${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              );
            }

            final data = snapshot.data ?? <String, dynamic>{};
            final userName = (data['name'] ?? 'Khách').toString();
            final userId = (data['uid'] ?? '').toString();
            final isAdmin = data['isAdmin'] == true;
            final isStaff = data['isStaff'] == true;

            final groups = _buildGroups(
              currentUserId: userId,
              currentUserName: userName,
              isAdmin: isAdmin,
              isStaff: isStaff,
            );

            final selectedGroup = groups.cast<_TaskGroupData?>().firstWhere(
                  (g) => g?.id == _selectedGroupId,
                  orElse: () => null,
                );

            return SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      topGap,
                      horizontalPadding,
                      28.h,
                    ),
                    children: [
                      _LuxuryHeroSection(
                        userName: userName,
                        isAdmin: isAdmin,
                        isStaff: isStaff,
                      ),
                      SizedBox(height: sectionGap),
                      _LuxuryActionDock(
                        groups: groups,
                        selectedGroupId: _selectedGroupId,
                        onSelect: _selectGroup,
                      ),
                      SizedBox(height: sectionGap),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInOut,
                        child: selectedGroup == null
                            ? const _IdleGlassHint()
                            : _TaskGlassTray(group: selectedGroup),
                      ),
                      SizedBox(height: sectionGap),
                      _BottomHighlights(
                        isAdmin: isAdmin,
                        isStaff: isStaff,
                        selectedGroupName: selectedGroup?.title,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<_TaskGroupData> _buildGroups({
    required String currentUserId,
    required String currentUserName,
    required bool isAdmin,
    required bool isStaff,
  }) {
    final groups = <_TaskGroupData>[];

    final operationalTasks = <_TaskItem>[
      _TaskItem(
        icon: Icons.business_outlined,
        title: 'Cơ sở',
        subtitle: 'Quản lý chi nhánh',
        screen: BranchManagementScreen(
          isAdmin: isAdmin,
          isStaff: isStaff,
        ),
      ),
      _TaskItem(
        icon: Icons.settings_input_component_outlined,
        title: 'Thiết bị',
        subtitle: 'Theo dõi công cụ',
        screen: const ToolManagementScreen(),
      ),
      if (!isAdmin && !isStaff)
        _TaskItem(
          icon: Icons.notifications_none_rounded,
          title: 'Thông báo',
          subtitle: 'Thông báo dịch vụ',
          screen: const NotifiManagementScreen(),
        ),

      if (isAdmin)
        _TaskItem(
          icon: Icons.request_quote_outlined,
          title: 'Yêu cầu',
          subtitle: 'Xử lý yêu cầu',
          screen: const RequireManagementScreen(),
        ),

      if (isAdmin)
        _TaskItem(
          icon: Icons.assignment_outlined,
          title: 'Nhiệm vụ',
          subtitle: 'Điều phối task',
          screen: const TaskManagementScreen(),
        ),

      if (isStaff)
        _TaskItem(
          icon: Icons.assignment_turned_in_outlined,
          title: 'Task của tôi',
          subtitle: 'Công việc được giao',
          screen: const StaffTaskManagementScreen(),
        ),

      if (isStaff)
        _TaskItem(
          icon: Icons.task_alt_outlined,
          title: 'Đã hoàn thành',
          subtitle: 'Lịch sử task cá nhân',
          screen: const StaffTaskCompleteHistoryScreen(
            onlyCurrentStaff: true,
          ),
        ),

      if (isAdmin)
        _TaskItem(
          icon: Icons.task_alt_outlined,
          title: 'Hoàn thành',
          subtitle: 'Lịch sử task toàn hệ thống',
          screen: const StaffTaskCompleteHistoryScreen(
            onlyCurrentStaff: false,
          ),
        ),
    ];

    final peopleTasks = <_TaskItem>[
      if (isAdmin)
        _TaskItem(
          icon: Icons.person_outline_rounded,
          title: 'Người dùng',
          subtitle: 'Quản lý cư dân',
          screen: const UserManagementScreen(),
        ),
      if (isAdmin)
        _TaskItem(
          icon: Icons.badge_outlined,
          title: 'Nhân viên',
          subtitle: 'Đội ngũ vận hành',
          screen: const StaffUsersScreen(isCurrentUserAdmin: true),
        ),
    ];

    final financeTasks = <_TaskItem>[
      if (isAdmin)
        _TaskItem(
          icon: Icons.receipt_long_outlined,
          title: 'Bill tháng',
          subtitle: 'Hóa đơn hệ thống',
          screen: const MonthlyBillingManagementScreen(),
        ),
      if (isAdmin)
        _TaskItem(
          icon: Icons.verified_outlined,
          title: 'Xác nhận TT',
          subtitle: 'Duyệt thanh toán',
          screen: const AdminPaymentRequestsScreen(),
        ),
      if (isAdmin)
        _TaskItem(
          icon: Icons.update_outlined,
          title: 'Gia hạn HĐ',
          subtitle: 'Theo dõi gia hạn',
          screen: const ContractExtensionManagementScreen(),
        ),

      if (!isAdmin && !isStaff)
        _TaskItem(
          icon: Icons.receipt_long_outlined,
          title: 'Bill của tôi',
          subtitle: 'Thanh toán cá nhân',
          screen: const UserBillScreen(),
        ),

      if (!isAdmin && !isStaff)
        _TaskItem(
          icon: Icons.description_outlined,
          title: 'Hợp đồng',
          subtitle: 'Thông tin cư trú',
          screen: ContractManagementScreen(
            userId: currentUserId,
            userName: currentUserName,
          ),
        ),
    ];

    if (operationalTasks.isNotEmpty) {
      groups.add(
        _TaskGroupData(
          id: 'operations',
          title: 'Vận hành',
          subtitle: 'Điều phối hệ thống',
          icon: Icons.dashboard_customize_outlined,
          color: AppColors.primary,
          glowColor: AppColors.primary.withOpacity(0.36),
          items: operationalTasks,
        ),
      );
    }

    if (peopleTasks.isNotEmpty) {
      groups.add(
        _TaskGroupData(
          id: 'people',
          title: 'Nhân sự',
          subtitle: 'Người dùng & nhân viên',
          icon: Icons.groups_outlined,
          color: AppColors.secondary,
          glowColor: AppColors.secondary.withOpacity(0.34),
          items: peopleTasks,
        ),
      );
    }

    if (financeTasks.isNotEmpty) {
      groups.add(
        _TaskGroupData(
          id: 'finance',
          title: 'Tài chính',
          subtitle: 'Bill & hợp đồng',
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.accentPink,
          glowColor: AppColors.accentPink.withOpacity(0.34),
          items: financeTasks,
        ),
      );
    }
    return groups;
  }
}

class _LuxuryHeroSection extends StatelessWidget {
  final String userName;
  final bool isAdmin;
  final bool isStaff;

  const _LuxuryHeroSection({
    required this.userName,
    required this.isAdmin,
    required this.isStaff,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateFmt = DateFormat('dd/MM/yyyy');
    final weekdayFmt = DateFormat.EEEE('vi');

    final role = isAdmin
        ? 'Admin'
        : isStaff
            ? 'Nhân viên'
            : 'Người dùng';

    final heroRadius = 32.r;
    final heroPadding = context.isTablet
        ? EdgeInsets.all(22.w)
        : EdgeInsets.all(18.w);
    final lottieHeight = context.isDesktop
        ? 260.h
        : context.isTablet
            ? 235.h
            : 210.h;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(heroRadius),
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFFFFFF),
            AppColors.elevatedCard,
            AppColors.tertiaryBg,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.12),
            blurRadius: 30.r,
            offset: Offset(0, 16.h),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(heroRadius),
        child: Stack(
          children: [
            Positioned(
              top: -20.w,
              left: -16.w,
              child: _BlurOrb(
                size: 120.w,
                color: AppColors.secondary.withOpacity(0.18),
              ),
            ),
            Positioned(
              top: 20.h,
              right: -12.w,
              child: _BlurOrb(
                size: 120.w,
                color: AppColors.accentPink.withOpacity(0.18),
              ),
            ),
            Positioned(
              bottom: -24.h,
              right: 12.w,
              child: _BlurOrb(
                size: 144.w,
                color: AppColors.primary.withOpacity(0.16),
              ),
            ),
            Padding(
              padding: heroPadding,
              child: Column(
                children: [
                  Row(
                    children: [
                      _RolePill(role: role),
                      const Spacer(),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 8.h,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.glass,
                          borderRadius: BorderRadius.circular(999.r),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          dateFmt.format(now),
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),
                  SizedBox(
                    height: lottieHeight,
                    child: Lottie.network(
                      'https://lottie.host/b10a1ec1-15c0-403e-ac35-34ac7e6988ed/YisPPV3RpD.json',
                      fit: BoxFit.contain,
                      frameRate: FrameRate.max,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Xin chào, $userName',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: context.isTablet ? 24.sp : 22.sp,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    '${weekdayFmt.format(now)} • Không gian quản lý premium dành cho bạn',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 12.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.glass,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 18.sp,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            'Chọn một cụm chức năng để mở nhanh các tác vụ chính trong hệ thống.',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LuxuryActionDock extends StatelessWidget {
  final List<_TaskGroupData> groups;
  final String? selectedGroupId;
  final ValueChanged<String> onSelect;

  const _LuxuryActionDock({
    required this.groups,
    required this.selectedGroupId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final dockPadding = context.isTablet
        ? EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 20.h)
        : EdgeInsets.fromLTRB(14.w, 16.h, 14.w, 18.h);

    return Container(
      padding: dockPadding,
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(30.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withOpacity(0.10),
            blurRadius: 24.r,
            offset: Offset(0, 10.h),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.blur_circular_rounded,
                color: AppColors.primary,
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                'Truy cập nhanh',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: context.isTablet ? 16.w : 10.w,
            runSpacing: context.isTablet ? 16.h : 12.h,
            children: groups.map(
              (group) => _GroupOrbButton(
                group: group,
                selected: selectedGroupId == group.id,
                onTap: () => onSelect(group.id),
              ),
            ).toList(),
          ),
        ],
      ),
    );
  }
}

class _TaskGlassTray extends StatelessWidget {
  final _TaskGroupData group;

  const _TaskGlassTray({
    required this.group,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey(group.id),
      padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 18.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30.r),
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.88),
            group.color.withOpacity(0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: group.color.withOpacity(0.16),
            blurRadius: 26.r,
            offset: Offset(0, 14.h),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: group.color,
                  boxShadow: [
                    BoxShadow(
                      color: group.glowColor,
                      blurRadius: 18.r,
                      offset: Offset(0, 8.h),
                    ),
                  ],
                ),
                child: Icon(
                  group.icon,
                  color: Colors.white,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.title,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      group.subtitle,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 18.h),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: context.isTablet ? 14.w : 10.w,
              runSpacing: context.isTablet ? 16.h : 12.h,
              children: group.items.map(
                (item) => _TaskOrbButton(
                  item: item,
                  color: group.color,
                  glowColor: group.glowColor,
                ),
              ).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdleGlassHint extends StatelessWidget {
  const _IdleGlassHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('idle-hint'),
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 18.h),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.touch_app_rounded,
            color: AppColors.accentPink,
            size: 22.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              'Chạm vào một cụm chức năng phía trên để mở danh sách task chính.',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomHighlights extends StatelessWidget {
  final bool isAdmin;
  final bool isStaff;
  final String? selectedGroupName;

  const _BottomHighlights({
    required this.isAdmin,
    required this.isStaff,
    required this.selectedGroupName,
  });

  @override
  Widget build(BuildContext context) {
    final roleText = isAdmin
        ? 'Admin'
        : isStaff
            ? 'Nhân viên'
            : 'Người dùng';

    if (context.isTablet) {
      return Row(
        children: [
          Expanded(
            child: _MiniLuxuryInfo(
              icon: Icons.workspace_premium_outlined,
              color: AppColors.primary,
              title: roleText,
              subtitle: 'Vai trò hiện tại',
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: _MiniLuxuryInfo(
              icon: Icons.bubble_chart_outlined,
              color: AppColors.accentPink,
              title: selectedGroupName ?? 'Chưa chọn',
              subtitle: 'Cụm đang mở',
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _MiniLuxuryInfo(
          icon: Icons.workspace_premium_outlined,
          color: AppColors.primary,
          title: roleText,
          subtitle: 'Vai trò hiện tại',
        ),
        SizedBox(height: 14.h),
        _MiniLuxuryInfo(
          icon: Icons.bubble_chart_outlined,
          color: AppColors.accentPink,
          title: selectedGroupName ?? 'Chưa chọn',
          subtitle: 'Cụm đang mở',
        ),
      ],
    );
  }
}

class _MiniLuxuryInfo extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _MiniLuxuryInfo({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.86),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.10),
            blurRadius: 20.r,
            offset: Offset(0, 10.h),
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
              color: color.withOpacity(0.14),
            ),
            child: Icon(
              icon,
              size: 20.sp,
              color: color,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupOrbButton extends StatelessWidget {
  final _TaskGroupData group;
  final bool selected;
  final VoidCallback onTap;

  const _GroupOrbButton({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final orbSize = context.isTablet
        ? (selected ? 82.w : 76.w)
        : (selected ? 76.w : 70.w);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: context.isTablet ? 96.w : 88.w,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: orbSize,
              height: orbSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Color.lerp(group.color, Colors.white, 0.12)!,
                    group.color,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(0.78),
                  width: 1.6.w,
                ),
                boxShadow: [
                  BoxShadow(
                    color: group.glowColor,
                    blurRadius: selected ? 18.r : 12.r,
                    spreadRadius: selected ? 1.r : 0.4.r,
                    offset: Offset(0, 7.h),
                  ),
                ],
              ),
              child: Icon(
                group.icon,
                color: Colors.white,
                size: selected ? 28.sp : 25.sp,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              group.title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.sp,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskOrbButton extends StatelessWidget {
  final _TaskItem item;
  final Color color;
  final Color glowColor;

  const _TaskOrbButton({
    required this.item,
    required this.color,
    required this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final orbSize = context.isTablet ? 64.w : 60.w;

    return SizedBox(
      width: context.isTablet ? 86.w : 80.w,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => item.screen),
              );
            },
            child: Container(
              width: orbSize,
              height: orbSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: color.withOpacity(0.22),
                  width: 1.2.w,
                ),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withOpacity(0.75),
                    blurRadius: 12.r,
                    spreadRadius: 0.2.r,
                    offset: Offset(0, 6.h),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  item.icon,
                  color: color,
                  size: 23.sp,
                ),
              ),
            ),
          ),
          SizedBox(height: 7.h),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.2.sp,
              fontWeight: FontWeight.w700,
              height: 1.18,
            ),
          ),
        ],
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  final String role;

  const _RolePill({
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.primary,
            size: 16.sp,
          ),
          SizedBox(width: 8.w),
          Text(
            role,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlurOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurOrb({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _TaskGroupData {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color glowColor;
  final List<_TaskItem> items;

  const _TaskGroupData({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.glowColor,
    required this.items,
  });
}

class _TaskItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget screen;

  const _TaskItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.screen,
  });
}