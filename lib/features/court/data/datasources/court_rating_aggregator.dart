import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/firestore_collections.dart';

/// Điểm đánh giá đã gộp của 1 sân.
typedef CourtRating = ({int count, double average});

/// Tính điểm đánh giá trung bình cho đúng các sân cần hiển thị bằng truy vấn
/// tổng hợp (count + sum) của Firestore: mỗi sân chỉ tốn khoảng 1 lượt đọc
/// thay vì tải toàn bộ collection `reviews` (trước đây ~500 lượt đọc mỗi lần
/// mở Trang chủ — từng làm cạn hạn mức đọc miễn phí theo ngày khi chạy
/// thực nghiệm với bộ dữ liệu lớn). Đánh giá bị Quản trị viên ẩn thường rất
/// ít nên được đọc riêng rồi trừ ra.
class CourtRatingAggregator {
  final FirebaseFirestore firestore;

  const CourtRatingAggregator(this.firestore);

  CollectionReference<Map<String, dynamic>> get _reviews =>
      firestore.collection(FirestoreCollections.reviews);

  Future<Map<String, CourtRating>> load(List<String> courtIds) async {
    final hidden = await _reviews.where('isHidden', isEqualTo: true).get();
    final entries = await Future.wait(
      courtIds.toSet().map((id) async {
        final snapshot = await _reviews
            .where('courtId', isEqualTo: id)
            .aggregate(count(), sum('rating'))
            .get();
        var total = snapshot.count ?? 0;
        var ratingSum = snapshot.getSum('rating') ?? 0;
        for (final doc in hidden.docs) {
          if (doc.data()['courtId'] != id) continue;
          total -= 1;
          ratingSum -= (doc.data()['rating'] as num? ?? 0);
        }
        final rating = (
          count: total,
          average: total <= 0 ? 0.0 : ratingSum / total,
        );
        return MapEntry(id, rating);
      }),
    );
    return Map.fromEntries(entries);
  }
}
