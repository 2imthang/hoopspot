/// Tên sân để hiển thị kèm chữ "Sân" phía trước.
///
/// Nhiều chủ sân đặt tên đã có sẵn chữ "Sân" (vd "Sân bóng rổ Cầu Giấy Arena"),
/// nên chỉ thêm "Sân " khi tên chưa bắt đầu bằng chữ đó, tránh hiện "Sân Sân ...".
String courtLabel(String name) {
  final trimmed = name.trim();
  if (trimmed.toLowerCase().startsWith('sân')) return trimmed;
  return 'Sân $trimmed';
}
