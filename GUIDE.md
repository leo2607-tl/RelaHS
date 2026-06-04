# Hướng dẫn sử dụng ứng dụng Homestay Management

Tài liệu này hướng dẫn chi tiết cách sử dụng từng màn hình trong ứng dụng theo vai trò của người dùng (Admin/Staff/Cư dân).

---

## Mục lục

1. [Đăng nhập & Đăng ký](#đăng-nhập--đăng-ký)
2. [Home Dashboard](#home-dashboard)
3. [Quản lý vận hành (Admin/Staff)](#quản-lý-vận-hành-adminstaff)
4. [Quản lý tài chính (Admin/Cư dân)](#quản-lý-tài-chính-admincư-dân)
5. [Quản lý nhân sự (Admin)](#quản-lý-nhân-sự-admin)
6. [Thông báo & Chat](#thông-báo--chat)
7. [Hồ sơ cá nhân](#hồ-sơ-cá-nhân)

---

## Đăng nhập & Đăng ký

### Welcome Screen (Màn hình chào mừng)

**Mục tiêu:** Lựa chọn hành động: đăng nhập hoặc đăng ký tài khoản mới.

**Cách sử dụng:**

1. Khi mở lần đầu tiên hoặc sau khi đăng xuất, ứng dụng hiển thị màn hình chào mừng.
2. Nhấn **"Đăng nhập"** để sử dụng tài khoản sẵn có.
3. Nhấn **"Đăng ký"** để tạo tài khoản mới.

---

### Login Screen (Màn hình đăng nhập)

**Mục tiêu:** Xác thực người dùng bằng email và mật khẩu.

**Các bước:**

1. Nhập **email** đã đăng ký vào ô "Email".
2. Nhập **mật khẩu** vào ô "Mật khẩu".
3. Nhấn nút **"Đăng nhập"**.

**Kết quả:**

- ✅ Nếu thành công → chuyển đến Home Dashboard.
- ❌ Nếu email/mật khẩu sai → hiển thị thông báo lỗi.
- ⚠️ Nếu tài khoản bị khóa → thông báo "tài khoản đã bị khóa".
- 📧 Nếu email chưa xác thực → yêu cầu xác thực email trước khi đăng nhập.

**Lưu ý:**

- Nên lưu email đăng nhập để lần sau dễ nhớ.

---

### Signup Screen (Màn hình đăng ký)

**Mục tiêu:** Tạo tài khoản người dùng mới.

**Các bước:**

1. Nhập **email** (dùng được email công ty hoặc cá nhân).
2. Nhập **mật khẩu** (tối thiểu 8 ký tự, nên có chữ hoa, số).
3. Nhập **tên đầy đủ** của bạn.
4. Nhấn **"Đăng ký"**.

**Kết quả:**

- ✅ Tài khoản được tạo thành công.
- 📧 Email xác thực phát triển gửi đến hộp thư của bạn.
- 🔑 Quay lại Login Screen để đăng nhập.

**Lưu ý:**

- Sau khi đăng ký, cần xác thực email trước khi có thể đăng nhập đầy đủ.
- Admin có thể gán vai trò (Admin/Staff) cho tài khoản sau này.

---

## Home Dashboard

### Tổng quan Home Screen

**Mục tiêu:** Hiển thị bảng điều khiển toàn cảnh, phân chia theo 3 nhóm chức năng theo vai trò.

**Cách sử dụng:**

1. **Xem thông tin cá nhân:**
   - Tên người dùng, vai trò (Admin/Staff/Cư dân) ở phần trên cùng.
   - Ngày hiện tại được hiển thị.

2. **Chọn cụm chức năng:**
   - Nhấn vào một cụm (Vận hành/Nhân sự/Tài chính) ở phần "Truy cập nhanh".
   - Cụm chọn sẽ mở rộng, hiển thị các task chính.

3. **Truy cập màn hình:**
   - Nhấn vào biểu tượng task để vào màn hình quản lý tương ứng.

**Các cụm chức năng:**

### Nhóm Vận hành

- **Cơ sở** → Quản lý chi nhánh
- **Thiết bị** → Quản lý công cụ/thiết bị
- **Nhiệm vụ** (Admin) → Tạo/quản lý task
- **Task của tôi** (Staff) → Xem task được giao
- **Hoàn thành** → Lịch sử task

### Nhóm Nhân sự

- **Người dùng** (Admin) → Quản lý cư dân
- **Nhân viên** (Admin) → Quản lý staff

### Nhóm Tài chính

- **Bill tháng** (Admin) → Tạo/chốt hóa đơn
- **Xác nhận thanh toán** (Admin) → Duyệt yêu cầu thanh toán
- **Gia hạn hợp đồng** (Admin) → Duyệt yêu cầu gia hạn
- **Bill của tôi** (Cư dân) → Xem hóa đơn riêng
- **Hợp đồng** (Cư dân) → Xem hợp đồng cư trú

---

## Quản lý vận hành (Admin/Staff)

### Branch Management (Quản lý chi nhánh)

**Vai trò:** Admin, Staff (xem)

#### Danh sách chi nhánh

**Mục tiêu:** Xem toàn bộ chi nhánh, tìm kiếm, lọc.

**Cách sử dụng:**

1. Vào **Home** → **Vận hành** → **Cơ sở**.
2. Danh sách các chi nhánh hiển thị dưới dạng card.
3. Nhập từ khóa vào ô tìm kiếm để tìm chi nhánh nhanh.
4. Nhấn vào card chi nhánh để xem chi tiết hoặc quản lý phòng.

**Thông tin hiển thị trên mỗi card:**

- 🏢 Tên chi nhánh
- 📍 Địa chỉ
- 👨‍💼 Admin phụ trách
- 🚪 Số lượng phòng
- 📞 Số điện thoại

#### Thêm chi nhánh (Admin)

1. Nhấn nút **"+ Thêm chi nhánh"**.
2. Điền thông tin:
   - 📝 Tên chi nhánh
   - 📍 Địa chỉ
   - 🏷️ Loại phòng
   - 📞 Số điện thoại
   - 👤 Admin phụ trách (nếu có)
3. Nhấn **"Lưu"** → chi nhánh được tạo.

#### Sửa chi nhánh (Admin)

1. Chọn chi nhánh, nhấn **"Sửa"**.
2. Cập nhật thông tin cần thiết.
3. Nhấn **"Lưu"**.

#### Xóa chi nhánh (Admin)

1. Chọn chi nhánh, nhấn **"Xóa"**.
2. Xác nhận xóa.

**Lưu ý:** Chỉ có thể xóa chi nhánh nếu **không có giường nào đang được thuê**.

---

### Room Management (Quản lý phòng)

**Vai trò:** Admin, Staff (xem)

#### Danh sách phòng

**Cách truy cập:**

1. Vào **chi nhánh** → nhấn **"Phòng"** hoặc **"Quản lý phòng"**.
2. Danh sách phòng hiển thị dưới dạng bảng hoặc card theo từng tầng.

**Chức năng tìm kiếm/lọc:**

- Tìm theo tên phòng, tầng, loại phòng.
- Lọc theo giới tính phòng (Nam/Nữ/Hỗn hợp).

#### Thêm phòng (Admin)

1. Nhấn **"+ Thêm phòng"**.
2. Điền:
   - 🏷️ Tên phòng (vd: "Phòng 101", "Phòng A")
   - 🏗️ Tầng
   - 👥 Giới tính phòng: Nam / Nữ / Hỗn hợp
3. Nhấn **"Lưu"** → phòng được tạo.

#### Sửa phòng (Admin)

1. Chọn phòng, nhấn **"Sửa"**.
2. Cập nhật tên, tầng, loại phòng.
3. Nhấn **"Lưu"**.

#### Xóa phòng (Admin)

1. Chọn phòng, nhấn **"Xóa"**.
2. **⚠️ Lưu ý:** Chỉ có thể xóa nếu **không có giường nào đang được thuê**.

---

### Bed Management (Quản lý giường)

**Vai trò:** Admin, Staff (xem)

#### Danh sách giường

**Cách truy cập:**

1. Vào **phòng** → nhấn **"Giường"** hoặc **"Quản lý giường"**.
2. Danh sách một hoặc nhiều giường trong phòng hiển thị.

**Thông tin hiển thị trên mỗi card:**

- 🛏️ Mã giường (vd: "G01", "G02")
- 💰 Giá thuê tháng
- 🟢 Trạng thái: Trống / Đã thuê / Bảo trì

#### Thêm giường (Admin)

1. Nhấn **"+ Thêm giường"**.
2. Điền:
   - 🆔 Mã giường (không được trùng trong phòng)
   - 🏷️ Tên giường
   - 💰 Giá thuê (VND/tháng)
   - 📝 Mô tả (tùy chọn)
3. Nhấn **"Lưu"**.

#### Sửa/Cập nhật trạng thái giường (Admin)

1. Chọn giường, nhấn **"Sửa"** hoặc **"Đổi trạng thái"**.
2. Cập nhật thông tin hoặc chọn trạng thái mới.
3. Nhấn **"Lưu"**.

#### Xóa giường (Admin)

1. Chọn giường, nhấn **"Xóa"**.
2. Xác nhận xóa (chỉ xóa được nếu giường không đang được thuê).

---

### Tool Management (Quản lý thiết bị)

**Vai trò:** Admin, Staff

#### Danh sách thiết bị

**Cách truy cập:**

1. Vào **Home** → **Vận hành** → **Thiết bị**.
2. Danh sách toàn bộ thiết bị, có thể phân loại theo chi nhánh/phòng/giường.

**Chức năng:**

- Tìm kiếm theo tên, mô tả.
- Lọc theo trạng thái: Hoạt động / Hỏng / Đang chờ sửa / Đang sửa.
- Sắp xếp theo ngày tạo, trạng thái.

#### Tạo thiết bị (Admin)

1. Nhấn **"+ Thêm thiết bị"**.
2. Điền:
   - 🏢 Chi nhánh
   - 🚪 Phòng (tùy chọn)
   - 🛏️ Giường (tùy chọn, chỉ nếu chọn phòng)
   - 🏷️ Tên thiết bị
   - 💰 Giá
   - 📝 Mô tả
3. Nhấn **"Lưu"** → thiết bị được tạo với trạng thái `Hoạt động`.

#### Báo hỏng thiết bị (Admin/Staff)

1. Nhấn vào thiết bị muốn báo lỗi.
2. Nhấn nút **"Báo hỏng"**.
3. Nhập **mô tả vấn đề**.
4. Nhấn **"Gửi báo cáo"** → trạng thái chuyển sang `Hỏng`.

---

### Task Management (Quản lý công việc vận hành)

**Vai trò:** Admin (tạo, quản lý), Staff (nhận, thực hiện)

#### Danh sách task (Admin)

**Cách truy cập:**

1. Vào **Home** → **Vận hành** → **Nhiệm vụ**.

**Chức năng:**

- Xem tất cả task của chi nhánh.
- Tìm kiếm theo tiêu đề.
- Lọc theo loại: Công việc tự do / Sửa thiết bị.
- Lọc theo trạng thái: Mới tạo / Đang làm / Tạm dừng / Hoàn thành / Hủy.

#### Tạo task (Admin)

1. Nhấn **"+ Tạo task"**.
2. Chọn **loại task:**
   - **Công việc tự do** (free_task)
   - **Sửa thiết bị** (fix_tool)
3. Điền:
   - 📝 Tiêu đề task
   - 📄 Mô tả chi tiết
   - 👥 Gán cho staff (chọn 1 hoặc nhiều)
   - 🛠️ Nếu là "Sửa thiết bị" → chọn thiết bị hỏng
4. Nhấn **"Tạo"** → task được gửi đến staff.

#### Danh sách task của tôi (Staff)

**Cách truy cập:**

1. Vào **Home** → **Vận hành** → **Task của tôi**.

**Chức năng:**

- Xem task được giao cho mình.
- Lọc: Tất cả / Chưa làm / Đang làm / Hoàn thành.

#### Nhận task & hoàn thành (Staff)

1. Chọn task ở trạng thái "Mới tạo".
2. Nhấn **"Nhận task"** → trạng thái chuyển sang "Đang làm".
3. Khi hoàn thành, nhấn **"Hoàn thành"**.
4. Nhập:
   - 📝 Tóm tắt công việc
   - 📋 Ghi chú chi tiết
   - 📸 Tải 2 ảnh (trước/sau hoặc minh chứng)
5. Nhấn **"Gửi báo cáo"** → task chuyển sang "Hoàn thành", lịch sử được lưu.

#### Xem lịch sử task (Staff)

1. Vào **Home** → **Vận hành** → **Hoàn thành** (riêng Staff xem "Đã hoàn thành").
2. Danh sách tất cả task đã hoàn thành của mình.
3. Nhấn vào task để xem chi tiết báo cáo + ảnh.

---

### Tool Sửa chữa Workflow

**Quy trình tổng quát:**

1. **Báo hỏng** → Người sử dụng/Staff báo thiết bị hỏng.
2. **Tạo fix_tool task** → Admin tạo task để sửa.
3. **Staff nhận task** → Staff xác nhận sẽ sửa.
4. **Hoàn thành + báo cáo** → Staff chụp ảnh trước/sau, gửi báo cáo.
5. **Xác nhận hoàn tất** → Admin xác nhận sửa chữa, cập nhật lịch sử.

---

## Quản lý tài chính (Admin/Cư dân)

### Monthly Billing (Quản lý hóa đơn tháng)

**Vai trò:** Admin (tạo/chốt), Cư dân (xem)

#### Tạo bill nháp (Admin)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Bill tháng** → **"+ Tạo bill nháp"**.

**Các bước:**

1. Chọn **chi nhánh**.
2. Chọn **tháng** (định dạng YYYY-MM, vd: 2026-04).
3. **Thêm dịch vụ:**
   - Loại dịch vụ:
     - **Chia đều (Shared):** Chia tiền cho toàn bộ cư dân hợp lệ.
     - **Áp dụng riêng (Direct):** Chỉ áp dụng cho cư dân được chọn.
   - Nhập tên dịch vụ, số tiền.
   - Nếu "Áp dụng riêng" → chọn cư dân cần áp dụng.
4. Nhấn **"Tạo bill nháp"** → hệ thống tính toán tự động:
   - Tiền giường (từ giá trong Bed).
   - Tiền dịch vụ chia đều hoặc riêng.
   - Tổng tiền = Tiền giường + Tiền dịch vụ (cho mỗi cư dân).

#### Xem chi tiết bill nháp

1. Chọn bill từ danh sách.
2. Xem bảng chi tiết:
   - 👤 Tên cư dân
   - 🚪 Phòng / Giường
   - 💰 Tiền giường
   - 📌 Tiền dịch vụ (shared + direct)
   - 💵 Tổng tiền phải thu
3. Có thể **sửa dịch vụ** ở giai đoạn nháp.

#### Chốt bill (Admin)

1. Xem bill nháp.
2. Kiểm tra chi tiết cộng tính.
3. Nhấn **"Chốt bill"** → bill chuyển sang trạng thái "finalized".
4. **Sau khi chốt:**
   - Cư dân có thể xem bill của mình.
   - Cư dân gửi tác vụ xác nhận thanh toán.

#### Hủy bill (Admin)

1. Nếu bill chưa chốt, có thể nhấn **"Hủy"** để xóa nháp.
2. Nếu bill đã chốt → không thể hủy, chỉ có thể tạo bill khác hoặc liên hệ hỗ trợ.

#### Xem bill cá nhân (Cư dân)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Bill của tôi**.

**Thông tin:**

- 📋 Danh sách các bill tháng được chốt.
- 🔍 Thông tin chi tiết:
  - 💰 Giá thuê giường
  - 📌 Các dịch vụ áp dụng + giá
  - 💵 Tổng tiền phải thanh toán
  - 📅 Hạn thanh toán (nếu có)

---

### Payment Request (Xác nhận thanh toán)

**Vai trò:** Admin (duyệt), Cư dân (gửi)

#### Gửi xác nhận thanh toán (Cư dân)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Bill của tôi** → chọn bill chưa thanh toán.
2. Nhấn **"Gửi xác nhận thanh toán"**.

**Các bước:**

1. Chụp/upload ảnh minh chứng chuyển khoản (vd: ảnh biên lai, screenshot).
2. Nhập (tùy chọn):
   - 📝 Ghi chú (vd: mã bill, ngày chuyển).
3. Nhấn **"Gửi"** → tạo request chờ Admin duyệt.

#### Duyệt xác nhận thanh toán (Admin)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Xác nhận thanh toán**.
2. Danh sách request chờ xử lý.

**Các bước:**

1. Chọn request, xem ảnh minh chứng.
2. **Phê duyệt:**
   - Kiểm tra ảnh, số tiền khớp với bill.
   - Nhấn **"Chấp nhận"** → trạng thái thanh toán cập nhật trong bill, cử dân được thông báo.
3. **Từ chối:**
   - Nhập lý do từ chối.
   - Nhấn **"Từ chối"** → cử dân được thông báo, có thể gửi lại.

---

### Contract Management (Quản lý hợp đồng + gia hạn)

**Vai trò:** Admin (duyệt), Cư dân (xem, yêu cầu gia hạn)

#### Xem hợp đồng (Cư dân)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Hợp đồng**.

**Thông tin:**

- 📄 Tên hợp đồng
- 📅 Ngày vào ở / Ngày kết thúc
- ⏳ Số ngày còn lại
- 🔗 Hình ảnh xác thực hợp đồng

#### Yêu cầu gia hạn (Cư dân)

**Điều kiện:**

- Hợp đồng type `rental_contract`.
- Còn **≤ 60 ngày** hoặc **trễ ≤ 10 ngày**.

**Cách thực hiện:**

1. Chọn hợp đồng sắp hết hạn.
2. Nhấn **"Yêu cầu gia hạn"**.
3. Nhập:
   - 📝 Mô tả yêu cầu (tính năng, upgrade, v.v.)
   - 🎯 Nội dung mong muốn.
4. Nhấn **"Gửi"** → Admin nhận request.

#### Duyệt gia hạn (Admin)

**Cách truy cập:**

1. Vào **Home** → **Tài chính** → **Gia hạn hợp đồng**.

**Trạng thái xử lý:**

- **Chờ duyệt (pending)** → Admin xác nhận/từ chối.
- **Đã xác nhận (confirmed)** → Đợi chấp thuận cuối.
- **Đã chấp thuận (approved)** → Cập nhật hợp đồng, ngày kết thúc được kéo dài.
- **Từ chối (rejected)** → Cử dân được thông báo.

**Cách chấp nhận gia hạn:**

1. Chọn request từ danh sách.
2. Xem chi tiết yêu cầu.
3. Nhấn **"Chấp nhận"** → hợp đồng được cập nhật:
   - Ngày kết thúc: Kéo dài thêm (thường 1 năm).
   - Trạng thái: Quay lại `active`.
4. Cư dân nhận thông báo xác nhận.

**Từ chối gia hạn:**

1. Nhập lý do từ chối.
2. Nhấn **"Từ chối"** → cử dân được thông báo lý do.

---

## Quản lý nhân sự (Admin)

### User Management (Quản lý cư dân)

**Vai trò:** Admin

#### Danh sách cư dân

**Cách truy cập:**

1. Vào **Home** → **Nhân sự** → **Người dùng**.

**Chức năng:**

- Tìm kiếm theo tên, email, số điện thoại.
- Lọc theo chi nhánh, phòng, giường.
- Lọc theo trạng thái: Hoạt động / Khóa.

#### Xem chi tiết cư dân

1. Chọn cư dân từ danh sách.
2. Xem thông tin:
   - 👤 Tên, email, số điện thoại.
   - 🏠 Chi nhánh, phòng, giường hiện tại.
   - 📅 Ngày tạo tài khoản.
   - 🔐 Trạng thái: Hoạt động / Khóa.

#### Chỉnh sửa thông tin (Admin)

1. Chọn cư dân, nhấn **"Sửa"**.
2. Cập nhật:
   - Tên, số điện thoại, địa chỉ.
   - CCCD, ngày sinh, tỉnh thành.
   - Ảnh đại diện.
3. Nhấn **"Lưu"**.

#### Cấp/Bỏ quyền Admin (Admin)

1. Chọn cư dân.
2. Nhấn **"Cấp quyền Admin"** hoặc **"Bỏ quyền Admin"**.
3. Xác nhận → cập nhật quyền, cử dân receive thông báo.

#### Cấp/Bỏ quyền Staff (Admin)

1. Chọn cư dân.
2. Nhấn **"Cấp quyền Staff"** hoặc **"Bỏ quyền Staff"**.
3. Xác nhận → cập nhật quyền.

#### Khóa/Mở khóa tài khoản (Admin)

1. Chọn cư dân.
2. Nhấn **"Khóa tài khoản"** → người dùng không thể đăng nhập.
3. Để mở khóa: nhấn **"Mở khóa"**.

---

### Staff Management (Quản lý nhân viên)

**Vai trò:** Admin

#### Danh sách nhân viên

**Cách truy cập:**

1. Vào **Home** → **Nhân sự** → **Nhân viên**.

**Danh sách:**

- Những người dùng có `isStaff == true`.
- Xem tên, email, chi nhánh, trạng thái.

#### Quản lý quyền Staff

- Cấp quyền: Chọn cư dân → nhấn **"Cấp quyền Staff"**.
- Bỏ quyền: Chọn staff → nhấn **"Bỏ quyền Staff"**.

---

## Thông báo & Chat

### Notifi Management (Thông báo)

**Vai trò:** Tất cả người dùng

#### Xem thông báo

**Cách truy cập:**

1. Vào **Home** → **Vận hành** → **Thông báo** (hoặc biểu tượng chuông 🔔 ở header).

**Danh sách:**

- Các sự kiện hệ thống liên quan người dùng hiện tại.
- Sắp xếp theo mới nhất trước.

**Loại thông báo (ví dụ):**

- 📬 Yêu cầu đổi giường được duyệt/từ chối.
- 📧 Bill mới được tạo.
- 💰 Thanh toán được xác nhận.
- 📝 Task mới được giao.

#### Đánh dấu đã đọc

- Nhấn vào thông báo để xem chi tiết.
- Tự động đánh dấu là "đã đọc" khi mở.

---

### Chat

**Vai trò:** Tất cả người dùng

#### Chat trực tiếp với Admin (Cư dân)

**Cách truy cập:**

1. Vào **Menu** → **Chat** hoặc biểu tượng 💬.

**Cách sử dụng:**

1. Nhấn **"Nhắn tin với admin chi nhánh"**.
2. Ứng dụng tìm admin phụ trách chi nhánh của bạn.
3. Mở cuộc trò chuyện.

#### Gửi tin nhắn

1. Nhập tin nhắn vào ô nhập liệu.
2. Nhấn **"Gửi"** hoặc **"➤"**.
3. Tin nhắn được gửi tức thì.

#### Gửi ảnh/file

1. Nhấn nút **"+"** hoặc **"🖼️"** (tuỳ giao diện).
2. Chọn ảnh/file từ thiết bị.
3. Ứng dụng upload tự động, tin nhắn gửi kèm file.

#### Chat nhóm (Admin)

- Admin có thể tạo nhóm chat cho chi nhánh để thảo luận nội bộ.
- Thành viên nhóm: Admin, Staff của chi nhánh.

---

## Hồ sơ cá nhân

### Profile Screen (Hồ sơ cá nhân)

**Vai trò:** Tất cả người dùng

#### Xem hồ sơ cá nhân

**Cách truy cập:**

1. Vào **Menu** → **Hồ sơ** hoặc nhấn biểu tượng 👤.

**Thông tin hiển thị:**

- 🖼️ Ảnh đại diện
- 👤 Tên đầy đủ
- 📧 Email
- 📞 Số điện thoại
- 🏠 Địa chỉ
- 🎂 Ngày sinh
- 📋 CCCD
- 📍 Tỉnh/Thành phố
- 🔐 Quyền hiện tại (Admin/Staff/Cư dân)

#### Sửa hồ sơ

1. Nhấn **"Sửa hồ sơ"**.
2. Cập nhật:
   - Ảnh đại diện: Nhấn ảnh → chọn từ thư viện hoặc chụp.
   - Tên, số điện thoại, địa chỉ, CCCD, ngày sinh.
3. Nhấn **"Lưu"** → cập nhật thành công.

#### Đổi mật khẩu

1. Nhấn **"Đổi mật khẩu"**.
2. Nhập:
   - 🔑 Mật khẩu cũ
   - 🔐 Mật khẩu mới (≥8 ký tự)
   - 🔐 Xác nhận mật khẩu mới
3. Nhấn **"Cập nhật"**.

#### Đăng xuất

1. Nhấn **"Đăng xuất"**.
2. Ứng dụng quay lại Welcome Screen.
3. Để đăng nhập lại, sử dụng email + mật khẩu mới.

---

## Hỗ trợ & Mẹo sử dụng

### Những điểm quan trọng cần nhớ

1. **Hợp đồng gia hạn:**
   - Chỉ có thể yêu cầu gia hạn khi còn **≤ 60 ngày** hoặc **trễ ≤ 10 ngày**.

2. **Bill tháng:**
   - Sau khi **chốt bill**, không thể cập nhật lại dịch vụ.
   - Hãy kiểm tra kỹ trước khi chốt.

3. **Task hoàn thành:**
   - **Phải** tải 2 ảnh (trước/sau) để không thể skip.

4. **Xác nhận thanh toán:**
   - Cần ảnh minh chứng rõ ràng (biên lai, screenshot chuyển khoản).
   - Admin sẽ xác nhận hoặc yêu cầu cung cấp ảnh mới nếu không rõ.

5. **Chat:**
   - Admin có thể không trả lời ngay, hãy kiên nhẫn.
   - Lời nhắn được lưu lại, có thể xem lại sau.

---

Nếu bạn gặp vấn đề hoặc cần hỗ trợ thêm, hãy liên hệ **Admin chi nhánh** qua:**Chat** hoặc **Email**.
