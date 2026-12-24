import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/booking_display_status.dart';
import '../bloc/booking_history_cubit.dart';
import '../pages/booking_detail_page.dart';
import 'booking_status_badge.dart';
import '../../../../core/utils/court_label.dart';

/// 1 thẻ trong tab "Lịch sử" — chạm để mở chi tiết thanh toán/hoàn tiền.
class BookingHistoryCard extends StatelessWidget {
  final BookingHistoryItem item;
  final bool cancelling;
  final VoidCallback onCancel;
  final VoidCallback onWriteReview;
  final VoidCallback onResumePayment;

  const BookingHistoryCard({
    super.key,
    required this.item,
    required this.cancelling,
    required this.onCancel,
    required this.onWriteReview,
    required this.onResumePayment,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final booking = item.booking;
    final status = booking.displayStatus();
    final canCancel = status == BookingDisplayStatus.confirmed;
    final canReview =
        status == BookingDisplayStatus.completed && !item.hasReviewed;
    final canPay = status == BookingDisplayStatus.awaitingPayment;

    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                BookingDetailPage(booking: booking, courtName: item.courtName),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      courtLabel(item.courtName),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  BookingStatusBadge(booking: booking),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${_formatDate(booking.date)} · ${booking.timeSlot} · ${formatVnd(booking.pricePerSlot)}/ca',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (canPay) ...[
                const SizedBox(height: 4),
                Text(
                  'Giữ chỗ tới ${_formatTime(booking.expiresAt!)} — quá giờ chưa thanh toán sẽ tự hủy.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onResumePayment,
                    child: const Text('Thanh toán tiếp'),
                  ),
                ),
              ],
              if (canCancel) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: cancelling ? null : onCancel,
                    child: cancelling
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Hủy đặt sân'),
                  ),
                ),
              ],
              if (canReview) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onWriteReview,
                    child: const Text('Viết đánh giá'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }

  String _formatDate(String yyyyMMdd) {
    final parts = yyyyMMdd.split('-');
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
}
