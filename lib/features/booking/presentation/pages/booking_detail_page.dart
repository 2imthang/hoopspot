import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_key.dart';
import '../../domain/entities/booking_display_status.dart';
import '../../domain/entities/booking_entity.dart';
import '../widgets/booking_status_badge.dart';
import '../../../../core/utils/court_label.dart';

/// Chi tiết 1 lượt đặt sân: thông tin ca, thanh toán VNPay và hoàn tiền —
/// người chơi tự tra được mã giao dịch khi cần hỏi hỗ trợ.
class BookingDetailPage extends StatelessWidget {
  final BookingEntity booking;
  final String courtName;

  const BookingDetailPage({
    super.key,
    required this.booking,
    required this.courtName,
  });

  @override
  Widget build(BuildContext context) {
    final status = booking.displayStatus();
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết lượt đặt sân')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  courtLabel(courtName),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              BookingStatusBadge(booking: booking),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Thông tin ca',
            rows: [
              ('Ngày chơi', displayDateKey(booking.date)),
              ('Khung giờ', booking.timeSlot),
              ('Giá ca', formatVnd(booking.pricePerSlot)),
              ('Mã lượt đặt', booking.id),
              ('Đặt lúc', _dateTime(booking.createdAt)),
            ],
          ),
          _Section(title: 'Thanh toán', rows: _paymentRows(status)),
          if (_hasCancelInfo)
            _Section(title: 'Hủy & hoàn tiền', rows: _refundRows()),
          const SizedBox(height: 8),
          Text(
            'Chính sách: hủy trước giờ chơi ≥ 6 tiếng được hoàn 100%; hủy sát giờ hơn không được hoàn; '
            'sân ngoài trời bị hủy do mưa được hoàn 100%.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  bool get _hasCancelInfo =>
      booking.status == BookingStatus.cancelled || booking.refundStatus != null;

  List<(String, String)> _paymentRows(BookingDisplayStatus status) {
    if (booking.txnRef == null) {
      return [
        ('Phương thức', 'VNPay'),
        (
          'Trạng thái',
          switch (status) {
            BookingDisplayStatus.awaitingPayment =>
              'Chưa thanh toán (đang giữ chỗ)',
            BookingDisplayStatus.expired =>
              'Hết thời gian giữ chỗ, chưa thanh toán',
            _ => 'Chưa ghi nhận thanh toán',
          },
        ),
      ];
    }
    return [
      ('Phương thức', 'VNPay'),
      ('Số tiền', formatVnd(booking.pricePerSlot)),
      ('Mã giao dịch', booking.txnRef!),
      if ((booking.vnpTransactionNo ?? '').isNotEmpty)
        ('Mã GD VNPay', booking.vnpTransactionNo!),
      if (booking.paidAt != null)
        ('Thanh toán lúc', _dateTime(booking.paidAt!)),
    ];
  }

  List<(String, String)> _refundRows() {
    return [
      (
        'Lý do hủy',
        switch (booking.cancelReason) {
          CancelReasonValue.userCancel => 'Bạn tự hủy',
          CancelReasonValue.rain => 'Chủ sân hủy do mưa',
          CancelReasonValue.slotConflict =>
            'Ca đã có người khác đặt trước khi tiền về',
          _ =>
            booking.txnRef == null ? 'Thanh toán không thành công' : 'Không rõ',
        },
      ),
      if (booking.cancelledAt != null)
        ('Hủy lúc', _dateTime(booking.cancelledAt!)),
      (
        'Hoàn tiền',
        switch (booking.refundStatus) {
          RefundStatusValue.refunded =>
            'Đã hoàn ${formatVnd(booking.pricePerSlot)}',
          RefundStatusValue.notEligible =>
            'Không được hoàn (hủy trong vòng 6 tiếng)',
          RefundStatusValue.refundPending => 'Đang chờ Quản trị viên xử lý',
          RefundStatusValue.refundFailed =>
            'VNPay chưa hoàn được, đang xử lý lại',
          _ => 'Không phát sinh',
        },
      ),
      if (booking.refundedAt != null)
        ('Hoàn tiền lúc', _dateTime(booking.refundedAt!)),
    ];
  }

  static String _dateTime(DateTime time) {
    final t = time.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)} ${two(t.day)}/${two(t.month)}/${t.year}';
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;

  const _Section({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
