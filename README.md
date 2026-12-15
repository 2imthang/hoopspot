# HoopSpot — Ứng dụng đặt sân bóng rổ

Ứng dụng Flutter (Android) giúp người chơi tìm và đặt sân bóng rổ theo ca 2 tiếng, thanh toán online qua VNPay. Chủ sân dùng app để quản lý sân và lịch đặt, còn Admin duyệt chủ sân và theo dõi giao dịch.

## Ảnh màn hình

| Trang chủ | Chi tiết sân | Chọn ca | Lịch sử đặt sân |
|---|---|---|---|
| ![Trang chủ](docs/screenshots/home.png) | ![Chi tiết sân](docs/screenshots/court_detail.png) | ![Chọn ca](docs/screenshots/booking_slots.png) | ![Lịch sử](docs/screenshots/booking_history.png) |

## Tính năng theo vai trò

Mỗi tài khoản chỉ có **một vai trò cố định**, được chọn ngay khi đăng ký.

**Người chơi**
- Đăng ký / đăng nhập bằng email (bắt buộc xác minh email) hoặc Google, quên mật khẩu, sửa hồ sơ, đổi mật khẩu
- Tìm sân theo tên/địa chỉ, lọc theo giá, khoảng cách (GPS) và tiện ích; xem khoảng cách thật tới từng sân
- Chi tiết sân: ảnh, giá theo ca, tiện ích, giờ mở cửa, số liên hệ, bản đồ (OpenStreetMap), chỉ đường bằng Google Maps
- Đặt nhiều ca 2 tiếng trong 14 ngày tới; ca được giữ 10 phút (có đếm ngược) và phải đồng ý điều khoản trước khi thanh toán
- Thanh toán qua VNPay; nếu lỡ thoát giữa chừng có thể "Thanh toán tiếp" khi vẫn còn hạn giữ chỗ
- Lịch sử đặt sân (Sắp tới / Đã chơi / Đã hủy), hủy sân kèm hoàn tiền tự động theo chính sách
- Đánh giá sân sau khi chơi, danh sách yêu thích, nhắc lịch trước giờ chơi (thông báo trên máy)
- Trợ lý ảo: hỏi bằng tiếng Việt để tìm sân và xem lịch trống (Google Gemini + Function Calling)

**Chủ sân** (dùng được sau khi Admin duyệt hồ sơ; có đủ quyền của Người chơi)
- Thêm / sửa / xóa sân: ảnh, giá mỗi ca, vị trí trên bản đồ, tiện ích, số liên hệ, sân trong nhà / ngoài trời
- Cấu hình giờ mở cửa từng ngày trong tuần
- Thống kê doanh thu tháng này, số ca đã bán, số ca sắp tới; lọc booking theo sân và trạng thái
- Hủy do mưa (chỉ với sân ngoài trời) → hoàn 100% cho khách

**Admin**
- Duyệt hoặc từ chối hồ sơ chủ sân (khi từ chối phải ghi lý do)
- Khóa / mở tài khoản, ẩn / hiện sân vi phạm
- Xem giao dịch (chỉ đọc): tổng đã thu / đã hoàn, tìm theo mã booking hoặc tên người đặt, xem chi tiết từng giao dịch

## Chính sách hủy & hoàn tiền

| Tình huống | Kết quả |
|---|---|
| Khách hủy trước giờ chơi ≥ 6 tiếng | Hoàn 100% qua VNPay Refund API |
| Khách hủy trong vòng 6 tiếng | Không hoàn tiền |
| Sân ngoài trời, chủ sân báo hủy do mưa | Hoàn 100%, bất kể thời điểm |
| Quá 10 phút chưa thanh toán | Tự nhả ca, đơn hiển thị là "Hết hạn" |

## Kiến trúc & công nghệ

| Phần | Công nghệ |
|---|---|
| Ứng dụng | Flutter, Dart, `flutter_bloc` (Cubit), `get_it` (Dependency Injection) |
| Kiến trúc | Clean Architecture, chia thư mục theo tính năng (`domain` / `data` / `presentation`) |
| Đăng nhập | Firebase Authentication (email/mật khẩu, Google Sign-In) |
| Cơ sở dữ liệu | Cloud Firestore + Security Rules để phân quyền theo vai trò |
| Ảnh | Cloudinary (upload thẳng từ app) |
| Thanh toán | VNPay Sandbox, qua Cloudflare Worker (tạo URL ký HMAC-SHA512, nhận IPN, gọi Refund API) |
| Bản đồ | `flutter_map` + OpenStreetMap, Nominatim để tìm địa chỉ |
| Thông báo | `flutter_local_notifications` |

Một số điểm kỹ thuật đáng chú ý:
- **Chống đặt trùng ca:** mỗi ca có một document khóa (`slotLocks`), được tạo trong một **Firestore Transaction**. Hai người cùng bấm đặt một ca thì chỉ một người thành công.
- **Thanh toán an toàn:** app không tự quyết kết quả thanh toán. Worker kiểm tra chữ ký của **IPN** từ VNPay rồi mới ghi Firestore, và bỏ qua IPN gửi lặp lại (idempotent). Worker cũng tự đọc giá từ Firestore, không tin số tiền app gửi lên.
- **Không cần thẻ tín dụng ở bất kỳ đâu:** toàn bộ dịch vụ đều dùng gói miễn phí (Firebase Spark, Cloudinary, Cloudflare Workers, OpenStreetMap).

```
lib/
  core/        # DI, theme, hằng số, service dùng chung (vị trí, geocoding, upload ảnh), tiện ích
  features/
    auth/  home/  court/  booking/  payment/  review/
    favorite/  notification/  admin/  assistant/
workers/hoopspot-payment-worker/   # Cloudflare Worker (TypeScript): VNPay + Trợ lý ảo
firestore.rules                    # Phân quyền dữ liệu
```

## Chạy dự án

Yêu cầu: Flutter SDK (Dart ^3.10), Android SDK, một project Firebase đã bật Authentication và Firestore.

```bash
flutter pub get
flutter run
```

- Cấu hình Firebase cho Android: đặt `android/app/google-services.json` của project bạn.
- Worker thanh toán (`workers/hoopspot-payment-worker`): deploy bằng `npx wrangler deploy`, rồi đặt các secret `VNP_TMN_CODE`, `VNP_HASH_SECRET`, `FIREBASE_SERVICE_ACCOUNT_JSON` bằng `npx wrangler secret put <TÊN>`.

Chạy test:

```bash
flutter test
```

### Thanh toán thử (VNPay Sandbox)

Dùng thẻ test do VNPay cung cấp cho môi trường sandbox (ngân hàng NCB), xem trong tài liệu sandbox của VNPay. Không dùng thẻ thật.
