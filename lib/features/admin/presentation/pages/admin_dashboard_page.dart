import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/error_state.dart';
import '../../domain/admin_dashboard_stats.dart';
import '../bloc/admin_dashboard_cubit.dart';

/// Tab "Tổng quan" của Quản trị viên: người dùng, sân, giao dịch, hoàn tiền
/// và số lượt thanh toán 7 ngày gần nhất.
class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AdminDashboardCubit>()..load(),
      child: BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
        builder: (context, state) => switch (state) {
          AdminDashboardLoading() => const Center(child: CircularProgressIndicator()),
          AdminDashboardError(:final message) => ErrorState(
            message: message,
            onRetry: () => context.read<AdminDashboardCubit>().load(),
          ),
          AdminDashboardLoaded(:final stats) => RefreshIndicator(
            onRefresh: () => context.read<AdminDashboardCubit>().load(),
            child: _DashboardBody(stats: stats),
          ),
        },
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  final AdminDashboardStats stats;

  const _DashboardBody({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Tổng quan hệ thống', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Text('Người dùng & sân', style: title),
        const SizedBox(height: 8),
        _Grid(tiles: [
          ('Người chơi', '${stats.players}', Icons.sports_basketball_outlined),
          ('Chủ sân', '${stats.owners}', Icons.storefront_outlined),
          ('Chủ sân chờ duyệt', '${stats.pendingOwners}', Icons.hourglass_top_outlined),
          ('Tài khoản bị khóa', '${stats.lockedUsers}', Icons.lock_outline),
          ('Sân đang hiển thị', '${stats.visibleCourts}', Icons.stadium_outlined),
          ('Sân bị ẩn', '${stats.hiddenCourts}', Icons.visibility_off_outlined),
        ]),
        const SizedBox(height: 16),
        Text('Giao dịch', style: title),
        const SizedBox(height: 8),
        _Grid(tiles: [
          ('Tổng giao dịch', '${stats.transactions}', Icons.receipt_long_outlined),
          ('Đã thu', formatVnd(stats.collected), Icons.payments_outlined),
          ('Đã hoàn', formatVnd(stats.refunded), Icons.undo_outlined),
          ('Hoàn tiền chưa xong', '${stats.refundIssues}', Icons.report_problem_outlined),
          ('Thanh toán lỗi', '${stats.failedPayments}', Icons.error_outline),
        ]),
        const SizedBox(height: 16),
        Text('Lượt thanh toán 7 ngày gần nhất', style: title),
        const SizedBox(height: 8),
        _WeekBars(days: stats.last7Days),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  final List<(String, String, IconData)> tiles;

  const _Grid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.3,
      children: [
        for (final (label, value, icon) in tiles)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        child: Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ),
                      Text(label, style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WeekBars extends StatelessWidget {
  final List<(String, int)> days;

  const _WeekBars({required this.days});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxCount = days.fold<int>(0, (m, d) => d.$2 > m ? d.$2 : m);
    return SizedBox(
      height: 160,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (label, count) in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('$count', style: theme.textTheme.labelSmall),
                    const SizedBox(height: 2),
                    Container(
                      height: maxCount == 0 ? 2 : 2 + 100 * count / maxCount,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(child: Text(label, style: theme.textTheme.labelSmall)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
