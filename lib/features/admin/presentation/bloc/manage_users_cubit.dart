import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/usecases/get_manageable_users_usecase.dart';
import '../../domain/usecases/set_user_locked_usecase.dart';

part 'manage_users_state.dart';

/// TASK-034 — tab "Người dùng" trong "Quản lý Người dùng & Sân" (chỉ
/// Admin). Chỉ liệt kê tài khoản đã ở trạng thái ổn định (`active`/
/// `locked`) — Owner đang chờ duyệt/bị từ chối đã có màn riêng ở
/// [OwnerApprovalCubit] (TASK-033), tránh 2 màn dẫm chân nhau.
class ManageUsersCubit extends Cubit<ManageUsersState> {
  final GetManageableUsersUseCase getManageableUsersUseCase;
  final SetUserLockedUseCase setUserLockedUseCase;

  ManageUsersCubit({
    required this.getManageableUsersUseCase,
    required this.setUserLockedUseCase,
  }) : super(const ManageUsersLoading());

  Future<void> load() async {
    emit(const ManageUsersLoading());
    final result = await getManageableUsersUseCase(const NoParams());
    result.fold(
      (failure) => emit(ManageUsersError(failure.message)),
      (users) => emit(ManageUsersLoaded(users: users)),
    );
  }

  void setQuery(String query) {
    final current = state;
    if (current is ManageUsersLoaded) emit(current.copyWith(query: query, clearMessage: true));
  }

  void setRoleFilter(UserRole? role) {
    final current = state;
    if (current is ManageUsersLoaded) {
      emit(current.copyWith(roleFilter: role, clearRoleFilter: role == null, clearMessage: true));
    }
  }

  void setStatusFilter(UserStatus? status) {
    final current = state;
    if (current is ManageUsersLoaded) {
      emit(current.copyWith(statusFilter: status, clearStatusFilter: status == null, clearMessage: true));
    }
  }

  /// Khóa ([reason] bắt buộc) hoặc mở khóa ([reason] = null).
  /// Optimistic: đổi UI ngay, rollback nếu Firestore ghi lỗi.
  Future<void> setLocked(UserEntity user, {required bool locked, String? reason}) async {
    final current = state;
    if (current is! ManageUsersLoaded) return;

    emit(
      current.copyWith(
        users: _replace(current.users, user.uid, locked, reason),
        busyUid: user.uid,
        clearMessage: true,
      ),
    );

    final result = await setUserLockedUseCase(
      SetUserLockedParams(uid: user.uid, locked: locked, reason: reason),
    );
    result.fold(
      (failure) => emit(
        (state as ManageUsersLoaded).copyWith(
          users: current.users,
          clearBusy: true,
          message: failure.message,
        ),
      ),
      (_) => emit(
        (state as ManageUsersLoaded).copyWith(
          clearBusy: true,
          message: locked ? 'Đã khóa tài khoản ${user.displayName}' : 'Đã mở khóa ${user.displayName}',
        ),
      ),
    );
  }

  List<UserEntity> _replace(List<UserEntity> users, String uid, bool locked, String? reason) {
    return users
        .map(
          (u) => u.uid == uid
              ? u.copyWith(
                  status: locked ? UserStatus.locked : UserStatus.active,
                  lockReason: reason,
                  clearLockReason: !locked,
                )
              : u,
        )
        .toList();
  }
}
