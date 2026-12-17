import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../../domain/slot_rules.dart';
import '../bloc/owner_slot_block_cubit.dart';
import '../widgets/date_strip.dart';

class OwnerSlotBlockPage extends StatelessWidget {
  final CourtEntity court;

  const OwnerSlotBlockPage({super.key, required this.court});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OwnerSlotBlockCubit>(param1: court)..selectDate(DateTime.now()),
      child: Scaffold(
        appBar: AppBar(title: Text('Khóa khung giờ — ${court.name}')),
        body: BlocConsumer<OwnerSlotBlockCubit, OwnerSlotBlockState>(
          listenWhen: (a, b) => b.message != null && a.message != b.message,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!))),
          builder: (context, state) {
            final cubit = context.read<OwnerSlotBlockCubit>();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DateStrip(selectedDate: state.date, onDateSelected: cubit.selectDate),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Chạm ca trống để khóa (khách sẽ không đặt được), chạm ca đang khóa để mở lại. '
                    'Ca khách đã đặt hoặc đang giữ chỗ chỉ để xem.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Expanded(child: _Body(state: state)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final OwnerSlotBlockState state;

  const _Body({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (state.allSlots.isEmpty) {
      return const Center(child: Text('Sân không mở cửa hoặc nghỉ vào ngày này'));
    }
    final cubit = context.read<OwnerSlotBlockCubit>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final slot in state.allSlots)
          _SlotTile(
            slot: slot,
            status: state.takenSlots[slot],
            past: isPastSlotOn(state.date, slot),
            busy: state.busySlot == slot,
            onTap: () => cubit.toggle(slot),
          ),
      ],
    );
  }
}

class _SlotTile extends StatelessWidget {
  final String slot;
  final SlotLockStatus? status;
  final bool past;
  final bool busy;
  final VoidCallback onTap;

  const _SlotTile({
    required this.slot,
    required this.status,
    required this.past,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, icon, color, actionable) = switch (status) {
      SlotLockStatus.blocked => ('Đang khóa — chạm để mở', Icons.lock_outline, scheme.error, true),
      SlotLockStatus.confirmed => ('Khách đã đặt', Icons.event_available_outlined, scheme.primary, false),
      SlotLockStatus.pendingPayment => ('Khách đang giữ chỗ', Icons.hourglass_top_outlined, scheme.tertiary, false),
      _ => ('Trống — chạm để khóa', Icons.lock_open_outlined, scheme.onSurfaceVariant, true),
    };
    final enabled = actionable && !past;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(slot),
        subtitle: Text(past ? 'Đã qua giờ' : label),
        trailing: busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : null,
        enabled: enabled,
        onTap: enabled ? onTap : null,
      ),
    );
  }
}
