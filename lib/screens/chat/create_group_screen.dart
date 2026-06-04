import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:homestay/core/responsive/responsive_extension.dart';
import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/chat_service.dart';

class CreateGroupScreen extends StatefulWidget {
  final String creatorId;
  final String creatorName;
  final String defaultBranchId;

  const CreateGroupScreen({
    super.key,
    required this.creatorId,
    required this.creatorName,
    required this.defaultBranchId,
  });

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final ChatService _service = ChatService();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _titleFocus = FocusNode();
  final FocusNode _searchFocus = FocusNode();

  List<Map<String, dynamic>> _branches = [];
  String? _selectedBranchId;

  List<_SelectableUser> _users = [];
  final Set<String> _selectedMemberIds = {};

  bool _checkingPermission = true;
  bool _isAdmin = false;
  bool _loadingBranches = true;
  bool _loadingUsers = false;
  bool _saving = false;

  bool _titleFocused = false;
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();

    _titleFocus.addListener(() {
      if (!mounted) return;
      setState(() => _titleFocused = _titleFocus.hasFocus);
    });

    _searchFocus.addListener(() {
      if (!mounted) return;
      setState(() => _searchFocused = _searchFocus.hasFocus);
    });

    _searchCtrl.addListener(() {
      if (!mounted) return;
      setState(() {});
    });

    _bootstrap();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _searchCtrl.dispose();
    _titleFocus.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  String _normalizeName(Map<String, dynamic> data) {
    return (data['name'] ??
            data['fullname'] ??
            data['fullName'] ??
            data['displayName'] ??
            data['email'] ??
            '')
        .toString()
        .trim();
  }

