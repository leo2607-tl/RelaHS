import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:homestay/core/theme/app_colors.dart';
import 'package:homestay/models/monthly_bill.dart';
import 'package:homestay/services/payment_request_service.dart';

final NumberFormat _vnd = NumberFormat('#,###', 'vi_VN');

class UserPaymentScreen extends StatefulWidget {
  final MonthlyBill bill;
  final UserCharge charge;

  const UserPaymentScreen({
    required this.bill,
    required this.charge,
    super.key,
  });

  @override
  State<UserPaymentScreen> createState() => _UserPaymentScreenState();
}

class _UserPaymentScreenState extends State<UserPaymentScreen> {
  final PaymentRequestService _service = PaymentRequestService();
  final ImagePicker _picker = ImagePicker();

  final List<File> _proofImages = [];
  bool _submitting = false;

  double get _grandTotal => widget.charge.finalAmount;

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

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() => _proofImages.add(File(picked.path)));
  }

  void _removeImage(int index) {
    setState(() => _proofImages.removeAt(index));
  }

  Future<void> _submit() async {
    if (_proofImages.isEmpty) {
      _snack('Vui lòng thêm ít nhất 1 ảnh xác thực thanh toán', true);
      return;
    }

    setState(() => _submitting = true);

    final charge = widget.charge;
    final bill = widget.bill;

    final result = await _service.createPaymentRequest(
      billId: bill.id,
      monthKey: bill.monthKey,
      userId: charge.userId,
      userName: charge.userName,
      branchId: bill.branchId,
      branchName: bill.branchName,
      roomId: charge.roomId,
      roomName: charge.roomName,
      bedId: charge.bedId,
      bedCode: charge.bedCode,
      bedRentPrice: widget.charge.bedRentAmount,
      serviceAmount: charge.serviceTotal,
      proofImages: _proofImages,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (result.startsWith('Lỗi')) {
      _snack(result, true);
    } else {
      _snack(result, false);
      Navigator.pop(context);
    }
  }

  void _snack(String msg, bool isError) {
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
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 120.h),
                    children: [
                      _buildSummaryCard(),
                      SizedBox(height: 16.h),
                      _buildProofSection(),
                      SizedBox(height: 16.h),
                      _buildNote(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildSubmitBar(),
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
              Icons.payment_rounded,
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
                  'Thanh toán tháng ${widget.bill.monthKey}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  widget.bill.branchName,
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

  Widget _buildSummaryCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.10),
                ),
                child: Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.primary,
                  size: 18.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tổng hợp chi phí',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    widget.bill.branchName,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AppColors.secondaryBg,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _infoRow(
                  icon: Icons.bed_outlined,
                  label: 'Phòng / Giường',
                  value:
                      '${widget.charge.roomName.isNotEmpty ? widget.charge.roomName : "—"} / '
                      '${widget.charge.bedCode.isNotEmpty ? widget.charge.bedCode : "—"}',
                ),
                SizedBox(height: 10.h),
                _feeRow(
                  label: 'Tiền phòng tháng ${widget.bill.monthKey}',
                  amount: widget.charge.bedRentAmount,
                  color: AppColors.secondary,
                  icon: Icons.home_outlined,
                ),
                SizedBox(height: 10.h),
                _feeRow(
                  label: 'Phí dịch vụ (chung + riêng)',
                  amount: widget.charge.serviceTotal,
                  color: AppColors.primary,
                  icon: Icons.miscellaneous_services_outlined,
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: AppColors.primary.withOpacity(0.18)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Tổng phải đóng',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${_vnd.format(_grandTotal)} đ',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28.w,
          height: 28.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.10),
          ),
          child: Icon(
            icon,
            size: 14.sp,
            color: AppColors.primary,
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _feeRow({
    required String label,
    required double amount,
    required Color color,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          width: 28.w,
          height: 28.w,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 14.sp, color: color),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          '${_vnd.format(amount)} đ',
          style: TextStyle(
            fontSize: 13.sp,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildProofSection() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: _panelDecoration(),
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
                  Icons.photo_library_outlined,
                  size: 17.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  'Ảnh xác thực thanh toán',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(999.r),
                  border: Border.all(color: AppColors.error.withOpacity(0.18)),
                ),
                child: Text(
                  'Bắt buộc ≥ 1 ảnh',
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (_proofImages.isNotEmpty) ...[
            SizedBox(
              height: 112.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _proofImages.length + 1,
                separatorBuilder: (_, _) => SizedBox(width: 10.w),
                itemBuilder: (context, i) {
                  if (i == _proofImages.length) {
                    return _addImageButton();
                  }
                  return _imageThumbnail(_proofImages[i], i);
                },
              ),
            ),
          ] else ...[
            InkWell(
              borderRadius: BorderRadius.circular(18.r),
              onTap: _pickImage,
              child: Container(
                width: double.infinity,
                height: 96.h,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.18),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 28.sp,
                      color: AppColors.primary,
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Nhấn để chọn ảnh',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imageThumbnail(File file, int index) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16.r),
            child: Image.file(
              file,
              width: 95.w,
              height: 112.h,
              fit: BoxFit.cover,
            ),
          ),
        ),
        Positioned(
          top: -6.h,
          right: -6.w,
          child: InkWell(
            onTap: () => _removeImage(index),
            child: Container(
              padding: EdgeInsets.all(4.r),
              decoration: BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.error.withOpacity(0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                Icons.close_rounded,
                size: 12.sp,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addImageButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(16.r),
      onTap: _pickImage,
      child: Container(
        width: 95.w,
        height: 112.h,
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: AppColors.primary.withOpacity(0.18),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 22.sp,
              color: AppColors.primary,
            ),
            SizedBox(height: 4.h),
            Text(
              'Thêm ảnh',
              style: TextStyle(
                fontSize: 10.5.sp,
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitBar() {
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
            onPressed: (_submitting || _proofImages.isEmpty) ? null : _submit,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.primary.withOpacity(0.45),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18.r),
              ),
            ),
            child: _submitting
                ? SizedBox(
                    width: 22.w,
                    height: 22.w,
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 18.sp,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        'Gửi yêu cầu xác nhận',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildNote() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.secondary.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.secondary.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16.sp,
            color: AppColors.secondary,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              'Sau khi gửi, admin sẽ kiểm tra ảnh xác thực và phê duyệt. '
              'Bill sẽ hiển thị trạng thái chờ xác nhận cho đến khi được xử lý.',
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppColors.secondary,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}