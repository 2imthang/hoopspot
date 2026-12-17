import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../constants/payment_worker_constants.dart';

/// Gắn Firebase ID Token của người đang đăng nhập vào mọi request gửi tới
/// Cloudflare Worker (`Authorization: Bearer <token>`).
///
/// Worker tự kiểm tra chữ ký token và lấy `uid` từ đó, nên app không còn gửi
/// `userId`/`ownerId` trong body nữa — tránh việc app bị sửa đổi giả danh
/// người khác để thanh toán/hủy hộ. Request tới dịch vụ khác (Cloudinary,
/// Nominatim) không bị gắn token.
class WorkerAuthInterceptor extends Interceptor {
  final FirebaseAuth auth;

  WorkerAuthInterceptor(this.auth);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final user = auth.currentUser;
    if (user != null && options.uri.toString().startsWith(PaymentWorkerConstants.baseUrl)) {
      // getIdToken() tự làm mới token khi sắp hết hạn (token sống ~1 giờ).
      final token = await user.getIdToken();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
