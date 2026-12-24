import 'package:flutter/material.dart';
import '../../../../core/utils/court_label.dart';
import '../../../../core/utils/vn_time.dart';
import '../../domain/entities/booking_entity.dart';

/// Hủy trước giờ chơi ít nhất chừng này thì được hoàn 100% (functional-spec
/// 4.5.B) — Worker mới là nơi quyết định thật, ở đây chỉ để báo trước cho
/// người dùng biết họ có được hoàn tiền hay không.
const _refundCutoff = Duration(hours: 6);

/// Hỏi lại trước khi hủy — hủy không hoàn tác được, và hủy sát giờ thì mất
/// tiền, nên không được để 1 lần chạm nhầm là hủy luôn. Trả `true` khi
/// người dùng bấm "Hủy đặt sân".
Future<bool> confirmCancelBooking(
  BuildContext context, {
  required BookingEntity booking,
  required String courtName,
}) async {
  final playStart = parseSlotStartUtc(booking.date, booking.timeSlot);
  final refundable =
      playStart.difference(DateTime.now().toUtc()) >= _refundCutoff;
  final theme = Theme.of(context);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Hủy đặt sân?'),
      content: Text(
        '${courtLabel(courtName)}, ${booking.timeSlot} ngày '
        '${_formatDate(booking.date)}.\n\n'
        '${refundable ? 'Bạn hủy trước giờ chơi từ 6 tiếng trở lên nên sẽ được hoàn 100% tiền.' : 'Còn chưa tới 6 tiếng là tới giờ chơi nên bạn sẽ KHÔNG được hoàn tiền.'}'
        '\n\nHành động này không thể hoàn tác.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Giữ lại'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          child: const Text('Hủy đặt sân'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

String _formatDate(String date) {
  final parts = date.split('-');
  if (parts.length != 3) return date;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}
