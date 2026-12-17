import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../bloc/booking_slots_cubit.dart';

/// Cách 1 ô ca được hiển thị — tách rõ các trạng thái theo góp ý: còn
/// trống, đang chọn, đang có người giữ chỗ (chưa thanh toán xong, có thể
/// trống lại sau tối đa 10 phút), đã đặt, Chủ sân khoá, đã qua giờ.
enum SlotLook { available, selected, held, booked, blocked, past }

SlotLook slotLookOf(BookingSlotsLoaded state, String slot, bool isPast) {
  if (state.selectedSlots.contains(slot)) return SlotLook.selected;
  switch (state.takenSlots[slot]) {
    case SlotLockStatus.pendingPayment:
      return SlotLook.held;
    case SlotLockStatus.confirmed:
      return SlotLook.booked;
    case SlotLockStatus.blocked:
      return SlotLook.blocked;
    case SlotLockStatus.cancelled:
    case null:
      return isPast ? SlotLook.past : SlotLook.available;
  }
}

class _LookStyle {
  final Color background;
  final Color foreground;
  final Color? border;
  final bool strike;
  final String? caption;

  const _LookStyle(this.background, this.foreground, {this.border, this.strike = false, this.caption});
}

_LookStyle _styleOf(SlotLook look, ColorScheme scheme) {
  final muted = scheme.surfaceContainerHighest.withValues(alpha: 0.5);
  final mutedText = scheme.onSurfaceVariant.withValues(alpha: 0.6);
  switch (look) {
    case SlotLook.available:
      return _LookStyle(scheme.surfaceContainerHighest, scheme.onSurface);
    case SlotLook.selected:
      return _LookStyle(scheme.primary, scheme.onPrimary);
    case SlotLook.held:
      return _LookStyle(scheme.tertiaryContainer, scheme.onTertiaryContainer, caption: 'Đang giữ');
    case SlotLook.booked:
      return _LookStyle(muted, mutedText, strike: true, caption: 'Đã đặt');
    case SlotLook.blocked:
      return _LookStyle(scheme.surface, mutedText, border: scheme.outline, caption: 'Tạm khóa');
    case SlotLook.past:
      return _LookStyle(muted, mutedText, caption: 'Đã qua');
  }
}

class SlotGrid extends StatelessWidget {
  final BookingSlotsLoaded state;

  const SlotGrid({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (state.allSlots.isEmpty) {
      return Center(child: Text(state.closedNote ?? 'Sân không mở cửa vào ngày này'));
    }
    final cubit = context.read<BookingSlotsCubit>();
    final looks = {
      for (final slot in state.allSlots) slot: slotLookOf(state, slot, cubit.isPastSlot(state.date, slot)),
    };
    final noneFree = looks.values.every((l) => l != SlotLook.available && l != SlotLook.selected);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Legend(),
          const SizedBox(height: 16),
          if (noneFree) ...[
            Text(
              'Ngày này đã hết ca trống, vui lòng chọn ngày khác.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final slot in state.allSlots)
                _SlotChip(
                  label: slot,
                  look: looks[slot]!,
                  onTap: state.submitting || !(looks[slot] == SlotLook.available || looks[slot] == SlotLook.selected)
                      ? null
                      : () => cubit.toggleSlot(slot),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Chú thích màu cho từng trạng thái ô ca.
class _Legend extends StatelessWidget {
  const _Legend();

  static const _items = [
    (SlotLook.available, 'Còn trống'),
    (SlotLook.selected, 'Đang chọn'),
    (SlotLook.held, 'Đang có người giữ chỗ'),
    (SlotLook.booked, 'Đã đặt'),
    (SlotLook.blocked, 'Chủ sân khóa'),
    (SlotLook.past, 'Đã qua giờ'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final (look, label) in _items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: _styleOf(look, theme.colorScheme).background,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: _styleOf(look, theme.colorScheme).border ?? theme.colorScheme.outlineVariant),
                ),
              ),
              const SizedBox(width: 6),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
      ],
    );
  }
}

class _SlotChip extends StatelessWidget {
  final String label;
  final SlotLook look;
  final VoidCallback? onTap;

  const _SlotChip({required this.label, required this.look, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _styleOf(look, theme.colorScheme);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: style.background,
          borderRadius: BorderRadius.circular(10),
          border: style.border == null ? null : Border.all(color: style.border!),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: style.foreground,
                fontWeight: look == SlotLook.selected ? FontWeight.bold : FontWeight.normal,
                decoration: style.strike ? TextDecoration.lineThrough : null,
              ),
            ),
            if (style.caption != null)
              Text(style.caption!, style: theme.textTheme.labelSmall?.copyWith(color: style.foreground)),
          ],
        ),
      ),
    );
  }
}
