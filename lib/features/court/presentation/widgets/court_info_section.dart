import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/court_entity.dart';
import '../../domain/entities/court_open_status.dart';
import '../../domain/entities/day_schedule.dart';

const _weekdayNames = {
  Weekday.mon: 'Thứ 2',
  Weekday.tue: 'Thứ 3',
  Weekday.wed: 'Thứ 4',
  Weekday.thu: 'Thứ 5',
  Weekday.fri: 'Thứ 6',
  Weekday.sat: 'Thứ 7',
  Weekday.sun: 'Chủ nhật',
};

/// Phần "Giờ mở cửa" + "Liên hệ" ở trang chi tiết sân — người chơi cần
/// biết sân mở khi nào và gọi hỏi được trước khi đặt.
class CourtInfoSection extends StatelessWidget {
  final CourtEntity court;

  const CourtInfoSection({super.key, required this.court});

  /// Gom các ngày liền nhau có cùng giờ thành 1 dòng, VD "Thứ 2 – Thứ 6".
  List<(String, String)> _groupedRows() {
    final rows = <(String, String)>[];
    Weekday? start;
    Weekday? prev;
    String? prevText;
    void flush() {
      if (start == null) return;
      final label = start == prev
          ? _weekdayNames[start]!
          : '${_weekdayNames[start]} – ${_weekdayNames[prev]}';
      rows.add((label, prevText!));
    }

    for (final day in Weekday.values) {
      final text = _hoursText(court.weeklySchedule[day]);
      if (text != prevText) {
        flush();
        start = day;
      }
      prev = day;
      prevText = text;
    }
    flush();
    return rows;
  }

  String _hoursText(DaySchedule? schedule) {
    if (schedule == null || !schedule.isOpen) return 'Đóng cửa';
    return '${schedule.openTime} – ${schedule.closeTime}';
  }

  Future<void> _call(BuildContext context) async {
    final launched = await launchUrl(Uri(scheme: 'tel', path: court.phone));
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được ứng dụng gọi điện')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Giờ mở cửa', style: titleStyle),
        const SizedBox(height: 6),
        _OpenStatusChip(status: court.openStatusAt(DateTime.now())),
        const SizedBox(height: 8),
        for (final (days, hours) in _groupedRows())
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Expanded(child: Text(days, style: theme.textTheme.bodyMedium)),
                Text(
                  hours,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: hours == 'Đóng cửa' ? theme.colorScheme.error : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        if (court.phone.isNotEmpty || court.ownerName.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Liên hệ', style: titleStyle),
          const SizedBox(height: 4),
        ],
        if (court.ownerName.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: Text(court.ownerName),
            subtitle: const Text('Chủ sân'),
          ),
        if (court.phone.isNotEmpty) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_outlined),
            title: Text(court.phone),
            subtitle: const Text('Gọi cho chủ sân để hỏi thêm'),
            trailing: FilledButton.tonal(
              onPressed: () => _call(context),
              child: const Text('Gọi'),
            ),
          ),
        ],
      ],
    );
  }
}

class _OpenStatusChip extends StatelessWidget {
  final CourtOpenStatus status;

  const _OpenStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = status.isOpen ? AppColors.successFg(context) : Theme.of(context).colorScheme.error;
    return Row(
      children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 6),
        Text(status.label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
