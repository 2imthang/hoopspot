import 'package:flutter_test/flutter_test.dart';
import 'package:hoop_spot/core/utils/court_label.dart';

void main() {
  test('thêm chữ Sân khi tên chưa có', () {
    expect(courtLabel('Zone67'), 'Sân Zone67');
  });

  test('không lặp chữ Sân khi tên đã có sẵn', () {
    expect(
      courtLabel('Sân bóng rổ Cầu Giấy Arena'),
      'Sân bóng rổ Cầu Giấy Arena',
    );
    expect(courtLabel('sân Amigos'), 'sân Amigos');
  });
}
