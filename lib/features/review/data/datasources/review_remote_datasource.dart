import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/firestore_collections.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/network_error_mapper.dart';
import '../models/review_model.dart';

abstract class ReviewRemoteDataSource {
  Future<void> createReview({
    required String bookingId,
    required String courtId,
    required int rating,
    required String comment,
  });

  Future<List<ReviewModel>> getCourtReviews(String courtId);

  Future<Set<String>> getMyReviewedBookingIds(String userId);

  /// Quản trị viên: đánh giá mới nhất trên toàn hệ thống (kể cả đã ẩn).
  Future<List<ReviewModel>> getRecentReviews();

  Future<void> setReviewHidden({required String reviewId, required bool isHidden});
}

class ReviewRemoteDataSourceImpl implements ReviewRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;

  ReviewRemoteDataSourceImpl({required this.firestore, required this.firebaseAuth});

  CollectionReference<Map<String, dynamic>> get _reviews =>
      firestore.collection(FirestoreCollections.reviews);

  @override
  Future<void> createReview({
    required String bookingId,
    required String courtId,
    required int rating,
    required String comment,
  }) async {
    final user = firebaseAuth.currentUser;
    if (user == null) {
      throw const ServerException(message: 'Chưa đăng nhập');
    }
    try {
      // Tên lấy từ `users/{uid}` (giống lúc tạo booking) — `user.displayName`
      // của Firebase Auth luôn rỗng với tài khoản đăng ký bằng email, khiến
      // mọi đánh giá của họ hiện "Người dùng ẩn danh".
      final userDoc = await firestore
          .collection(FirestoreCollections.users)
          .doc(user.uid)
          .get();
      final review = ReviewModel(
        id: bookingId,
        courtId: courtId,
        userId: user.uid,
        userName: userDoc.data()?['displayName'] as String? ??
            user.displayName ??
            'Người dùng ẩn danh',
        rating: rating,
        comment: comment,
        createdAt: DateTime.now(),
      );
      // `.set()` không `merge` — nếu doc đã tồn tại (đã đánh giá booking
      // này rồi), Firestore Rules coi đây là `update` và chặn lại (xem
      // `firestore.rules`).
      await _reviews.doc(bookingId).set(review.toFirestore());
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể gửi đánh giá');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<List<ReviewModel>> getCourtReviews(String courtId) async {
    try {
      final snapshot = await _reviews
          .where('courtId', isEqualTo: courtId)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .get();
      // Lọc ẩn ở client: đánh giá cũ không có field `isHidden` nên không
      // dùng được `where('isHidden', isEqualTo: false)`.
      return snapshot.docs
          .map((doc) => ReviewModel.fromFirestore(doc.id, doc.data()))
          .where((review) => !review.isHidden)
          .take(20)
          .toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải đánh giá');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<List<ReviewModel>> getRecentReviews() async {
    try {
      final snapshot = await _reviews.orderBy('createdAt', descending: true).limit(100).get();
      return snapshot.docs.map((doc) => ReviewModel.fromFirestore(doc.id, doc.data())).toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải đánh giá');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<void> setReviewHidden({required String reviewId, required bool isHidden}) async {
    try {
      await _reviews.doc(reviewId).update({'isHidden': isHidden});
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể cập nhật đánh giá');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<Set<String>> getMyReviewedBookingIds(String userId) async {
    try {
      final snapshot = await _reviews.where('userId', isEqualTo: userId).get();
      return snapshot.docs.map((doc) => doc.id).toSet();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải danh sách đã đánh giá');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }
}
