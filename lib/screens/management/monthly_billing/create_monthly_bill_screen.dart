import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/services/monthly_billing_service.dart';

class CreateMonthlyBillScreen extends StatefulWidget {
  final String branchId;
  final String branchName;

  const CreateMonthlyBillScreen({
    super.key,
    required this.branchId,
    required this.branchName,
  });

  @override
  State<CreateMonthlyBillScreen> createState() =>
      _CreateMonthlyBillScreenState();
}

class _CreateMonthlyBillScreenState extends State<CreateMonthlyBillScreen> {
  final MonthlyBillingService _service = MonthlyBillingService();
  final _formKey = GlobalKey<FormState>();

  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;

  final List<_ServiceEntry> _services = [];

  List<Map<String, dynamic>> _eligibleUsers = [];
  bool _loadingUsers = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadEligibleUsers();
  }

  Future<void> _loadEligibleUsers() async {
    setState(() => _loadingUsers = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('user')
          .where('branchId', isEqualTo: widget.branchId)
          .where('isDisabled', isEqualTo: false)
          .get();

      final users = snap.docs
          .where((doc) {
            final d = doc.data();
            final rid = (d['roomId'] ?? '').toString().trim();
            final bid = (d['bedId'] ?? '').toString().trim();
            return rid.isNotEmpty && bid.isNotEmpty;
          })
          .map(
            (doc) => {
              'id': doc.id,
              'name': (doc.data()['name'] ?? '').toString(),
            },
          )
          .toList()
        ..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

      if (mounted) {
        setState(() => _eligibleUsers = users);
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _loadingUsers = false);
      }
    }
  }

  String get _monthKey =>
      '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_services.isEmpty) {
      _showSnack('Vui lòng thêm ít nhất 1 dịch vụ');
      return;
    }

    for (int i = 0; i < _services.length; i++) {
      final s = _services[i];

      if (s.nameCtrl.text.trim().isEmpty) {
        _showSnack('Tên dịch vụ ${i + 1} không được để trống');
        return;
      }

      final amt = double.tryParse(
        s.amountCtrl.text.trim().replaceAll(',', '').replaceAll('.', ''),
      );
      if (amt == null || amt <= 0) {
        _showSnack('Số tiền dịch vụ "${s.nameCtrl.text}" phải lớn hơn 0');
        return;
      }

      if (s.isDirect && s.selectedUserIds.isEmpty) {
        _showSnack(
          'Dịch vụ riêng "${s.nameCtrl.text}" phải có ít nhất 1 người áp dụng',
        );
        return;
      }
    }

    setState(() => _submitting = true);

    final services = _services.map((s) {
      final amt = double.parse(
        s.amountCtrl.text.trim().replaceAll(',', '').replaceAll('.', ''),
      );
      return {
        'name': s.nameCtrl.text.trim(),
        'amount': amt,
        'type': s.isDirect ? 'direct' : 'shared',
        'appliedUserIds': s.isDirect ? List<String>.from(s.selectedUserIds) : [],
        'note': s.noteCtrl.text.trim(),
      };
    }).toList();

    final result = await _service.createDraftMonthlyServiceBill(
      branchId: widget.branchId,
      branchName: widget.branchName,
      monthKey: _monthKey,
      services: services,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    _showSnack(result);
    if (!result.startsWith('Lỗi')) {
      Navigator.pop(context);
    }
  }

  void _showSnack(String msg) {
    final isError = msg.startsWith('Lỗi');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? AppColors.error : AppColors.success,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
      ),
    );
  }

  void _addService() {
    setState(() => _services.add(_ServiceEntry()));
  }

  void _removeService(int index) {
    final removed = _services.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  @override
  void dispose() {
    for (final s in _services) {
      s.dispose();
    }
    super.dispose();
  }

  BoxDecoration _panelDecoration({double radius = 24}) {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.96),
      borderRadius: BorderRadius.circular(radius.r),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.primaryBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: AppColors.pageGradient,
          ),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 120.h),
                      children: [
                        _buildInfoCard(),
                        SizedBox(height: 14.h),
                        _buildMonthPicker(),
                        SizedBox(height: 14.h),
                        _buildEligibleUsersInfo(),
                        SizedBox(height: 18.h),
                        _buildServicesSection(),
                        SizedBox(height: 24.h),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildSubmitButton(),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 0),
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
      decoration: _panelDecoration(radius: 28),
      child: Row(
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
              Icons.add_card_rounded,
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
                  'Tạo bill tháng',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  widget.branchName,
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

  Widget _buildInfoCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.primary.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withOpacity(0.12),
            ),
            child: Icon(
              Icons.info_outline_rounded,
              color: AppColors.primary,
              size: 18.sp,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              'Dịch vụ "Chia đều" sẽ chia đều số tiền cho toàn bộ user hợp lệ. '
              'Dịch vụ "Riêng" sẽ cộng nguyên số tiền cho từng user được chỉ định.',
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.textSecondary,
                height: 1.55,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthPicker() {
    return _sectionCard(
      title: 'Tháng lập bill',
      icon: Icons.calendar_month_outlined,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildDropdownField<int>(
                label: 'Năm',
                value: _selectedYear,
                items: List.generate(5, (i) {
                  final y = DateTime.now().year - 1 + i;
                  return DropdownMenuItem<int>(
                    value: y,
                    child: Text('$y'),
                  );
                }),
                onChanged: (v) => setState(() => _selectedYear = v!),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildDropdownField<int>(
                label: 'Tháng',
                value: _selectedMonth,
                items: List.generate(
                  12,
                  (i) => DropdownMenuItem<int>(
                    value: i + 1,
                    child: Text('Tháng ${i + 1}'),
                  ),
                ),
                onChanged: (v) => setState(() => _selectedMonth = v!),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tag_rounded,
                size: 14.sp,
                color: AppColors.primary,
              ),
              SizedBox(width: 6.w),
              Text(
                'monthKey: $_monthKey',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEligibleUsersInfo() {
    return _sectionCard(
      title: 'User hợp lệ',
      icon: Icons.people_outline_rounded,
      children: [
        Row(
          children: [
            Container(
              width: 34.w,
              height: 34.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.10),
              ),
              child: Icon(
                Icons.groups_rounded,
                size: 17.sp,
                color: AppColors.primary,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: _loadingUsers
                  ? Row(
                      children: [
                        SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          'Đang tải user hợp lệ...',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      '${_eligibleUsers.length} user hợp lệ tại cơ sở này',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            if (!_loadingUsers)
              InkWell(
                borderRadius: BorderRadius.circular(999.r),
                onTap: _loadEligibleUsers,
                child: Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 16.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildServicesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Danh sách dịch vụ',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            InkWell(
              borderRadius: BorderRadius.circular(999.r),
              onTap: _addService,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999.r),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 16.sp),
                    SizedBox(width: 4.w),
                    Text(
                      'Thêm',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        if (_services.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(24.w),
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
              children: [
                Icon(
                  Icons.playlist_add_outlined,
                  size: 40.sp,
                  color: AppColors.textTertiary,
                ),
                SizedBox(height: 10.h),
                Text(
                  'Chưa có dịch vụ nào\nNhấn "Thêm" để bắt đầu',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.textSecondary,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else
          ...List.generate(
            _services.length,
            (i) => _ServiceEntryWidget(
              index: i,
              entry: _services[i],
              eligibleUsers: _eligibleUsers,
              onRemove: () => _removeService(i),
              onChanged: () => setState(() {}),
            ),
          ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return SafeArea(
      child: Container(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.98),
          border: Border(
            top: BorderSide(color: AppColors.border),
          ),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 54.h,
          child: ElevatedButton(
            onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18.r),
              ),
            ),
            child: _submitting
                ? SizedBox(
                    width: 22.w,
                    height: 22.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Tạo bill nháp',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.10),
                ),
                child: Icon(
                  icon,
                  color: AppColors.primary,
                  size: 17.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5.sp,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 6.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.primary,
                size: 22.sp,
              ),
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServiceEntry {
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController amountCtrl = TextEditingController();
  final TextEditingController noteCtrl = TextEditingController();

  bool isDirect = false;
  final Set<String> selectedUserIds = {};

  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
    noteCtrl.dispose();
  }
}

class _ServiceEntryWidget extends StatefulWidget {
  final int index;
  final _ServiceEntry entry;
  final List<Map<String, dynamic>> eligibleUsers;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  const _ServiceEntryWidget({
    required this.index,
    required this.entry,
    required this.eligibleUsers,
    required this.onRemove,
    required this.onChanged,
  });

  @override
  State<_ServiceEntryWidget> createState() => _ServiceEntryWidgetState();
}

class _ServiceEntryWidgetState extends State<_ServiceEntryWidget> {
  BoxDecoration _panelDecoration({
    required bool isDirect,
  }) {
    final accent = isDirect ? AppColors.warning : AppColors.primary;

    return BoxDecoration(
      color: Colors.white.withOpacity(0.96),
      borderRadius: BorderRadius.circular(24.r),
      border: Border.all(color: accent.withOpacity(0.18)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final accent = e.isDirect ? AppColors.warning : AppColors.primary;

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(isDirect: e.isDirect),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30.w,
                height: 30.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withOpacity(0.12),
                ),
                child: Text(
                  '${widget.index + 1}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                'Dịch vụ ${widget.index + 1}',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(999.r),
                onTap: widget.onRemove,
                child: Container(
                  padding: EdgeInsets.all(7.r),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15.sp,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          _label('Tên dịch vụ'),
          SizedBox(height: 6.h),
          TextFormField(
            controller: e.nameCtrl,
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Nhập tên dịch vụ';
              }
              return null;
            },
            decoration: _inputDecoration('Vd: Tiền điện, Internet...'),
            style: TextStyle(
              fontSize: 13.sp,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 12.h),
          _label('Số tiền (VNĐ)'),
          SizedBox(height: 6.h),
          TextFormField(
            controller: e.amountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              final raw = (value ?? '').trim();
              if (raw.isEmpty) return 'Nhập số tiền';
              final parsed =
                  double.tryParse(raw.replaceAll(',', '').replaceAll('.', ''));
              if (parsed == null || parsed <= 0) {
                return 'Số tiền phải lớn hơn 0';
              }
              return null;
            },
            decoration: _inputDecoration('Vd: 500000'),
            style: TextStyle(
              fontSize: 13.sp,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 12.h),
          _label('Loại dịch vụ'),
          SizedBox(height: 8.h),
          Row(
            children: [
              _typeButton(
                label: 'Chia đều',
                icon: Icons.people_outline_rounded,
                selected: !e.isDirect,
                color: AppColors.primary,
                onTap: () {
                  setState(() {
                    e.isDirect = false;
                    e.selectedUserIds.clear();
                  });
                  widget.onChanged();
                },
              ),
              SizedBox(width: 10.w),
              _typeButton(
                label: 'Riêng',
                icon: Icons.person_outline_rounded,
                selected: e.isDirect,
                color: AppColors.warning,
                onTap: () {
                  setState(() {
                    e.isDirect = true;
                  });
                  widget.onChanged();
                },
              ),
            ],
          ),
          if (e.isDirect) ...[
            SizedBox(height: 12.h),
            Row(
              children: [
                _label('Áp dụng cho'),
                const Spacer(),
                Text(
                  '${e.selectedUserIds.length}/${widget.eligibleUsers.length} người',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Container(
              decoration: BoxDecoration(
                color: AppColors.secondaryBg,
                borderRadius: BorderRadius.circular(18.r),
                border: Border.all(color: AppColors.border),
              ),
              child: widget.eligibleUsers.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(14.w),
                      child: Text(
                        'Không có user hợp lệ trong cơ sở',
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : Column(
                      children: widget.eligibleUsers.map((u) {
                        final uid = u['id'] as String;
                        final selected = e.selectedUserIds.contains(uid);

                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (selected) {
                                e.selectedUserIds.remove(uid);
                              } else {
                                e.selectedUserIds.add(uid);
                              }
                            });
                            widget.onChanged();
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 10.h,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 18.sp,
                                  color: selected
                                      ? AppColors.warning
                                      : AppColors.textTertiary,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    u['name'] as String,
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      color: AppColors.textPrimary,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
          SizedBox(height: 12.h),
          _label('Ghi chú (tùy chọn)'),
          SizedBox(height: 6.h),
          TextFormField(
            controller: e.noteCtrl,
            maxLines: 2,
            decoration: _inputDecoration('Ghi chú thêm...'),
            style: TextStyle(
              fontSize: 13.sp,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12.5.sp,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _typeButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18.r),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(vertical: 10.h),
          decoration: BoxDecoration(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: selected ? color : AppColors.border,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withOpacity(0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15.sp,
                color: selected ? Colors.white : color,
              ),
              SizedBox(width: 6.w),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: selected ? Colors.white : color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 12.sp,
        color: AppColors.textTertiary,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: AppColors.secondaryBg,
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18.r),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18.r),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18.r),
        borderSide: BorderSide(color: AppColors.primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18.r),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18.r),
        borderSide: BorderSide(color: AppColors.error, width: 1.4),
      ),
    );
  }
}