  String _normalizeBranchName(Map<String, dynamic> data) {
    return (data['name'] ?? '').toString().trim();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _bootstrap() async {
    await _checkCreatorPermission();
    if (!_isAdmin) return;
    await _loadBranches();
  }

  Future<void> _checkCreatorPermission() async {
    try {
      final snap =
          await _db.collection(ChatService.userCollection).doc(widget.creatorId).get();

      if (!mounted) return;

      final data = snap.data() ?? {};
      final isAdmin = data['isAdmin'] == true;
      final isDisabled = data['isDisabled'] == true;

      setState(() {
        _isAdmin = isAdmin && !isDisabled;
        _checkingPermission = false;
      });

      if (!_isAdmin) {
        _showSnack('Chỉ admin mới có thể tạo nhóm chat', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingPermission = false;
        _isAdmin = false;
      });
      _showSnack('Không thể kiểm tra quyền tạo nhóm: $e', isError: true);
    }
  }

  Future<void> _loadBranches() async {
    try {
      final snap = await _db
          .collection(ChatService.branchCollection)
          .orderBy('name')
          .get();

      if (!mounted) return;

      final branches = snap.docs
          .map((d) => {
                'id': d.id,
                'name': _normalizeBranchName(d.data()),
                'currentAdminId': (d.data()['currentAdminId'] ?? '').toString().trim(),
              })
          .where((b) => (b['name'] ?? '').toString().isNotEmpty)
          .toList();

      String initialId = widget.defaultBranchId.trim();
      final exists = branches.any((b) => (b['id'] ?? '').toString() == initialId);

      if (initialId.isEmpty || !exists) {
        initialId =
            branches.isNotEmpty ? (branches.first['id'] ?? '').toString() : '';
      }

      setState(() {
        _branches = branches;
        _selectedBranchId = initialId.isEmpty ? null : initialId;
        _loadingBranches = false;
      });

      if (_selectedBranchId != null) {
        await _loadUsers(_selectedBranchId!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingBranches = false;
      });
      _showSnack('Không thể tải danh sách cơ sở: $e', isError: true);
    }
  }

  Future<void> _loadUsers(String branchId) async {
    setState(() {
      _loadingUsers = true;
      _users = [];
      _selectedMemberIds.clear();
    });

    try {
      final snap = await _db
          .collection(ChatService.userCollection)
          .where('branchId', isEqualTo: branchId)
          .where('isDisabled', isEqualTo: false)
          .get();

      if (!mounted) return;

      final users = snap.docs
          .where((d) => d.id != widget.creatorId)
          .map((d) {
            final data = d.data();
            final name = _normalizeName(data);

            return _SelectableUser(
              id: d.id,
              name: name.isEmpty ? d.id : name,
              email: (data['email'] ?? '').toString().trim(),
              avatarUrl: (data['avatarUrl'] ?? '').toString().trim(),
              branchId: (data['branchId'] ?? '').toString().trim(),
              isAdmin: data['isAdmin'] == true,
              isStaff: data['isStaff'] == true,
            );
          })
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      setState(() {
        _users = users;
        _loadingUsers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUsers = false;
      });
      _showSnack('Không thể tải danh sách thành viên: $e', isError: true);
    }
  }

  void _toggleUser(String uid) {
    setState(() {
      if (_selectedMemberIds.contains(uid)) {
        _selectedMemberIds.remove(uid);
      } else {
        _selectedMemberIds.add(uid);
      }
    });
  }

  List<_SelectableUser> get _filteredUsers {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _users;

    return _users.where((u) {
      return u.name.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _createGroup() async {
    if (_saving) return;

    final title = _titleCtrl.text.trim();
    final branchId = (_selectedBranchId ?? '').trim();

    if (!_isAdmin) {
      _showSnack('Bạn không có quyền tạo nhóm chat', isError: true);
      return;
    }

    if (title.isEmpty) {
      _showSnack('Vui lòng nhập tên nhóm', isError: true);
      return;
    }

    if (title.length < 3) {
      _showSnack('Tên nhóm phải có ít nhất 3 ký tự', isError: true);
      return;
    }

    if (branchId.isEmpty) {
      _showSnack('Vui lòng chọn cơ sở', isError: true);
      return;
    }

    if (_selectedMemberIds.isEmpty) {
      _showSnack('Vui lòng chọn ít nhất 1 thành viên', isError: true);
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final memberIds = _selectedMemberIds.toList();
      final memberNames = memberIds
          .map(
            (uid) => _users
                .firstWhere(
                  (u) => u.id == uid,
                  orElse: () => _SelectableUser(
                    id: uid,
                    name: uid,
                    email: '',
                    avatarUrl: '',
                    branchId: '',
                    isAdmin: false,
                    isStaff: false,
                  ),
                )
                .name,
          )
          .toList();

      final result = await _service.createGroupConversation(
        creatorId: widget.creatorId,
        creatorName: widget.creatorName,
        title: title,
        branchId: branchId,
        initialMemberIds: memberIds,
        initialMemberNames: memberNames,
      );

      if (!mounted) return;

      final error = (result['error'] ?? '').toString();
      final convId = (result['convId'] ?? '').toString();

      setState(() {
        _saving = false;
      });

      if (error.isNotEmpty) {
        _showSnack(error, isError: true);
        return;
      }

      if (convId.isEmpty) {
        _showSnack('Không thể tạo nhóm', isError: true);
        return;
      }

      _showSnack('Tạo nhóm thành công');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
      });
      _showSnack('Lỗi tạo nhóm: $e', isError: true);
    }
  }

  Widget _buildFlatField({
    required Widget child,
    required bool focused,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: focused
            ? Colors.white.withOpacity(0.94)
            : AppColors.primaryBg.withOpacity(0.72),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: focused
              ? AppColors.primary.withOpacity(0.22)
              : AppColors.border.withOpacity(0.9),
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = context.horizontalPadding.w;
    final maxWidth = context.contentMaxWidth;

    if (_checkingPermission) {
      return Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (!_isAdmin) {
      return Scaffold(
        backgroundColor: AppColors.primaryBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('Tạo nhóm chat'),
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Text(
              'Bạn không có quyền tạo nhóm chat',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryBg,
              AppColors.secondaryBg,
              AppColors.tertiaryBg,
              AppColors.primaryBg,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      10.h,
                      horizontalPadding,
                      0,
                    ),
                    child: _buildTopBar(),
                  ),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                      child: _loadingBranches
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            )
                          : _buildBody(),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      8.h,
                      horizontalPadding,
                      12.h,
                    ),
                    child: _buildBottomAction(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.88),
        borderRadius: BorderRadius.circular(26.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.08),
            blurRadius: 20.r,
            offset: Offset(0, 10.h),
          ),
        ],
      ),
      child: Row(
        children: [
          _CircleGlassButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          SizedBox(width: 12.w),
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.mintGlowGradient,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.group_add_rounded,
              color: Colors.white,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              'Tạo nhóm chat',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        _buildHeroCard(),
        SizedBox(height: 12.h),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.62),
              borderRadius: BorderRadius.circular(30.r),
              border: Border.all(color: Colors.white.withOpacity(0.74)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withOpacity(0.08),
                  blurRadius: 24.r,
                  offset: Offset(0, 12.h),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30.r),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(16.w),
                  children: [
                    _SectionTitle(
                      title: 'Thông tin nhóm',
                      subtitle: 'Tên nhóm và cơ sở áp dụng',
                    ),
                    SizedBox(height: 10.h),
                    _buildFlatField(
                      focused: _titleFocused,
                      child: TextField(
                        controller: _titleCtrl,
                        focusNode: _titleFocus,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13.8.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Nhập tên nhóm...',
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          hintStyle: TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    _buildBranchSelector(),
                    SizedBox(height: 18.h),
                    _SectionTitle(
                      title: 'Thành viên',
                      subtitle: 'Chọn người dùng trong cơ sở đã chọn',
                    ),
                    SizedBox(height: 10.h),
                    _buildMemberPanel(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30.r),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            AppColors.elevatedCard,
            AppColors.tertiaryBg,
          ],
        ),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withOpacity(0.10),
            blurRadius: 24.r,
            offset: Offset(0, 12.h),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(18.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tạo nhóm mới theo cơ sở',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              'Chọn đúng cơ sở, thêm thành viên và tạo nhóm chat nhanh gọn.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchSelector() {
    if (_branches.isEmpty) {
      return Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.82),
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          'Không có cơ sở nào',
          style: TextStyle(
            color: AppColors.textTertiary,
            fontSize: 13.sp,
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: AppColors.primaryBg.withOpacity(0.72),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.border.withOpacity(0.9)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedBranchId,
          isExpanded: true,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.primary,
            size: 22.sp,
          ),
          hint: Text(
            'Chọn cơ sở',
            style: TextStyle(
              fontSize: 14.sp,
              color: AppColors.textTertiary,
            ),
          ),
          style: TextStyle(
            fontSize: 14.sp,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
          items: _branches
              .map(
                (b) => DropdownMenuItem<String>(
                  value: (b['id'] ?? '').toString(),
                  child: Text((b['name'] ?? '').toString()),
                ),
              )
              .toList(),
          onChanged: (id) async {
            if (id == null || id == _selectedBranchId) return;
            setState(() {
              _selectedBranchId = id;
              _searchCtrl.clear();
            });
            await _loadUsers(id);
          },
        ),
      ),
    );
  }

  Widget _buildMemberPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.72),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.border.withOpacity(0.9)),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 10.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Tìm thành viên',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.8.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedMemberIds.isNotEmpty)
                      Text(
                        'Đã chọn ${_selectedMemberIds.length}',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 11.8.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 10.h),
                _buildFlatField(
                  focused: _searchFocused,
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 19.sp,
                        color: AppColors.textTertiary,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13.2.sp,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm theo tên hoặc email',
                            hintStyle: TextStyle(
                              color: AppColors.textTertiary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: _searchCtrl.text.trim().isEmpty
                            ? SizedBox(
                                key: const ValueKey('empty'),
                                width: 20.w,
                                height: 20.w,
                              )
                            : GestureDetector(
                                key: const ValueKey('clear-search'),
                                onTap: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                                child: Container(
                                  width: 22.w,
                                  height: 22.w,
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.textTertiary.withOpacity(0.10),
                                    shape: BoxShape.circle,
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
                if (_selectedMemberIds.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: _users
                        .where((u) => _selectedMemberIds.contains(u.id))
                        .map(
                          (u) => _SelectedChip(
                            label: u.name,
                            onRemove: () => _toggleUser(u.id),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border),
          if (_loadingUsers)
            Padding(
              padding: EdgeInsets.all(24.w),
              child: const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (_selectedBranchId == null || _selectedBranchId!.isEmpty)
            Padding(
              padding: EdgeInsets.all(24.w),
              child: Text(
                'Chọn cơ sở để xem danh sách thành viên',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 13.sp,
                ),
              ),
            )
          else if (_filteredUsers.isEmpty)
            Padding(
              padding: EdgeInsets.all(24.w),
              child: Text(
                _users.isEmpty
                    ? 'Không có người dùng hợp lệ trong cơ sở này'
                    : 'Không có người dùng phù hợp với từ khóa tìm kiếm',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 13.sp,
                ),
              ),
            )
          else
            ..._filteredUsers.map(
              (u) => Column(
                children: [
                  _UserSelectTile(
                    user: u,
                    selected: _selectedMemberIds.contains(u.id),
                    onTap: () => _toggleUser(u.id),
                  ),
                  Divider(
                    height: 1,
                    color: AppColors.border,
                    indent: 70.w,
                    endIndent: 14.w,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    return Container(
      padding: EdgeInsets.all(8.w),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(28.r),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.08),
            blurRadius: 18.r,
            offset: Offset(0, 8.h),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: AppColors.primaryBg,
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.groups_rounded,
                    color: AppColors.primary,
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '${_selectedMemberIds.length} thành viên được chọn',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.8.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),
          GestureDetector(
            onTap: _saving ? null : _createGroup,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 13.h),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGlowGradient,
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.22),
                    blurRadius: 16.r,
                    offset: Offset(0, 8.h),
                  ),
                ],
              ),
              child: _saving
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.1,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 18.sp,
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          'Tạo nhóm',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectableUser {
  final String id;
  final String name;
  final String email;
  final String avatarUrl;
  final String branchId;
  final bool isAdmin;
  final bool isStaff;

  const _SelectableUser({
    required this.id,
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.branchId,
    required this.isAdmin,
    required this.isStaff,
  });

  String get roleLabel {
    if (isAdmin) return 'Admin';
    if (isStaff) return 'Staff';
    return 'User';
  }

  Color get roleColor {
    if (isAdmin) return AppColors.accentPink;
    if (isStaff) return AppColors.secondary;
    return AppColors.primary;
  }
}

class _UserSelectTile extends StatelessWidget {
  final _SelectableUser user;
  final bool selected;
  final VoidCallback onTap;

  const _UserSelectTile({
    required this.user,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        child: Row(
          children: [
            _UserAvatar(user: user),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.6.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (user.email.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.4.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  SizedBox(height: 7.h),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: user.roleColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                    child: Text(
                      user.roleLabel,
                      style: TextStyle(
                        color: user.roleColor,
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? AppColors.primaryGlowGradient : null,
                color: selected ? null : Colors.white,
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : AppColors.textTertiary.withOpacity(0.4),
                ),
              ),
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 15.sp,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final _SelectableUser user;

  const _UserAvatar({
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    if (user.avatarUrl.trim().isNotEmpty) {
      return Container(
        width: 52.w,
        height: 52.w,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          image: DecorationImage(
            image: NetworkImage(user.avatarUrl),
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    return Container(
      width: 52.w,
      height: 52.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: user.isAdmin
            ? const LinearGradient(
                colors: [AppColors.accentPink, AppColors.primary],
              )
            : user.isStaff
                ? AppColors.mintGlowGradient
                : AppColors.primaryGlowGradient,
      ),
      alignment: Alignment.center,
      child: Text(
        user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontSize: 18.sp,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SelectedChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const _SelectedChip({
    required this.label,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 8.w, 8.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.82),
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(width: 8.w),
          GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 18.w,
              height: 18.w,
              decoration: BoxDecoration(
                color: AppColors.accentPink.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                size: 13.sp,
                color: AppColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          subtitle,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11.8.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _CircleGlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleGlassButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999.r),
      onTap: onTap,
      child: Ink(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(
          color: AppColors.glass,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          color: AppColors.textPrimary,
          size: 18.sp,
        ),
      ),
    );
  }
}