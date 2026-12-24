import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/admin_dashboard_stats.dart';
import '../../domain/usecases/get_all_courts_usecase.dart';
import '../../domain/usecases/get_all_transactions_usecase.dart';
import '../../domain/usecases/get_manageable_users_usecase.dart';
import '../../domain/usecases/count_pending_owners_usecase.dart';

sealed class AdminDashboardState {
  const AdminDashboardState();
}

class AdminDashboardLoading extends AdminDashboardState {
  const AdminDashboardLoading();
}

class AdminDashboardError extends AdminDashboardState {
  final String message;

  const AdminDashboardError(this.message);
}

class AdminDashboardLoaded extends AdminDashboardState {
  final AdminDashboardStats stats;

  const AdminDashboardLoaded(this.stats);
}

/// Tab "Tổng quan" của Quản trị viên.
class AdminDashboardCubit extends Cubit<AdminDashboardState> {
  final GetManageableUsersUseCase getManageableUsersUseCase;
  final CountPendingOwnersUseCase countPendingOwnersUseCase;
  final GetAllCourtsUseCase getAllCourtsUseCase;
  final GetAllTransactionsUseCase getAllTransactionsUseCase;

  AdminDashboardCubit({
    required this.getManageableUsersUseCase,
    required this.countPendingOwnersUseCase,
    required this.getAllCourtsUseCase,
    required this.getAllTransactionsUseCase,
  }) : super(const AdminDashboardLoading());

  Future<void> load() async {
    emit(const AdminDashboardLoading());
    try {
      final users = await getManageableUsersUseCase(const NoParams());
      final courts = await getAllCourtsUseCase(const NoParams());
      final bookings = await getAllTransactionsUseCase(const NoParams());
      final pending = await countPendingOwnersUseCase(const NoParams());
      final failure = [users, courts, bookings, pending].map((r) => r.fold((f) => f, (_) => null)).nonNulls;
      if (failure.isNotEmpty) {
        emit(AdminDashboardError(failure.first.message));
        return;
      }
      emit(
        AdminDashboardLoaded(
          AdminDashboardStats.compute(
            users: users.getOrElse(() => const []),
            pendingOwners: pending.getOrElse(() => 0),
            courts: courts.getOrElse(() => const []),
            bookings: bookings.getOrElse(() => const []),
          ),
        ),
      );
    } catch (_) {
      emit(const AdminDashboardError('Không thể tải số liệu tổng quan'));
    }
  }
}
