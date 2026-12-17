import '../../../../core/utils/date_key.dart';
import 'court_entity.dart';

/// Trạng thái mở cửa hiện tại của sân, tính theo giờ Việt Nam.
class CourtOpenStatus {
  final bool isOpen;

  /// Câu ngắn để hiển thị, VD "Đang mở · đóng cửa lúc 22:00".
  final String label;

  const CourtOpenStatus(this.isOpen, this.label);
}

extension CourtOpenStatusX on CourtEntity {
  CourtOpenStatus openStatusAt(DateTime nowUtc) {
    final vn = nowUtc.toUtc().add(const Duration(hours: 7));
    final today = weeklySchedule[Weekday.values[vn.weekday - 1]];
    if (isClosedOn(dateKeyOf(vn))) {
      return const CourtOpenStatus(false, 'Hôm nay sân nghỉ');
    }
    if (today == null || !today.isOpen) {
      return const CourtOpenStatus(false, 'Hôm nay đóng cửa');
    }
    final nowMinutes = vn.hour * 60 + vn.minute;
    if (nowMinutes < _minutes(today.openTime)) {
      return CourtOpenStatus(false, 'Đang đóng · mở cửa lúc ${today.openTime}');
    }
    if (nowMinutes >= _minutes(today.closeTime)) {
      return const CourtOpenStatus(false, 'Đã đóng cửa hôm nay');
    }
    return CourtOpenStatus(true, 'Đang mở · đóng cửa lúc ${today.closeTime}');
  }

  bool isOpenAt(DateTime nowUtc) => openStatusAt(nowUtc).isOpen;
}

int _minutes(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}
