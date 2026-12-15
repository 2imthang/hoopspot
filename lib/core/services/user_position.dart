import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

typedef LatLngPoint = ({double latitude, double longitude});

/// Vị trí GPS gần nhất của người dùng, dùng chung toàn app (1 singleton
/// trong DI). [DeviceLocationService] cập nhật mỗi lần đọc GPS thành công;
/// thẻ sân và bộ lọc khoảng cách lắng nghe để tự tính lại "x km" mà không
/// phải tự gọi GPS lần nữa.
class UserPosition extends ValueNotifier<LatLngPoint?> {
  UserPosition() : super(null);

  /// Khoảng cách đường chim bay (km) tới 1 điểm, `null` khi chưa có GPS.
  double? distanceKmTo(double latitude, double longitude) {
    final current = value;
    if (current == null) return null;
    return distanceKm(current, (latitude: latitude, longitude: longitude));
  }

  static double distanceKm(LatLngPoint a, LatLngPoint b) =>
      Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude) / 1000;

  /// "850 m" khi dưới 1 km, ngược lại "3,2 km" (dấu phẩy kiểu Việt Nam).
  static String format(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}
