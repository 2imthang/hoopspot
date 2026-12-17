import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/payment_worker_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/network_error_mapper.dart';
import '../../../../core/services/user_position.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../models/assistant_reply_model.dart';

abstract class AssistantRemoteDataSource {
  Future<AssistantReplyModel> sendMessage({
    required List<ChatMessageEntity> history,
    required String message,
  });
}

class AssistantRemoteDataSourceImpl implements AssistantRemoteDataSource {
  final Dio dio;

  /// GPS gần nhất (nếu đã có) — gửi kèm để Trợ lý ảo trả lời "sân gần tôi".
  final UserPosition userPosition;

  const AssistantRemoteDataSourceImpl(this.dio, this.userPosition);

  @override
  Future<AssistantReplyModel> sendMessage({
    required List<ChatMessageEntity> history,
    required String message,
  }) async {
    try {
      final response = await dio.post<Map<String, dynamic>>(
        PaymentWorkerConstants.assistantChatEndpoint,
        options: Options(receiveTimeout: ApiConstants.assistantReceiveTimeout),
        data: {
          // Worker chỉ cần role + text để ghép lại ngữ cảnh gọi Gemini —
          // không gửi pendingBooking (dữ liệu hiển thị phía app, Worker
          // không cần và không nên tin ngược lại từ app).
          'history': history
              .map(
                (m) => {
                  'role': m.role == ChatRole.user ? 'user' : 'assistant',
                  'text': m.text,
                },
              )
              .toList(),
          'message': message,
          if (userPosition.value != null)
            'location': {
              'lat': userPosition.value!.latitude,
              'lng': userPosition.value!.longitude,
            },
        },
      );
      return AssistantReplyModel.fromJson(response.data!);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final message = status == 401
          ? 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại'
          : e.type == DioExceptionType.receiveTimeout
          ? 'Trợ lý ảo phản hồi quá lâu, bạn thử lại nhé'
          : dioErrorMessage(e, fallback: 'Trợ lý ảo đang gặp sự cố, thử lại sau nhé');
      if (isNetworkDioError(e)) throw NetworkException(message: message);
      throw ServerException(message: message, statusCode: e.response?.statusCode);
    }
  }
}
