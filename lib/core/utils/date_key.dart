/// Ngày dạng khoá `yyyy-MM-dd` — cách app lưu `date` của booking, khoá ca và
/// ngày nghỉ của sân trong Firestore (so sánh/sắp xếp được như chuỗi).
String dateKeyOf(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// `yyyy-MM-dd` -> `dd/MM/yyyy` để hiển thị.
String displayDateKey(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  return '${parts[2]}/${parts[1]}/${parts[0]}';
}

/// `yyyy-MM-dd` -> DateTime (00:00 giờ máy).
DateTime parseDateKey(String dateKey) => DateTime.parse(dateKey);
