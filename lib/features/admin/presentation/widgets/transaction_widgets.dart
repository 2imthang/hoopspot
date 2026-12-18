import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../booking/domain/entities/booking_entity.dart';
import '../bloc/transactions_cubit.dart';

/// Dòng tổng ở đầu màn Giao dịch: tổng tiền thu, tổng đã hoàn, số giao dịch
/// (tính trên toàn bộ giao dịch, không phụ thuộc bộ lọc đang chọn).
class TransactionsSummary extends StatelessWidget {
  final TransactionTotals totals;

  const TransactionsSummary({super.key, required this.totals});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _SummaryTile(
          label: 'Đã thu',
          value: formatVnd(totals.collected),
          color: AppColors.successFg(context),
        ),
        const SizedBox(width: 8),
        _SummaryTile(
          label: 'Đã hoàn',
          value: formatVnd(totals.refunded),
          color: AppColors.infoFg(context),
        ),
        const SizedBox(width: 8),
        _SummaryTile(
          label: 'Giao dịch',
          value: '${totals.count}',
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              child: Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet chi tiết 1 giao dịch (chỉ đọc) — Admin tra cứu khi có
/// khiếu nại: mã đầy đủ, người đặt, sân, ca, số tiền, lý do hủy.
void showTransactionDetail(
  BuildContext context,
  TransactionItem item,
  String statusLabel,
) {
  final booking = item.booking;
  final parts = booking.date.split('-');
  final reason = switch (booking.cancelReason) {
    CancelReasonValue.rain => 'Chủ sân hủy do mưa',
    CancelReasonValue.userCancel => 'Khách tự hủy',
    _ => null,
  };
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chi tiết giao dịch',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _DetailRow('Mã lượt đặt', booking.id, selectable: true),
            _DetailRow('Người đặt', booking.userName),
            _DetailRow('Sân', item.courtName),
            _DetailRow('Ngày chơi', '${parts[2]}/${parts[1]}/${parts[0]}'),
            _DetailRow('Ca', booking.timeSlot),
            _DetailRow('Số tiền', formatVnd(booking.pricePerSlot)),
            _DetailRow('Trạng thái', statusLabel),
            if (reason != null) _DetailRow('Lý do hủy', reason),
          ],
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool selectable;

  const _DetailRow(this.label, this.value, {this.selectable = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: selectable
                ? SelectableText(value, style: style)
                : Text(value, style: style),
          ),
        ],
      ),
    );
  }
}
