/// Quy tắc ca dùng chung (màn chọn ca của người chơi, màn khoá ca của Chủ
/// sân): 1 ca = 2 tiếng cố định, tính từ giờ mở tới giờ đóng của ngày đó.
const slotHours = 2;

List<String> generateDaySlots(String openTime, String closeTime) {
  final openHour = int.parse(openTime.split(':')[0]);
  final closeHour = int.parse(closeTime.split(':')[0]);
  String pad(int h) => h.toString().padLeft(2, '0');
  return [
    for (var h = openHour; h + slotHours <= closeHour; h += slotHours)
      '${pad(h)}:00-${pad(h + slotHours)}:00',
  ];
}

/// Ca của hôm nay đã tới/qua giờ bắt đầu — không đặt/khoá được nữa.
bool isPastSlotOn(DateTime date, String slot, [DateTime? now]) {
  final current = now ?? DateTime.now();
  final sameDay = date.year == current.year && date.month == current.month && date.day == current.day;
  if (!sameDay) return false;
  return int.parse(slot.split(':')[0]) <= current.hour;
}
