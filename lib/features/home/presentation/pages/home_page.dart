import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/layout_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/user_position.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../admin/presentation/pages/owner_approval_page.dart';
import '../../../assistant/presentation/pages/assistant_chat_page.dart';
import '../../../admin/presentation/pages/transactions_page.dart';
import '../../../admin/presentation/pages/user_court_management_page.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/domain/usecases/sign_out_usecase.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../auth/presentation/pages/profile_page.dart';
import '../../../booking/presentation/pages/booking_history_page.dart';
import '../../../booking/presentation/pages/owner_bookings_page.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../court/presentation/pages/court_detail_page.dart';
import '../../../court/presentation/pages/owner_courts_page.dart';
import '../../../favorite/presentation/bloc/favorite_cubit.dart';
import '../../../favorite/presentation/pages/favorites_page.dart';
import '../../../notification/presentation/pages/notifications_page.dart';
import '../../../notification/services/booking_reminder_scheduler.dart';
import '../bloc/home_cubit.dart';
import '../widgets/court_card.dart';
import 'search_page.dart';

class HomePage extends StatelessWidget {
  final UserEntity user;

  const HomePage({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<HomeCubit>()..loadCourts(),
      child: _HomeView(user: user),
    );
  }
}

class _HomeView extends StatefulWidget {
  final UserEntity user;

  const _HomeView({required this.user});

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  int _selectedIndex = 0;

