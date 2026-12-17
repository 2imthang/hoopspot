import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../bloc/manage_users_cubit.dart';
import 'reject_reason_dialog.dart';

String _roleLabel(UserRole role) => switch (role) {
  UserRole.user => 'Người chơi',
  UserRole.owner => 'Chủ sân',
  UserRole.admin => 'Quản trị viên',
};

String _initialsOf(String displayName) {
  final parts = displayName.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Tab "Người dùng" ở màn Quản lý của Quản trị viên: tìm theo tên/email/SĐT,
/// lọc theo vai trò + trạng thái, khóa tài khoản kèm lý do bắt buộc.
class AdminUsersTab extends StatelessWidget {
  const AdminUsersTab({super.key});

  Future<void> _onToggle(BuildContext context, UserEntity user) async {
    final cubit = context.read<ManageUsersCubit>();
    if (user.status == UserStatus.locked) {
      await cubit.setLocked(user, locked: false);
      return;
    }
    final reason = await showRejectReasonDialog(
      context,
      title: 'Khóa tài khoản ${user.displayName}',
      hint: 'Người dùng sẽ thấy lý do này khi đăng nhập.',
      placeholder: 'VD: Đặt sân rồi bỏ không đến nhiều lần',
      confirmLabel: 'Khóa tài khoản',
    );
    if (reason != null) await cubit.setLocked(user, locked: true, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageUsersCubit, ManageUsersState>(
      listenWhen: (a, b) => b is ManageUsersLoaded && b.message != null,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text((state as ManageUsersLoaded).message!))),
      builder: (context, state) {
        if (state is ManageUsersLoading) {
          return SkeletonList(itemBuilder: () => const SkeletonListCard(), spacing: 12);
        }
        if (state is ManageUsersError) {
          return ErrorState(
            message: state.message,
            onRetry: () => context.read<ManageUsersCubit>().load(),
          );
        }
        final loaded = state as ManageUsersLoaded;
        final users = loaded.visibleUsers;
        return Column(
          children: [
            _UserFilters(state: loaded),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => context.read<ManageUsersCubit>().load(),
                child: users.isEmpty
                    ? ListView(
                        children: const [
                          EmptyState(message: 'Không có tài khoản phù hợp', icon: Icons.people_outline),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: users.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => _UserRow(
                          user: users[index],
                          busy: loaded.busyUid == users[index].uid,
                          onToggle: () => _onToggle(context, users[index]),
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _UserFilters extends StatelessWidget {
  final ManageUsersLoaded state;

  const _UserFilters({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ManageUsersCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        children: [
          TextField(
            onChanged: cubit.setQuery,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Tìm theo tên, email, số điện thoại',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final role in [null, UserRole.user, UserRole.owner])
                  _chip(
                    role == null ? 'Mọi vai trò' : _roleLabel(role),
                    state.roleFilter == role,
                    () => cubit.setRoleFilter(role),
                  ),
                const SizedBox(width: 8),
                for (final status in [null, UserStatus.active, UserStatus.locked])
                  _chip(
                    switch (status) {
                      null => 'Mọi trạng thái',
                      UserStatus.locked => 'Đã khóa',
                      _ => 'Hoạt động',
                    },
                    state.statusFilter == status,
                    () => cubit.setStatusFilter(status),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: FilterChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
  );
}

class _UserRow extends StatelessWidget {
  final UserEntity user;
  final bool busy;
  final VoidCallback onToggle;

  const _UserRow({required this.user, required this.busy, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = user.status == UserStatus.locked;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: locked ? theme.colorScheme.outlineVariant : theme.colorScheme.primary,
            child: Text(
              _initialsOf(user.displayName),
              style: TextStyle(
                color: locked ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text('${_roleLabel(user.role)} · ${user.phone}', style: muted),
                Text(user.email, style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (locked && (user.lockReason ?? '').isNotEmpty)
                  Text(
                    'Lý do khóa: ${user.lockReason}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(value: !locked, onChanged: busy ? null : (_) => onToggle()),
              Text(
                locked ? 'Đã khóa' : 'Hoạt động',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: locked ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
