import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../review/domain/entities/review_entity.dart';
import '../../domain/usecases/get_all_courts_usecase.dart';
import '../../domain/usecases/manage_reviews_usecases.dart';

class ManageReviewsState extends Equatable {
  final bool loading;
  final String? error;
  final List<ReviewEntity> reviews;
  final Map<String, String> courtNames;
  final String? busyId;
  final String? message;

  const ManageReviewsState({
    this.loading = true,
    this.error,
    this.reviews = const [],
    this.courtNames = const {},
    this.busyId,
    this.message,
  });

  ManageReviewsState copyWith({
    bool? loading,
    String? error,
    List<ReviewEntity>? reviews,
    Map<String, String>? courtNames,
    String? busyId,
    String? message,
  }) {
    return ManageReviewsState(
      loading: loading ?? this.loading,
      error: error,
      reviews: reviews ?? this.reviews,
      courtNames: courtNames ?? this.courtNames,
      busyId: busyId,
      message: message,
    );
  }

  @override
  List<Object?> get props => [loading, error, reviews, courtNames, busyId, message];
}

/// Tab "Đánh giá" của Quản trị viên: ẩn/hiện đánh giá không phù hợp.
class ManageReviewsCubit extends Cubit<ManageReviewsState> {
  final GetRecentReviewsUseCase getRecentReviewsUseCase;
  final SetReviewHiddenUseCase setReviewHiddenUseCase;
  final GetAllCourtsUseCase getAllCourtsUseCase;

  ManageReviewsCubit({
    required this.getRecentReviewsUseCase,
    required this.setReviewHiddenUseCase,
    required this.getAllCourtsUseCase,
  }) : super(const ManageReviewsState());

  Future<void> load() async {
    emit(const ManageReviewsState());
    final courts = await getAllCourtsUseCase(const NoParams());
    final names = courts.fold((_) => <String, String>{}, (list) => {for (final c in list) c.id: c.name});
    final result = await getRecentReviewsUseCase(const NoParams());
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (reviews) => emit(state.copyWith(loading: false, reviews: reviews, courtNames: names)),
    );
  }

  Future<void> toggleHidden(ReviewEntity review) async {
    final hide = !review.isHidden;
    emit(state.copyWith(busyId: review.id));
    final result = await setReviewHiddenUseCase(
      SetReviewHiddenParams(reviewId: review.id, isHidden: hide),
    );
    result.fold(
      (failure) => emit(state.copyWith(message: failure.message)),
      (_) => emit(
        state.copyWith(
          reviews: [for (final r in state.reviews) r.id == review.id ? r.copyWith(isHidden: hide) : r],
          message: hide ? 'Đã ẩn đánh giá' : 'Đã hiện lại đánh giá',
        ),
      ),
    );
  }
}
