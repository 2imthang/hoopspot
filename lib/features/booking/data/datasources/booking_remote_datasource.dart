import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/firestore_collections.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/network_error_mapper.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../models/booking_model.dart';

abstract class BookingRemoteDataSource {
  Future<BookingModel> createBooking({
    required String courtId,
    required String ownerId,
    required String date,
    required String timeSlot,
    required int pricePerSlot,
  });

  /// Các ca của [courtId] + [date] đang bị chiếm và trạng thái khoá — dùng
  /// đúng quy tắc của transaction chống trùng ([isSlotLockActive]).
  Future<Map<String, SlotLockStatus>> getBookedSlots({
    required String courtId,
    required String date,
  });

  /// Chủ sân khoá ([blocked] = true) hoặc mở lại 1 ca không cho khách đặt.
  /// Chạy trong transaction để không khoá đè lên ca vừa có người giữ chỗ.
  Future<void> setSlotBlocked({
    required String courtId,
    required String date,
    required String timeSlot,
    required bool blocked,
  });

  Stream<List<BookingModel>> watchBookingsStatus(List<String> bookingIds);

  /// Toàn bộ booking của 1 user, mới nhất trước — dùng cho Booking History
  /// (TASK-027).
  Stream<List<BookingModel>> watchMyBookings(String userId);

  /// Toàn bộ booking tại [courtId] của chính Owner đang đăng nhập
  /// (TASK-031) — filter theo `ownerId` (không phải `courtId` đơn lẻ) để
  /// thỏa điều kiện Security Rule cho phép list-query trên `bookings`.
  Future<List<BookingModel>> getOwnerCourtBookings(String courtId);

  /// Toàn bộ booking tại MỌI sân của Owner đang đăng nhập, mới nhất trước —
  /// "Đặt sân của khách" (TASK-032).
  Stream<List<BookingModel>> watchOwnerBookings(String ownerId);

  /// Admin (TASK-035) — mọi booking đã rời `pendingPayment`, mới nhất
  /// trước.
  Future<List<BookingModel>> getAllTransactions();
}

