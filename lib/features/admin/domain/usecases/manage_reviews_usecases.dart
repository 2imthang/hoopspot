import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../review/domain/entities/review_entity.dart';
import '../../../review/domain/repositories/review_repository.dart';

/// Quản trị viên xem đánh giá mới nhất để kiểm duyệt.
class GetRecentReviewsUseCase implements UseCase<List<ReviewEntity>, NoParams> {
  final ReviewRepository repository;

  const GetRecentReviewsUseCase(this.repository);

  @override
  Future<Either<Failure, List<ReviewEntity>>> call(NoParams params) =>
      repository.getRecentReviews();
}

/// Ẩn / hiện lại 1 đánh giá không phù hợp.
class SetReviewHiddenUseCase implements UseCase<void, SetReviewHiddenParams> {
  final ReviewRepository repository;

  const SetReviewHiddenUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(SetReviewHiddenParams params) =>
      repository.setReviewHidden(reviewId: params.reviewId, isHidden: params.isHidden);
}

class SetReviewHiddenParams extends Equatable {
  final String reviewId;
  final bool isHidden;

  const SetReviewHiddenParams({required this.reviewId, required this.isHidden});

  @override
  List<Object?> get props => [reviewId, isHidden];
}
