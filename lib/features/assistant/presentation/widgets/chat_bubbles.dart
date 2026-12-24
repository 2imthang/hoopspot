import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/services/user_position.dart';
import '../../../../core/utils/date_key.dart';
import '../../../court/presentation/pages/court_detail_page.dart';
import '../../domain/entities/assistant_court_card.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/pending_booking_entity.dart';

/// Gemini trả lời kèm markdown `**in đậm**` — tự tách bằng regex đơn giản
/// thay vì thêm cả package markdown.
List<TextSpan> _parseBoldMarkdown(String text, TextStyle baseStyle) {
  final boldPattern = RegExp(r'\*\*(.+?)\*\*');
  final spans = <TextSpan>[];
  var lastEnd = 0;
  for (final match in boldPattern.allMatches(text)) {
    if (match.start > lastEnd) spans.add(TextSpan(text: text.substring(lastEnd, match.start), style: baseStyle));
    spans.add(TextSpan(text: match.group(1), style: baseStyle.copyWith(fontWeight: FontWeight.bold)));
    lastEnd = match.end;
  }
  if (lastEnd < text.length) spans.add(TextSpan(text: text.substring(lastEnd), style: baseStyle));
  return spans;
}

class ChatMessageBubble extends StatelessWidget {
  final ChatMessageEntity message;
  final bool confirming;
  final bool isLastError;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.confirming,
    required this.isLastError,
    required this.onConfirm,
    required this.onCancel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == ChatRole.user;
    final maxWidth = MediaQuery.of(context).size.width * 0.78;
    final (bg, fg) = isUser
        ? (theme.colorScheme.primary, theme.colorScheme.onPrimary)
        : message.isError
        ? (theme.colorScheme.errorContainer, theme.colorScheme.onErrorContainer)
        : (theme.colorScheme.surfaceContainerHighest, theme.colorScheme.onSurface);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            constraints: BoxConstraints(maxWidth: maxWidth),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.isError) ...[
                  Icon(Icons.error_outline, size: 18, color: fg),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: RichText(text: TextSpan(children: _parseBoldMarkdown(message.text, TextStyle(color: fg)))),
                ),
              ],
            ),
          ),
          if (message.isError && isLastError)
            TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Thử lại')),
          if (message.courts.isNotEmpty) CourtCardStrip(courts: message.courts),
          if (message.pendingBooking != null && !message.pendingBookingResolved)
            PendingBookingCard(
              booking: message.pendingBooking!,
              confirming: confirming,
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

/// Dải thẻ sân cuộn ngang dưới câu trả lời — chạm để mở trang chi tiết sân.
class CourtCardStrip extends StatelessWidget {
  final List<AssistantCourtCard> courts;

  const CourtCardStrip({super.key, required this.courts});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: courts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = courts[i];
          return SizedBox(
            width: 190,
            child: Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CourtDetailPage(courtId: c.courtId)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      Text(c.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      const Spacer(),
                      Text('${formatVnd(c.pricePerSlot)}/ca',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          if (c.ratingCount > 0) ...[
                            Icon(Icons.star, size: 14, color: AppColors.ratingStarFg(context)),
                            Text(' ${c.ratingAverage.toStringAsFixed(1)}  ', style: theme.textTheme.bodySmall),
                          ],
                          Text(c.isOutdoor ? 'Ngoài trời' : 'Trong nhà', style: theme.textTheme.bodySmall),
                          if (c.distanceKm != null) Text(' · ${UserPosition.format(c.distanceKm!)}', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Thẻ xác nhận đề xuất đặt sân: sân, ngày, các ca, giá từng ca, tổng tiền,
/// giữ chỗ 10 phút. Chỉ khi bấm "Xác nhận" app mới tạo lượt đặt thật.
class PendingBookingCard extends StatelessWidget {
  final PendingBookingEntity booking;
  final bool confirming;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const PendingBookingCard({
    super.key,
    required this.booking,
    required this.confirming,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      padding: const EdgeInsets.all(14),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.primary),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Xác nhận đặt sân', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 4),
          Text(booking.courtName, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          Text('Ngày ${displayDateKey(booking.date)}'),
          for (final slot in booking.timeSlots) Text('• $slot — ${formatVnd(booking.pricePerSlot)}'),
          const SizedBox(height: 4),
          Text('Tổng: ${formatVnd(booking.totalAmount)}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          Text('Sau khi xác nhận, ca được giữ 10 phút để thanh toán.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          if (confirming)
            const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: onCancel, child: const Text('Huỷ'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(onPressed: onConfirm, child: const Text('Xác nhận'))),
              ],
            ),
        ],
      ),
    );
  }
}