class BookingRemoteDataSourceImpl implements BookingRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;

  BookingRemoteDataSourceImpl({
    required this.firestore,
    required this.firebaseAuth,
  });

  CollectionReference<Map<String, dynamic>> get _bookings =>
      firestore.collection(FirestoreCollections.bookings);

  CollectionReference<Map<String, dynamic>> get _slotLocks =>
      firestore.collection(FirestoreCollections.slotLocks);

  CollectionReference<Map<String, dynamic>> get _users =>
      firestore.collection(FirestoreCollections.users);

  String get _currentUserId {
    final uid = firebaseAuth.currentUser?.uid;
    if (uid == null) {
      throw const ServerException(message: 'Chưa đăng nhập');
    }
    return uid;
  }

  /// One doc ID per (courtId, date, timeSlot) — none of the 3 parts can
  /// contain `_`, so joining with it can't collide two different slots
  /// onto the same ID.
  String _slotLockId(String courtId, String date, String timeSlot) =>
      '${courtId}_${date}_$timeSlot';

  bool _isLockActive(Map<String, dynamic> lock, DateTime now) =>
      isSlotLockActive(
        status: lock['status'] as String?,
        expiresAt: (lock['expiresAt'] as Timestamp?)?.toDate(),
        now: now,
      );

  @override
  Future<BookingModel> createBooking({
    required String courtId,
    required String ownerId,
    required String date,
    required String timeSlot,
    required int pricePerSlot,
  }) async {
    final userId = _currentUserId;
    final bookingRef = _bookings.doc();
    final slotLockRef = _slotLocks.doc(_slotLockId(courtId, date, timeSlot));

    try {
      // Snapshot tên hiển thị vào booking (TASK-032) — Owner cần thấy tên
      // khách ở "Đặt sân của khách" nhưng không có quyền đọc `users/{uid}`
      // của người khác (Security Rules chỉ cho tự đọc), nên phải lưu kèm ở
      // đây lúc tạo booking, ngoài transaction (đọc đúng 1 lần, không cần
      // nhất quán tuyệt đối với transaction chống trùng slot).
      final userDoc = await _users.doc(userId).get();
      final userName = userDoc.data()?['displayName'] as String? ?? 'Người dùng ẩn danh';

      // Returning `null` (instead of throwing) when the slot is taken —
      // throwing a non-FirebaseException out of the transaction closure
      // trips a bug in cloud_firestore's Android transaction bridge
      // ("Bad state: Future already completed"). Deciding whether to
      // throw SlotUnavailableException happens after runTransaction
      // returns, once we're safely back on the normal await path.
      final booking = await firestore.runTransaction<BookingModel?>((
        tx,
      ) async {
        final now = DateTime.now();
        final lockSnap = await tx.get(slotLockRef);

        // Ca đã thanh toán/bị Chủ sân khoá luôn chiếm; giữ chỗ chỉ chiếm tới
        // khi hết 10 phút; ca đã hủy được đặt lại (xem slot_lock_status.dart).
        if (lockSnap.exists && _isLockActive(lockSnap.data()!, now)) {
          return null;
        }

        final newBooking = BookingModel(
          id: bookingRef.id,
          userId: userId,
          userName: userName,
          courtId: courtId,
          ownerId: ownerId,
          date: date,
          timeSlot: timeSlot,
          pricePerSlot: pricePerSlot,
          status: BookingStatus.pendingPayment,
          expiresAt: now.add(bookingHoldDuration),
          createdAt: now,
        );

        tx.set(bookingRef, newBooking.toFirestore());
        tx.set(slotLockRef, {
          'bookingId': newBooking.id,
          'courtId': courtId,
          'date': date,
          'timeSlot': timeSlot,
          'status': newBooking.status.name,
          'expiresAt': Timestamp.fromDate(newBooking.expiresAt!),
        });

        return newBooking;
      });

      if (booking == null) {
        throw const SlotUnavailableException();
      }
      return booking;
    } on FirebaseException catch (e) {
      // functional-spec 4.4 edge case: sân bị Admin ẩn ngay giữa lúc User
      // đang xem (Rules chặn `create` nếu `courts/{courtId}.isHidden` là
      // true) — Firestore chỉ trả về "permission-denied" chung chung, đổi
      // thành thông báo đúng ý người dùng thay vì lộ chi tiết kỹ thuật.
      if (e.code == 'permission-denied') {
        throw const ServerException(message: 'Sân hiện không khả dụng');
      }
      final message = firebaseErrorMessage(e, fallback: 'Không thể tạo lượt đặt sân');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<Map<String, SlotLockStatus>> getBookedSlots({
    required String courtId,
    required String date,
  }) async {
    try {
      final snapshot = await _slotLocks
          .where('courtId', isEqualTo: courtId)
          .where('date', isEqualTo: date)
          .get();

      final now = DateTime.now();
      return {
        for (final doc in snapshot.docs)
          if (_isLockActive(doc.data(), now))
            doc.data()['timeSlot'] as String:
                slotLockStatusOf(doc.data()['status'] as String?)!,
      };
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải danh sách khung giờ');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Future<void> setSlotBlocked({
    required String courtId,
    required String date,
    required String timeSlot,
    required bool blocked,
  }) async {
    final ownerId = _currentUserId;
    final ref = _slotLocks.doc(_slotLockId(courtId, date, timeSlot));
    try {
      final ok = await firestore.runTransaction<bool>((tx) async {
        final snap = await tx.get(ref);
        final data = snap.data();
        final status = slotLockStatusOf(data?['status'] as String?);
        if (blocked) {
          // Chỉ khoá được ca đang trống (giống quy tắc chống trùng).
          if (data != null && _isLockActive(data, DateTime.now())) return false;
        } else if (status != SlotLockStatus.blocked) {
          return false; // chỉ mở được ca do chủ sân khoá
        }
        tx.set(ref, {
          'courtId': courtId,
          'date': date,
          'timeSlot': timeSlot,
          'status': blocked ? SlotLockStatus.blocked.name : SlotLockStatus.cancelled.name,
          'blockedBy': ownerId,
          'bookingId': null,
          'expiresAt': null,
        });
        return true;
      });
      if (!ok) throw const SlotUnavailableException();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể cập nhật khung giờ');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Stream<List<BookingModel>> watchBookingsStatus(List<String> bookingIds) {
    // `whereIn` caps at 30 values — plenty for 1 checkout's worth of slots.
    // Also filtering by `userId` isn't just belt-and-suspenders here: the
    // `bookings` security rule checks `resource.data.userId`, and Firestore
    // rejects a list query with `permission-denied` unless that same field
    // is constrained by an equality filter in the query itself.
    return _bookings
        .where(FieldPath.documentId, whereIn: bookingIds)
        .where('userId', isEqualTo: _currentUserId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<BookingModel>> watchMyBookings(String userId) {
    return _bookings
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<BookingModel>> getOwnerCourtBookings(String courtId) async {
    try {
      final snapshot = await _bookings
          .where('ownerId', isEqualTo: _currentUserId)
          .where('courtId', isEqualTo: courtId)
          .get();
      return snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải danh sách lượt đặt sân');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }

  @override
  Stream<List<BookingModel>> watchOwnerBookings(String ownerId) {
    return _bookings
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromFirestore(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<BookingModel>> getAllTransactions() async {
    try {
      // Không lọc `status` bằng where() để khỏi cần thêm composite index —
      // dữ liệu cỡ portfolio project, lọc `pendingPayment` ở client là đủ
      // đơn giản và rẻ.
      final snapshot = await _bookings.orderBy('createdAt', descending: true).get();
      return snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc.id, doc.data()))
          .where((b) => b.status != BookingStatus.pendingPayment)
          .toList();
    } on FirebaseException catch (e) {
      final message = firebaseErrorMessage(e, fallback: 'Không thể tải danh sách giao dịch');
      if (isNetworkFirebaseError(e)) throw NetworkException(message: message);
      throw ServerException(message: message);
    }
  }
}
