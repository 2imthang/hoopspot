import '../../../core/di/injection_container.dart';
import '../../../core/network/dio_client.dart';
import '../../booking/domain/usecases/create_booking_usecase.dart';
import '../../court/domain/usecases/get_court_by_id_usecase.dart';
import '../data/datasources/assistant_remote_datasource.dart';
import '../data/repositories/assistant_repository_impl.dart';
import '../domain/repositories/assistant_repository.dart';
import '../domain/usecases/send_chat_message_usecase.dart';
import '../presentation/bloc/chat_cubit.dart';

void initAssistantDependencies() {
  sl.registerLazySingleton<AssistantRemoteDataSource>(
    () => AssistantRemoteDataSourceImpl(sl<DioClient>().dio, sl()),
  );
  sl.registerLazySingleton<AssistantRepository>(
    () => AssistantRepositoryImpl(sl()),
  );

  sl.registerLazySingleton(() => SendChatMessageUseCase(sl()));

  // Factory nhận `userId` qua param1 — mỗi lần mở AssistantChatPage tạo 1
  // ChatCubit mới, không giữ lại hội thoại cũ giữa các lần mở (đơn giản,
  // đủ cho phạm vi đồ án).
  sl.registerFactoryParam<ChatCubit, String, void>(
    (userId, _) => ChatCubit(
      sendChatMessageUseCase: sl(),
      getCourtByIdUseCase: sl<GetCourtByIdUseCase>(),
      createBookingUseCase: sl<CreateBookingUseCase>(),
      userId: userId,
    ),
  );
}