  // Hiện trong lúc chờ GPS; lỗi/từ chối quyền thì đổi sang câu báo rõ ràng
  // thay vì 1 địa chỉ mặc định không đúng với người dùng.
  String _locationLabel = 'Đang xác định vị trí…';

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    final result = await sl<LocationService>().getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _locationLabel = result.fold(
        (_) => 'Chưa rõ vị trí',
        (location) => location.label,
      );
    });
  }

  /// Owner thấy thêm tab "Sân của tôi" — vẫn dùng chung `HomePage`, không
  /// tách app/dashboard riêng, đúng tinh thần đặc tả chức năng
  /// ("Owner: tất cả quyền User + CRUD sân...").
  bool get _isOwner => widget.user.role == UserRole.owner;

  /// Admin KHÔNG "giữ tất cả quyền User" như Owner — spec liệt kê hẳn một
  /// bộ tính năng riêng (duyệt Owner, khóa/mở, xem giao dịch) và Admin
  /// không bao giờ đặt sân. Vì vậy thanh tab của Admin thay hẳn bằng tab
  /// admin-only, không cộng dồn vào tab User như cách làm với Owner (đã hỏi
  /// người dùng ở TASK-033, chọn phương án này để tránh tràn tab như từng
  /// gặp ở TASK-032 và vì không hợp lý khi Admin thấy Trang chủ/Yêu
  /// thích/Lịch sử).
  bool get _isAdmin => widget.user.role == UserRole.admin;

  List<String> get _tabs {
    if (_isAdmin) {
      return ['Duyệt Chủ sân', 'Quản lý', 'Giao dịch', 'Cá nhân'];
    }
    return [
      'Trang chủ',
      if (_isOwner) 'Sân của tôi',
      // Nhãn tab rút gọn để 7 tab vẫn vừa 1 dòng trên NavigationBar — trang
      // đích (OwnerBookingsPage) vẫn hiện tiêu đề đầy đủ "Đặt sân của
      // khách" đúng mockup.
      if (_isOwner) 'Booking',
      'Yêu thích',
      'Lịch sử',
      'Thông báo',
      'Cá nhân',
    ];
  }

  List<IconData> get _tabIcons {
    if (_isAdmin) {
      return [
        Icons.fact_check_outlined,
        Icons.manage_accounts_outlined,
        Icons.receipt_long_outlined,
        Icons.person_outline_rounded,
      ];
    }
    return [
      Icons.home_rounded,
      if (_isOwner) Icons.stadium_outlined,
      if (_isOwner) Icons.event_note_outlined,
      Icons.favorite_border_rounded,
      Icons.calendar_month_outlined,
      Icons.notifications_none_rounded,
      Icons.person_outline_rounded,
    ];
  }

  void _openSearch(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SearchPage()));
  }

  void _openCourtDetail(BuildContext context, String courtId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CourtDetailPage(courtId: courtId)),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    await sl<SignOutUseCase>()(const NoParams());
    // Không xóa để lẫn dữ liệu yêu thích nếu 1 phiên app đăng nhập tài
    // khoản khác sau đó.
    await sl<FavoriteCubit>().setUser(null);
    sl<BookingReminderScheduler>().stop();
    if (!context.mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(child: _buildBody(context)),
      // Admin không bao giờ đặt sân (per spec) nên không cần Trợ lý ảo tìm
      // sân — chỉ hiện FAB cho User/Owner. Dùng FAB thay vì thêm 1 tab nữa
      // để tránh lặp lại đúng lỗi nhãn-tab-xuống-2-dòng đã gặp và sửa ở
      // Owner (7 tab đã là nhiều nhất, thêm tab thứ 8 sẽ tràn lại).
      floatingActionButton: _isAdmin
          ? null
          : FloatingActionButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AssistantChatPage()),
              ),
              tooltip: 'Trợ lý ảo',
              child: const Icon(Icons.smart_toy_outlined),
            ),
      // Owner có 7 tab (nhiều nhất trong app) — cỡ chữ nhãn mặc định của
      // NavigationBar khiến 1-2 nhãn dài ("Sân của tôi", "Thông báo") tự
      // xuống 2 dòng trong khi các nhãn khác vẫn 1 dòng, làm icon lệch cao
      // thấp không đều. Giảm nhẹ cỡ chữ (chỉ riêng NavigationBar này) để
      // toàn bộ nhãn luôn vừa 1 dòng, giữ nguyên logic màu/độ đậm theo
      // trạng thái chọn mặc định của Material 3.
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          navigationBarTheme: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              );
            }),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: [
            for (var i = 0; i < _tabs.length; i++)
              NavigationDestination(icon: Icon(_tabIcons[i]), label: _tabs[i]),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final label = _tabs[_selectedIndex];
    switch (label) {
      case 'Trang chủ':
        return _buildHomeBody(context);
      case 'Sân của tôi':
        return const OwnerCourtsPage();
      case 'Booking':
        return OwnerBookingsPage(ownerId: widget.user.uid);
      case 'Duyệt Chủ sân':
        return const OwnerApprovalPage();
      case 'Quản lý':
        return const UserCourtManagementPage();
      case 'Giao dịch':
        return const TransactionsPage();
      case 'Yêu thích':
        return const FavoritesPage();
      case 'Lịch sử':
        return BookingHistoryPage(userId: widget.user.uid);
      case 'Thông báo':
        return const NotificationsPage();
      case 'Cá nhân':
        return ProfilePage(
          user: widget.user,
          onSignOut: () => _signOut(context),
        );
      default:
        return _buildComingSoonTab(context, label);
    }
  }

  Widget _buildComingSoonTab(BuildContext context, String label) {
    return Center(
      child: Text(
        '$label sắp ra mắt',
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => context.read<HomeCubit>().loadCourts(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, LayoutConstants.fabClearance),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLocationRow(context),
            const SizedBox(height: 16),
            _buildSearchRow(context),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sân gần bạn',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () => _openSearch(context),
                  child: const Text('Xem tất cả'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildCourtsList(),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationRow(BuildContext context) {
    final theme = Theme.of(context);
    final initials = _initialsOf(widget.user.displayName);
    return Row(
      children: [
        Expanded(
          // Bấm để đọc lại GPS (VD vừa bật định vị / vừa di chuyển).
          child: InkWell(
            onTap: () {
              setState(() => _locationLabel = 'Đang xác định vị trí…');
              _loadLocation();
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VỊ TRÍ HIỆN TẠI',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _locationLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.my_location,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        CircleAvatar(
          backgroundColor: theme.colorScheme.primary,
          child: Text(
            initials,
            style: TextStyle(color: theme.colorScheme.onPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchRow(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => _openSearch(context),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Text(
                    'Tìm sân bóng rổ...',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: () => _openSearch(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.tune, color: theme.colorScheme.onPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildCourtsList() {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        if (state is HomeLoading) {
          return SizedBox(
            height: 600,
            child: SkeletonList(itemBuilder: () => const SkeletonCourtCard()),
          );
        }
        if (state is HomeError) {
          return SizedBox(
            height: 300,
            child: ErrorState(
              message: state.message,
              onRetry: () => context.read<HomeCubit>().loadCourts(),
            ),
          );
        }
        if (state is HomeEmpty) {
          return const SizedBox(
            height: 300,
            child: EmptyState(
              message: 'Chưa có sân nào, quay lại sau nhé',
              icon: Icons.sports_basketball_outlined,
            ),
          );
        }
        final courts = (state as HomeLoaded).courts;
        // "Sân gần bạn": có GPS thì xếp sân gần nhất lên đầu.
        return ValueListenableBuilder<LatLngPoint?>(
          valueListenable: sl<UserPosition>(),
          builder: (context, position, _) {
            final sorted = [...courts];
            if (position != null) {
              double d(CourtEntity c) => UserPosition.distanceKm(position, (
                latitude: c.latitude,
                longitude: c.longitude,
              ));
              sorted.sort((a, b) => d(a).compareTo(d(b)));
            }
            return Column(
              children: sorted
                  .map(
                    (court) => CourtCard(
                      court: court,
                      onTap: () => _openCourtDetail(context, court.id),
                    ),
                  )
                  .toList(),
            );
          },
        );
      },
    );
  }

  String _initialsOf(String displayName) {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}
