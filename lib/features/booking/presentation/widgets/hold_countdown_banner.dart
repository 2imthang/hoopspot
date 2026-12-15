import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Đếm ngược thời gian giữ chỗ (10 phút) ở màn Xác nhận điều khoản — người
/// dùng thấy rõ còn bao lâu trước khi ca tự nhả. Hết giờ thì gọi [onExpired]
/// để màn cha khóa nút thanh toán.
class HoldCountdownBanner extends StatefulWidget {
  final DateTime deadline;
  final VoidCallback onExpired;

  const HoldCountdownBanner({super.key, required this.deadline, required this.onExpired});

  @override
  State<HoldCountdownBanner> createState() => _HoldCountdownBannerState();
}

class _HoldCountdownBannerState extends State<HoldCountdownBanner> {
  Timer? _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final remaining = widget.deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _timer?.cancel();
      setState(() => _remaining = Duration.zero);
      widget.onExpired();
      return;
    }
    setState(() => _remaining = remaining);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expired = _remaining == Duration.zero;
    final minutes = _remaining.inMinutes.toString().padLeft(2, '0');
    final seconds = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    final color = expired ? theme.colorScheme.error : AppColors.warningFg(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(expired ? Icons.timer_off_outlined : Icons.timer_outlined, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              expired
                  ? 'Đã hết thời gian giữ chỗ, vui lòng đặt lại.'
                  : 'Đang giữ chỗ cho bạn: còn $minutes:$seconds để thanh toán',
              style: theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
