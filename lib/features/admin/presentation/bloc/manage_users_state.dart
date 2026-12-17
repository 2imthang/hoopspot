part of 'manage_users_cubit.dart';

abstract class ManageUsersState extends Equatable {
  const ManageUsersState();

  @override
  List<Object?> get props => [];
}

class ManageUsersLoading extends ManageUsersState {
  const ManageUsersLoading();
}

class ManageUsersError extends ManageUsersState {
  final String message;

  const ManageUsersError(this.message);

  @override
  List<Object?> get props => [message];
}

class ManageUsersLoaded extends ManageUsersState {
  final List<UserEntity> users;
  final String query;
  final UserRole? roleFilter;
  final UserStatus? statusFilter;
  final String? busyUid;
  final String? message;

  const ManageUsersLoaded({
    required this.users,
    this.query = '',
    this.roleFilter,
    this.statusFilter,
    this.busyUid,
    this.message,
  });

  /// Danh sách sau khi áp ô tìm kiếm (tên/email/SĐT) + 2 bộ lọc.
  List<UserEntity> get visibleUsers {
    final q = query.trim().toLowerCase();
    return users.where((u) {
      if (roleFilter != null && u.role != roleFilter) return false;
      if (statusFilter != null && u.status != statusFilter) return false;
      if (q.isEmpty) return true;
      return u.displayName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.phone.contains(q);
    }).toList();
  }

  ManageUsersLoaded copyWith({
    List<UserEntity>? users,
    String? query,
    UserRole? roleFilter,
    bool clearRoleFilter = false,
    UserStatus? statusFilter,
    bool clearStatusFilter = false,
    String? busyUid,
    bool clearBusy = false,
    String? message,
    bool clearMessage = false,
  }) {
    return ManageUsersLoaded(
      users: users ?? this.users,
      query: query ?? this.query,
      roleFilter: clearRoleFilter ? null : (roleFilter ?? this.roleFilter),
      statusFilter: clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      busyUid: clearBusy ? null : (busyUid ?? this.busyUid),
      message: clearMessage ? null : (message ?? this.message),
    );
  }

  @override
  List<Object?> get props => [users, query, roleFilter, statusFilter, busyUid, message];
}
