import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/error_state.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/entities/revenue_report.dart';
import '../bloc/owner_revenue_cubit.dart';
import '../widgets/revenue_bar_chart.dart';

const _periodLabels = {
  RevenuePeriod.day: 'Theo ngày',
  RevenuePeriod.week: 'Theo tuần',
  RevenuePeriod.month: 'Theo tháng',
};

class OwnerRevenuePage extends StatelessWidget {
  final List<BookingEntity> bookings;

  const OwnerRevenuePage({super.key, required this.bookings});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OwnerRevenueCubit>(param1: bookings)..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Thống kê doanh thu')),
        body: BlocBuilder<OwnerRevenueCubit, OwnerRevenueState>(
          builder: (context, state) {
            final cubit = context.read<OwnerRevenueCubit>();
            if (state.loading) return const Center(child: CircularProgressIndicator());
            if (state.error != null) return ErrorState(message: state.error!, onRetry: cubit.load);
            final report = state.report;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<RevenuePeriod>(
                  showSelectedIcon: false,
                  segments: [
                    for (final p in RevenuePeriod.values)
                      ButtonSegment(value: p, label: Text(_periodLabels[p]!)),
                  ],
                  selected: {state.period},
                  onSelectionChanged: (s) => cubit.setPeriod(s.first),
                ),
                if (state.courts.length > 1) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: state.courtId,
                    decoration: const InputDecoration(labelText: 'Sân', border: OutlineInputBorder()),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Tất cả sân')),
                      for (final c in state.courts) DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: cubit.setCourt,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Kpi(label: 'Doanh thu', value: formatVnd(report.totalRevenue)),
                    _Kpi(label: 'Ca đã bán', value: '${report.totalSold}/${report.totalAvailable}'),
                    _Kpi(label: 'Tỉ lệ lấp đầy', value: '${(report.utilization * 100).toStringAsFixed(1)}%'),
                  ],
                ),
                const SizedBox(height: 24),
                RevenueBarChart(buckets: report.buckets),
                const SizedBox(height: 12),
                Text(
                  'Cột = doanh thu theo ngày chơi; số % dưới mỗi cột = tỉ lệ lấp đầy (ca đã bán / ca mở bán). '
                  'Doanh thu chỉ tính tiền thực giữ lại: ca đã xác nhận, đã chơi, hoặc khách hủy sát giờ không được hoàn.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;

  const _Kpi({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                child: Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
