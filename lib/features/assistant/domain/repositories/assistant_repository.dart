import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/assistant_reply_entity.dart';
import '../entities/chat_message_entity.dart';

abstract class AssistantRepository {
  /// [history] là các lượt chat TRƯỚC tin nhắn mới nhất (không bao gồm
  /// [message]) — Worker tự ghép vào cuối để gọi Gemini với đủ ngữ cảnh.
  Future<Either<Failure, AssistantReplyEntity>> sendMessage({
    required List<ChatMessageEntity> history,
    required String message,
  });
}
