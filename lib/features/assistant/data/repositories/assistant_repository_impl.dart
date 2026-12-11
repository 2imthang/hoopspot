import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/assistant_reply_entity.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/repositories/assistant_repository.dart';
import '../datasources/assistant_remote_datasource.dart';

class AssistantRepositoryImpl implements AssistantRepository {
  final AssistantRemoteDataSource remoteDataSource;

  const AssistantRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, AssistantReplyEntity>> sendMessage({
    required List<ChatMessageEntity> history,
    required String message,
  }) async {
    try {
      final result = await remoteDataSource.sendMessage(
        history: history,
        message: message,
      );
      return Right(result);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }
}
