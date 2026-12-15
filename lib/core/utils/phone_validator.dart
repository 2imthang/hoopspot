const _invalidPhoneMessage = 'Số điện thoại không hợp lệ (10 số, bắt đầu bằng 0)';

/// Số điện thoại Việt Nam: 10 số, bắt đầu bằng 0 (cho phép gõ kèm dấu cách).
/// Dùng chung cho Đăng ký, Hoàn tất hồ sơ Google, Sửa hồ sơ, Form sân.
String? validatePhone(String? value) {
  final digitsOnly = value?.replaceAll(' ', '') ?? '';
  if (!RegExp(r'^0\d{9}$').hasMatch(digitsOnly)) return _invalidPhoneMessage;
  return null;
}

/// Giống [validatePhone] nhưng cho phép để trống (field không bắt buộc).
String? validateOptionalPhone(String? value) {
  if ((value ?? '').trim().isEmpty) return null;
  return validatePhone(value);
}
