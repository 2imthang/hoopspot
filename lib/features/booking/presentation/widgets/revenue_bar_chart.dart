import 'package:flutter/material.dart';
import '../../domain/entities/revenue_report.dart';

/// Biểu đồ cột đơn giản (không cần thư viện ngoài): chiều cao cột = doanh
/// thu, số % phía trên = tỉ lệ lấp đầy của khoảng đó.
class RevenueBarChart extends StatelessWidget {
  final List<RevenueBucket> buckets;

  const RevenueBarChart({super.key, required this.buckets});

  static String _short(int vnd) {
    if (vnd >= 1000000) return '${(vnd / 1000000).toStringAsFixed(1)}tr';
    if (vnd >= 1000) return '${vnd ~/ 1000}k';
    return '$vnd';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxRevenue = buckets.fold<int>(0, (m, b) => b.revenue > m ? b.revenue : m);
    final small = theme.textTheme.labelSmall;
    return SizedBox(
      height: 220,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final b in buckets)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (b.revenue > 0)
                      FittedBox(child: Text(_short(b.revenue), style: small)),
                    const SizedBox(height: 2),
                    Container(
                      height: maxRevenue == 0 ? 2 : 2 + 150 * b.revenue / maxRevenue,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(child: Text(b.label, style: small)),
                    FittedBox(
                      child: Text(
                        '${(b.utilization * 100).round()}%',
                        style: small?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
