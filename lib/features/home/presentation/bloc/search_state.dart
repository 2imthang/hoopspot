part of 'search_cubit.dart';

/// Which filter panel (if any) is expanded below the chip row.
enum SearchFilterPanel { none, price, distance, amenities }

class SearchState extends Equatable {
  final bool loading;
  final String? errorMessage;
  final List<CourtEntity> allCourts;
  final String query;
  final RangeValues priceRange;
  final double minPrice;
  final double maxPrice;
  final List<String> availableAmenities;
  final Set<String> selectedAmenities;
  final SearchFilterPanel activePanel;

  /// GPS gần nhất (`null` = chưa có) và bán kính lọc (`null` = không lọc).
  final LatLngPoint? position;
  final double? maxDistanceKm;

  const SearchState({
    required this.loading,
    required this.errorMessage,
    required this.allCourts,
    required this.query,
    required this.priceRange,
    required this.minPrice,
    required this.maxPrice,
    required this.availableAmenities,
    required this.selectedAmenities,
    required this.activePanel,
    this.position,
    this.maxDistanceKm,
  });

  factory SearchState.initial(String query) => SearchState(
    loading: true,
    errorMessage: null,
    allCourts: const [],
    query: query,
    priceRange: const RangeValues(0, 0),
    minPrice: 0,
    maxPrice: 0,
    availableAmenities: const [],
    selectedAmenities: const {},
    activePanel: SearchFilterPanel.none,
  );

  /// Lọc theo từ khóa, khoảng giá, tiện ích và bán kính (khi đã có GPS).
  List<CourtEntity> get filteredCourts {
    final q = query.trim().toLowerCase();
    return allCourts.where((court) {
      final matchesQuery =
          q.isEmpty ||
          court.name.toLowerCase().contains(q) ||
          court.address.toLowerCase().contains(q);
      final matchesPrice =
          court.pricePerSlot >= priceRange.start &&
          court.pricePerSlot <= priceRange.end;
      final matchesAmenities =
          selectedAmenities.isEmpty ||
          selectedAmenities.every(court.amenities.contains);
      final pos = position;
      final limit = maxDistanceKm;
      final matchesDistance =
          pos == null ||
          limit == null ||
          UserPosition.distanceKm(pos, (latitude: court.latitude, longitude: court.longitude)) <= limit;
      return matchesQuery && matchesPrice && matchesAmenities && matchesDistance;
    }).toList();
  }

  SearchState copyWith({
    bool? loading,
    String? errorMessage,
    String? query,
    RangeValues? priceRange,
    Set<String>? selectedAmenities,
    SearchFilterPanel? activePanel,
    LatLngPoint? position,
    double? maxDistanceKm,
    bool clearMaxDistance = false,
  }) {
    return SearchState(
      loading: loading ?? this.loading,
      errorMessage: errorMessage ?? this.errorMessage,
      allCourts: allCourts,
      query: query ?? this.query,
      priceRange: priceRange ?? this.priceRange,
      minPrice: minPrice,
      maxPrice: maxPrice,
      availableAmenities: availableAmenities,
      selectedAmenities: selectedAmenities ?? this.selectedAmenities,
      activePanel: activePanel ?? this.activePanel,
      position: position ?? this.position,
      maxDistanceKm: clearMaxDistance ? null : (maxDistanceKm ?? this.maxDistanceKm),
    );
  }

  @override
  List<Object?> get props => [
    loading,
    errorMessage,
    allCourts,
    query,
    priceRange,
    minPrice,
    maxPrice,
    availableAmenities,
    selectedAmenities,
    activePanel,
    position,
    maxDistanceKm,
  ];
}
