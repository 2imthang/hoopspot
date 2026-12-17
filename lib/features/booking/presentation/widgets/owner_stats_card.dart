import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/owner_revenue_stats.dart';

/// Thẻ tóm tắt đầu tab "Đặt sân của khách": doanh thu tháng này, số ca đã
/// bán trong tháng, số ca sắp tới. Xem [OwnerRevenueStats] cho cách tính.
class OwnerStatsCard extends StatelessWidget {
  final OwnerRevenueStats stats;

  /// Mở màn "Thống kê doanh thu" (theo ngày/tuần/tháng, biểu đồ).
  final VoidCallback? onTap;

  const OwnerStatsCard({super.key, required this.stats, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = theme.colorScheme.onPrimaryContainer;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Doanh thu tháng này',
            style: theme.textTheme.labelLarge?.copyWith(color: onPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            formatVnd(stats.revenue),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _Metric(label: 'Ca đã bán (tháng)', value: '${stats.paidSlots}')),
              Expanded(child: _Metric(label: 'Ca sắp tới', value: '${stats.upcomingSlots}')),
              if (onTap != null)
                TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.bar_chart),
                  label: const Text('Thống kê'),
                  style: TextButton.styleFrom(foregroundColor: onPrimary),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;

  const _Metric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold)),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}
