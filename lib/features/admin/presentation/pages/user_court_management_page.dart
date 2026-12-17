import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../bloc/manage_courts_cubit.dart';
import '../bloc/manage_reviews_cubit.dart';
import '../widgets/admin_reviews_tab.dart';
import '../bloc/manage_users_cubit.dart';
import '../widgets/admin_users_tab.dart';

/// TASK-034 — "Quản lý Người dùng & Sân" (chỉ Admin), thêm tab "Đánh giá", khớp mockup
/// `docs/screens/user and court management.png`. 2 tab: khóa/mở tài khoản
/// User/Owner đã `active`/`locked` (Owner đang chờ duyệt đã có màn riêng ở
/// TASK-033), và ẩn/hiện sân vi phạm.
class UserCourtManagementPage extends StatelessWidget {
  const UserCourtManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<ManageUsersCubit>()..load()),
        BlocProvider(create: (_) => sl<ManageCourtsCubit>()..load()),
        BlocProvider(create: (_) => sl<ManageReviewsCubit>()..load()),
      ],
      child: const _ManagementView(),
    );
  }
}

enum _ManagementTab { users, courts, reviews }

const _tabLabels = {
  _ManagementTab.users: 'Người dùng',
  _ManagementTab.courts: 'Sân',
  _ManagementTab.reviews: 'Đánh giá',
};

class _ManagementView extends StatefulWidget {
  const _ManagementView();

  @override
  State<_ManagementView> createState() => _ManagementViewState();
}

class _ManagementViewState extends State<_ManagementView> {
  _ManagementTab _tab = _ManagementTab.users;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Quản lý Người dùng & Sân',
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final tab in _ManagementTab.values) ...[
                ChoiceChip(
                  label: Text(_tabLabels[tab]!),
                  selected: _tab == tab,
                  onSelected: (_) => setState(() => _tab = tab),
                  selectedColor: theme.colorScheme.primary,
                  labelStyle: TextStyle(
                    color: _tab == tab ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: switch (_tab) {
            _ManagementTab.users => const AdminUsersTab(),
            _ManagementTab.courts => const _CourtsTab(),
            _ManagementTab.reviews => const AdminReviewsTab(),
          },
        ),
      ],
    );
  }
}

class _CourtsTab extends StatelessWidget {
  const _CourtsTab();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCourtsCubit, ManageCourtsState>(
      listener: (context, state) {
        if (state is ManageCourtsLoaded && state.message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.message!)));
        }
      },
      builder: (context, state) {
        if (state is ManageCourtsLoading) {
          return SkeletonList(itemBuilder: () => const SkeletonListCard(), spacing: 12);
        }
        if (state is ManageCourtsError) {
          return ErrorState(
            message: state.message,
            onRetry: () => context.read<ManageCourtsCubit>().load(),
          );
        }
        final loaded = state as ManageCourtsLoaded;
        if (loaded.courts.isEmpty) {
          return const EmptyState(
            message: 'Chưa có sân nào',
            icon: Icons.stadium_outlined,
          );
        }
        return RefreshIndicator(
          onRefresh: () => context.read<ManageCourtsCubit>().load(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: loaded.courts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final court = loaded.courts[index];
              return _CourtRow(
                court: court,
                busy: loaded.busyCourtId == court.id,
                onToggle: () => context.read<ManageCourtsCubit>().toggleHidden(court),
              );
            },
          ),
        );
      },
    );
  }
}

class _CourtRow extends StatelessWidget {
  final CourtEntity court;
  final bool busy;
  final VoidCallback onToggle;

  const _CourtRow({required this.court, required this.busy, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  court.name,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  court.isHidden ? 'Đã ẩn' : 'Hiển thị trên ứng dụng',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: court.isHidden
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: !court.isHidden,
            onChanged: busy ? null : (_) => onToggle(),
          ),
        ],
      ),
    );
  }
}
