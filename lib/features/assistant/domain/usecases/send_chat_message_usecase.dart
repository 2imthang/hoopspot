import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/assistant_reply_entity.dart';
import '../entities/chat_message_entity.dart';
import '../repositories/assistant_repository.dart';

class SendChatMessageUseCase
    implements UseCase<AssistantReplyEntity, SendChatMessageParams> {
  final AssistantRepository repository;

  const SendChatMessageUseCase(this.repository);

  @override
  Future<Either<Failure, AssistantReplyEntity>> call(
    SendChatMessageParams params,
  ) {
    return repository.sendMessage(
      history: params.history,
      message: params.message,
    );
  }
}

class SendChatMessageParams extends Equatable {
  final List<ChatMessageEntity> history;
  final String message;

  const SendChatMessageParams({required this.history, required this.message});

  @override
  List<Object?> get props => [history, message];
}
