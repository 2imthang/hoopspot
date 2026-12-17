import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show RangeValues;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/user_position.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../court/domain/usecases/get_visible_courts_usecase.dart';

part 'search_state.dart';

class SearchCubit extends Cubit<SearchState> {
  final GetVisibleCourtsUseCase getVisibleCourtsUseCase;
  final UserPosition userPosition;

  Timer? _debounce;

  SearchCubit({required this.getVisibleCourtsUseCase, required this.userPosition})
    : super(SearchState.initial('').copyWith(position: userPosition.value)) {
    userPosition.addListener(_onPositionChanged);
  }

  void _onPositionChanged() => emit(state.copyWith(position: userPosition.value));

  /// `null` = không giới hạn khoảng cách.
  void setMaxDistance(double? km) {
    emit(state.copyWith(maxDistanceKm: km, clearMaxDistance: km == null));
  }

  void setSort(SearchSort sort) => emit(state.copyWith(sort: sort));

  void setCourtType(CourtTypeFilter type) => emit(state.copyWith(courtType: type));

  Future<void> load() async {
    emit(state.copyWith(loading: true));
    final result = await getVisibleCourtsUseCase(const NoParams());
    result.fold(
      (failure) =>
          emit(state.copyWith(loading: false, errorMessage: failure.message)),
      (courts) {
        final prices = courts.map((c) => c.pricePerSlot.toDouble());
        final minPrice = prices.isEmpty
            ? 0.0
            : prices.reduce((a, b) => a < b ? a : b);
        final maxPrice = prices.isEmpty
            ? 500000.0
            : prices.reduce((a, b) => a > b ? a : b);
        final amenities = <String>{};
        for (final court in courts) {
          amenities.addAll(court.amenities);
        }
        emit(
          SearchState(
            loading: false,
            errorMessage: null,
            allCourts: courts,
            query: state.query,
            priceRange: RangeValues(minPrice, maxPrice),
            minPrice: minPrice,
            maxPrice: maxPrice,
            availableAmenities: amenities.toList()..sort(),
            selectedAmenities: const {},
            activePanel: SearchFilterPanel.none,
            position: userPosition.value,
            sort: state.sort,
            courtType: state.courtType,
            maxDistanceKm: state.maxDistanceKm,
          ),
        );
      },
    );
  }

  void updateQuery(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      emit(state.copyWith(query: query));
    });
  }

  /// Sets the query without the debounce delay — used to seed the initial
  /// text carried over from Home's search bar.
  void setQueryImmediate(String query) {
    emit(state.copyWith(query: query));
  }

  void togglePanel(SearchFilterPanel panel) {
    emit(
      state.copyWith(
        activePanel: state.activePanel == panel
            ? SearchFilterPanel.none
            : panel,
      ),
    );
  }

  void updatePriceRange(RangeValues range) {
    emit(state.copyWith(priceRange: range));
  }

  void toggleAmenity(String amenity) {
    final updated = Set<String>.from(state.selectedAmenities);
    if (!updated.remove(amenity)) updated.add(amenity);
    emit(state.copyWith(selectedAmenities: updated));
  }

  @override
  Future<void> close() {
    userPosition.removeListener(_onPositionChanged);
    _debounce?.cancel();
    return super.close();
  }
}
