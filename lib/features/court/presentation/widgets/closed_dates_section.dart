import 'package:flutter/material.dart';
import '../../../../core/utils/date_key.dart';

/// "Ngày nghỉ đặc biệt" trên màn Giờ hoạt động — sân đóng cả ngày đã chọn
/// (lễ, bảo trì…) dù lịch tuần ngày đó đang mở. Người chơi sẽ thấy "Sân nghỉ
/// vào ngày này" và không đặt được ca nào.
class ClosedDatesSection extends StatelessWidget {
  final List<String> closedDates;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  const ClosedDatesSection({
    super.key,
    required this.closedDates,
    required this.onAdd,
    required this.onRemove,
  });

  Future<void> _pick(BuildContext context) async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'Chọn ngày sân nghỉ',
    );
    if (picked != null) onAdd(dateKeyOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todayKey = dateKeyOf(DateTime.now());
    // Ngày nghỉ đã qua không còn ý nghĩa — ẩn khỏi danh sách hiển thị.
    final upcoming = closedDates.where((d) => d.compareTo(todayKey) >= 0).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ngày nghỉ đặc biệt',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: () => _pick(context),
                icon: const Icon(Icons.event_busy_outlined),
                label: const Text('Thêm ngày'),
              ),
            ],
          ),
          if (upcoming.isEmpty)
            Text(
              'Chưa có ngày nghỉ nào. Thêm ngày lễ hoặc ngày bảo trì sân để khách không đặt được.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final date in upcoming)
                  InputChip(
                    label: Text(displayDateKey(date)),
                    onDeleted: () => onRemove(date),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
