import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/search_cubit.dart';

const _sortLabels = {
  SearchSort.newest: 'Mới nhất',
  SearchSort.priceAsc: 'Giá thấp → cao',
  SearchSort.priceDesc: 'Giá cao → thấp',
  SearchSort.distance: 'Gần nhất',
  SearchSort.rating: 'Đánh giá cao',
};

const _typeLabels = {
  CourtTypeFilter.all: 'Tất cả',
  CourtTypeFilter.indoor: 'Trong nhà',
  CourtTypeFilter.outdoor: 'Ngoài trời',
};

/// Dòng trên danh sách kết quả: số kết quả, lọc loại sân, chọn thứ tự.
class SearchSortBar extends StatelessWidget {
  final int resultCount;
  final SearchState state;

  const SearchSortBar({super.key, required this.resultCount, required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SearchCubit>();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<CourtTypeFilter>(
            showSelectedIcon: false,
            segments: [
              for (final type in CourtTypeFilter.values)
                ButtonSegment(value: type, label: Text(_typeLabels[type]!)),
            ],
            selected: {state.courtType},
            onSelectionChanged: (s) => cubit.setCourtType(s.first),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('$resultCount kết quả', style: theme.textTheme.titleMedium)),
              PopupMenuButton<SearchSort>(
                initialValue: state.sort,
                onSelected: cubit.setSort,
                itemBuilder: (_) => [
                  for (final sort in SearchSort.values)
                    PopupMenuItem(
                      value: sort,
                      enabled: sort != SearchSort.distance || state.position != null,
                      child: Text(
                        sort == SearchSort.distance && state.position == null
                            ? '${_sortLabels[sort]} (cần bật GPS)'
                            : _sortLabels[sort]!,
                      ),
                    ),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.sort, size: 18),
                    const SizedBox(width: 4),
                    Text(_sortLabels[state.sort]!, style: theme.textTheme.labelLarge),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
