import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/firestore_collections.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/network_error_mapper.dart';
import '../../domain/entities/court_entity.dart';
import '../../domain/entities/day_schedule.dart';
import '../models/court_model.dart';
import 'court_rating_aggregator.dart';

abstract class CourtRemoteDataSource {
  Future<CourtModel> createCourt({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  });

  Future<CourtModel> updateCourt({
    required String courtId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  });

  Future<void> deleteCourt(String courtId);

  Future<CourtModel> updateCourtSchedule({
    required String courtId,
    required Map<Weekday, DaySchedule> weeklySchedule,
    required List<String> closedDates,
  });

  Future<List<CourtModel>> getOwnerCourts();

  Future<CourtModel> getCourtById(String courtId);

  Future<List<CourtModel>> getVisibleCourts();

  Future<List<CourtModel>> getAllCourts();

  Future<void> setCourtHidden({
    required String courtId,
    required bool isHidden,
  });
}

class CourtRemoteDataSourceImpl implements CourtRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;

  CourtRemoteDataSourceImpl({
    required this.firestore,
    required this.firebaseAuth,
  });

  CollectionReference<Map<String, dynamic>> get _courts =>
      firestore.collection(FirestoreCollections.courts);

  String get _currentOwnerId {
    final uid = firebaseAuth.currentUser?.uid;
    if (uid == null) {
      throw const ServerException(message: 'Chưa đăng nhập');
    }
    return uid;
  }

  Future<String> _currentOwnerName() async {
    final doc = await firestore
        .collection(FirestoreCollections.users)
        .doc(_currentOwnerId)
        .get();
    return doc.data()?['displayName'] as String? ?? '';
  }

  @override
  Future<CourtModel> createCourt({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  }) async {
    final docRef = _courts.doc();
    final court = CourtModel(
      id: docRef.id,
      ownerId: _currentOwnerId,
      ownerName: await _currentOwnerName(),
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      imageUrls: imageUrls,
      pricePerSlot: pricePerSlot,
      amenities: amenities,
      phone: phone,
      isOutdoor: isOutdoor,
      isHidden: false,
      weeklySchedule: CourtModel.defaultWeeklySchedule(),
      createdAt: DateTime.now(),
    );
    try {
      await docRef.set(court.toFirestore());
      return court;
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tạo sân');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<CourtModel> updateCourt({
    required String courtId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  }) async {
    try {
      await _courts.doc(courtId).update({
        'name': name,
        'address': address,
        'location': GeoPoint(latitude, longitude),
        'imageUrls': imageUrls,
        'pricePerSlot': pricePerSlot,
        'amenities': amenities,
        'phone': phone,
        'isOutdoor': isOutdoor,
        // Cập nhật lại tên chủ sân phòng khi chủ sân đã đổi tên hiển thị.
        'ownerName': await _currentOwnerName(),
      });
      return getCourtById(courtId);
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể cập nhật sân',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<void> deleteCourt(String courtId) async {
    try {
      await _courts.doc(courtId).delete();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể xóa sân');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<CourtModel> updateCourtSchedule({
    required String courtId,
    required Map<Weekday, DaySchedule> weeklySchedule,
    required List<String> closedDates,
  }) async {
    try {
      await _courts.doc(courtId).update({
        'weeklySchedule': CourtModel.encodeWeeklySchedule(weeklySchedule),
        'closedDates': closedDates,
      });
      return getCourtById(courtId);
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể cập nhật giờ hoạt động',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<List<CourtModel>> getOwnerCourts() async {
    try {
      final snapshot = await _courts
          .where('ownerId', isEqualTo: _currentOwnerId)
          .get();
      return snapshot.docs
          .map((doc) => CourtModel.fromFirestore(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể tải danh sách sân',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<CourtModel> getCourtById(String courtId) async {
    try {
      final doc = await _courts.doc(courtId).get();
      if (!doc.exists) {
        throw const ServerException(message: 'Không tìm thấy sân');
      }
      // Điểm/số đánh giá tính trên toàn bộ đánh giá của sân (giống Trang
      // chủ), không phải trên 20 đánh giá mới nhất mà trang chi tiết tải.
      final rating = (await CourtRatingAggregator(firestore).load([doc.id]))[doc.id];
      return CourtModel.fromFirestore(doc.id, {
        ...doc.data()!,
        'ratingCount': rating?.count ?? 0,
        'ratingAverage': rating?.average ?? 0.0,
      });
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể tải thông tin sân',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<List<CourtModel>> getVisibleCourts() async {
    try {
      final snapshot = await _courts
          .where('isHidden', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .get();
      return _withRatings(snapshot.docs);
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể tải danh sách sân',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  /// Gắn điểm đánh giá (truy vấn tổng hợp, xem [CourtRatingAggregator]) vào
  /// từng sân để Trang chủ/Tìm kiếm hiển thị và sắp xếp theo đánh giá.
  Future<List<CourtModel>> _withRatings(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final ratings = await CourtRatingAggregator(
      firestore,
    ).load(docs.map((d) => d.id).toList());
    return docs.map((doc) {
      final rating = ratings[doc.id];
      return CourtModel.fromFirestore(doc.id, {
        ...doc.data(),
        'ratingCount': rating?.count ?? 0,
        'ratingAverage': rating?.average ?? 0.0,
      });
    }).toList();
  }

  @override
  Future<List<CourtModel>> getAllCourts() async {
    try {
      final snapshot = await _courts
          .orderBy('createdAt', descending: true)
          .get();
      return snapshot.docs
          .map((doc) => CourtModel.fromFirestore(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể tải danh sách sân',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<void> setCourtHidden({
    required String courtId,
    required bool isHidden,
  }) async {
    try {
      await _courts.doc(courtId).update({'isHidden': isHidden});
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(
        e,
        fallback: 'Không thể cập nhật trạng thái hiển thị',
      );
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }
}
