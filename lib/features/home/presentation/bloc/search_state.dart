part of 'search_cubit.dart';

/// Which filter panel (if any) is expanded below the chip row.
enum SearchFilterPanel { none, price, distance, amenities }

/// Thứ tự kết quả. `distance` chỉ có tác dụng khi đã có GPS.
enum SearchSort { newest, priceAsc, priceDesc, distance, rating }

/// Lọc loại sân: tất cả / trong nhà / ngoài trời.
enum CourtTypeFilter { all, indoor, outdoor }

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
  final SearchSort sort;
  final CourtTypeFilter courtType;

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
    this.sort = SearchSort.newest,
    this.courtType = CourtTypeFilter.all,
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

  /// Lọc theo từ khóa, khoảng giá, tiện ích, loại sân, bán kính (khi đã có
  /// GPS) rồi sắp xếp theo [sort].
  List<CourtEntity> get filteredCourts => _sorted(_filtered());

  List<CourtEntity> _sorted(List<CourtEntity> courts) {
    final pos = position;
    double distanceOf(CourtEntity c) => pos == null
        ? 0
        : UserPosition.distanceKm(pos, (latitude: c.latitude, longitude: c.longitude));
    switch (sort) {
      case SearchSort.newest:
        break; // giữ thứ tự Firestore trả về (mới tạo trước)
      case SearchSort.priceAsc:
        courts.sort((a, b) => a.pricePerSlot.compareTo(b.pricePerSlot));
      case SearchSort.priceDesc:
        courts.sort((a, b) => b.pricePerSlot.compareTo(a.pricePerSlot));
      case SearchSort.distance:
        if (pos != null) courts.sort((a, b) => distanceOf(a).compareTo(distanceOf(b)));
      case SearchSort.rating:
        courts.sort((a, b) {
          final byScore = b.ratingAverage.compareTo(a.ratingAverage);
          return byScore != 0 ? byScore : b.ratingCount.compareTo(a.ratingCount);
        });
    }
    return courts;
  }

  List<CourtEntity> _filtered() {
    final q = query.trim().toLowerCase();
    return allCourts.where((court) {
      final matchesType = switch (courtType) {
        CourtTypeFilter.all => true,
        CourtTypeFilter.indoor => !court.isOutdoor,
        CourtTypeFilter.outdoor => court.isOutdoor,
      };
      if (!matchesType) return false;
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
    SearchSort? sort,
    CourtTypeFilter? courtType,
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
      sort: sort ?? this.sort,
      courtType: courtType ?? this.courtType,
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
    sort,
    courtType,
  ];
}
