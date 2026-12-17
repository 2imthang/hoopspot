import 'package:flutter/material.dart';

/// Khớp mockup `docs/screens/dialog reject.png`. Trả về lý do (String) nếu
/// Admin bấm "Gửi từ chối", null nếu bấm Hủy/đóng ngoài dialog. Nút "Gửi từ
/// chối" chỉ bật khi có nội dung — bắt buộc nhập lý do theo spec 4.12.
///
/// Dùng lại cho "Lý do khóa tài khoản" bằng cách truyền chữ khác vào.
Future<String?> showRejectReasonDialog(
  BuildContext context, {
  String title = 'Lý do từ chối',
  String hint = 'Bắt buộc nhập lý do để Chủ sân biết cách khắc phục.',
  String placeholder = 'Nhập lý do từ chối...',
  String confirmLabel = 'Gửi từ chối',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _RejectReasonDialog(
      title: title,
      hint: hint,
      placeholder: placeholder,
      confirmLabel: confirmLabel,
    ),
  );
}

class _RejectReasonDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String placeholder;
  final String confirmLabel;

  const _RejectReasonDialog({
    required this.title,
    required this.hint,
    required this.placeholder,
    required this.confirmLabel,
  });

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.hint,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 3,
            autofocus: true,
            decoration: InputDecoration(
              hintText: widget.placeholder,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _hasText
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
