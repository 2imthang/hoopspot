import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/user_position.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../favorite/presentation/widgets/favorite_button.dart';

/// Reused by Home and Search & Filter to render one court in the list.
/// Khoảng cách tính từ [UserPosition] (GPS gần nhất) tới tọa độ sân — chưa
/// có GPS thì chỉ hiện giá, không hiện "-- km" giả.
class CourtCard extends StatelessWidget {
  final CourtEntity court;
  final VoidCallback? onTap;

  const CourtCard({super.key, required this.court, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _CourtImage(court: court),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: FavoriteButton(courtId: court.id),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    court.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    court.address,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ValueListenableBuilder<LatLngPoint?>(
                          valueListenable: sl<UserPosition>(),
                          builder: (context, _, _) {
                            final km = sl<UserPosition>().distanceKmTo(
                              court.latitude,
                              court.longitude,
                            );
                            final distance = km == null ? '' : '${UserPosition.format(km)} · ';
                            return Text(
                              '$distance${formatVnd(court.pricePerSlot)}/ca',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          },
                        ),
                      ),
                      if (court.ratingCount > 0) ...[
                        Icon(Icons.star, size: 16, color: AppColors.ratingStarFg(context)),
                        const SizedBox(width: 2),
                        Text(
                          '${court.ratingAverage.toStringAsFixed(1)} (${court.ratingCount})',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      if (court.isOutdoor) ...[
                        const SizedBox(width: 8),
                        _OutdoorChip(),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourtImage extends StatelessWidget {
  final CourtEntity court;

  const _CourtImage({required this.court});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (court.imageUrls.isEmpty) {
      return _placeholder(theme, Icons.image_outlined);
    }
    return Image.network(
      court.imageUrls.first,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _placeholder(theme, Icons.broken_image_outlined),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _placeholder(theme, null);
      },
    );
  }

  Widget _placeholder(ThemeData theme, IconData? icon) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: icon == null
          ? null
          : Icon(icon, size: 40, color: theme.colorScheme.onSurfaceVariant),
    );
  }
}

class _OutdoorChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Ngoài trời',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
