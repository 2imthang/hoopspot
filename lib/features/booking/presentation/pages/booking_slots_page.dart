import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../bloc/booking_slots_cubit.dart';
import '../widgets/date_strip.dart';
import '../widgets/slot_grid.dart';
import 'terms_confirmation_page.dart';

/// TASK-018 — chọn ngày + 1 hoặc nhiều "ca" (2 tiếng/ca) rồi giữ slot 10
/// phút qua [BookingSlotsCubit.confirmBooking]. Giữ slot thành công thì
/// chuyển sang màn Xác nhận điều khoản (TASK-024) trước khi vào Thanh toán.
class BookingSlotsPage extends StatelessWidget {
  final CourtEntity court;

  const BookingSlotsPage({super.key, required this.court});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = sl<BookingSlotsCubit>(param1: court);
        return cubit..selectDate(cubit.firstBookableDate());
      },
      child: _BookingSlotsView(court: court),
    );
  }
}

class _BookingSlotsView extends StatelessWidget {
  final CourtEntity court;

  const _BookingSlotsView({required this.court});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(court.name, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        top: false,
        child: BlocConsumer<BookingSlotsCubit, BookingSlotsState>(
          listener: (context, state) {
            if (state is! BookingSlotsLoaded) return;
            if (state.message != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message!)));
            }
            if (state.success) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => TermsConfirmationPage(
                    court: court,
                    date: state.date,
                    timeSlots: state.confirmedTimeSlots,
                    bookingIds: state.createdBookingIds,
                    userId: FirebaseAuth.instance.currentUser!.uid,
                  ),
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is BookingSlotsError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(state.message, textAlign: TextAlign.center),
                ),
              );
            }
            final loaded = state is BookingSlotsLoaded ? state : null;
            return Column(
              children: [
                DateStrip(
                  selectedDate: loaded?.date,
                  onDateSelected: (date) =>
                      context.read<BookingSlotsCubit>().selectDate(date),
                ),
                const Divider(height: 1),
                Expanded(
                  child: loaded == null
                      ? const Center(child: CircularProgressIndicator())
                      : SlotGrid(state: loaded),
                ),
                _BottomBar(
                  pricePerSlot: court.pricePerSlot,
                  selectedCount: loaded?.selectedSlots.length ?? 0,
                  submitting: loaded?.submitting ?? false,
                  onConfirm: loaded == null || loaded.selectedSlots.isEmpty
                      ? null
                      : () =>
                            context.read<BookingSlotsCubit>().confirmBooking(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int pricePerSlot;
  final int selectedCount;
  final bool submitting;
  final VoidCallback? onConfirm;

  const _BottomBar({
    required this.pricePerSlot,
    required this.selectedCount,
    required this.submitting,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tổng ($selectedCount ca)',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    formatVnd(pricePerSlot * selectedCount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: submitting ? null : onConfirm,
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Đặt sân'),
            ),
          ],
        ),
      ),
    );
  }
}
