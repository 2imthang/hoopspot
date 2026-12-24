import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../review/domain/entities/review_entity.dart';
import '../bloc/manage_reviews_cubit.dart';
import '../../../../core/utils/court_label.dart';

/// Tab "Đánh giá" ở màn Quản lý của Quản trị viên — ẩn đánh giá không phù
/// hợp (ngôn từ xấu, spam). Đánh giá bị ẩn không hiện ở trang sân và không
/// tính vào điểm trung bình.
class AdminReviewsTab extends StatelessWidget {
  const AdminReviewsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageReviewsCubit, ManageReviewsState>(
      listenWhen: (a, b) => b.message != null,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.message!))),
      builder: (context, state) {
        final cubit = context.read<ManageReviewsCubit>();
        if (state.loading) {
          return SkeletonList(itemBuilder: () => const SkeletonListCard(), spacing: 12);
        }
        if (state.error != null) return ErrorState(message: state.error!, onRetry: cubit.load);
        if (state.reviews.isEmpty) {
          return const EmptyState(message: 'Chưa có đánh giá nào', icon: Icons.rate_review_outlined);
        }
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: state.reviews.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final review = state.reviews[i];
              return _ReviewRow(
                review: review,
                courtName: state.courtNames[review.courtId] ?? 'Sân đã xóa',
                busy: state.busyId == review.id,
                onToggle: () => cubit.toggleHidden(review),
              );
            },
          ),
        );
      },
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final ReviewEntity review;
  final String courtName;
  final bool busy;
  final VoidCallback onToggle;

  const _ReviewRow({
    required this.review,
    required this.courtName,
    required this.busy,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: review.isHidden ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${review.userName} · ${courtLabel(courtName)}',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (var s = 0; s < 5; s++)
                  Icon(
                    s < review.rating ? Icons.star : Icons.star_border,
                    size: 14,
                    color: AppColors.ratingStarFg(context),
                  ),
              ],
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(review.comment, style: theme.textTheme.bodyMedium),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onToggle,
                icon: Icon(review.isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                label: Text(review.isHidden ? 'Hiện lại' : 'Ẩn đánh giá'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
