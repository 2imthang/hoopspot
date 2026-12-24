import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/constants/payment_worker_constants.dart';
import '../bloc/payment_cubit.dart';

/// Trang thanh toán VNPay hiện ngay trong app.
///
/// Một số máy có "Android System WebView" không bắt tay SSL được với trang
/// VNPay (từng gặp ERR_CERT_AUTHORITY_INVALID với sandbox cũ) — khi đó KHÔNG
/// bỏ qua lỗi chứng chỉ (không an toàn), mà chuyển sang trình duyệt ngoài
/// bằng [PaymentCubit.fallbackToBrowser].
class PaymentWebView extends StatefulWidget {
  final String paymentUrl;
  final List<String> bookingIds;

  const PaymentWebView({
    super.key,
    required this.paymentUrl,
    required this.bookingIds,
  });

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController _controller;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    context.read<PaymentCubit>().watchInApp(widget.bookingIds);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageFinished: _onPageFinished,
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) _fallback();
          },
          onSslAuthError: (error) {
            error.cancel();
            _fallback();
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.paymentUrl));
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    // Nút "Mở lại app HoopSpot" trên trang kết quả là link `intent://` —
    // WebView không mở được, mà user cũng đang ở trong app rồi.
    final scheme = Uri.tryParse(request.url)?.scheme ?? '';
    if (scheme != 'http' && scheme != 'https') {
      context.read<PaymentCubit>().onReturnUrlReached();
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  void _onPageFinished(String url) {
    // Để trang kết quả tải xong rồi mới chuyển màn: Worker ghi nhận kết quả
    // thất bại ngay trong request này (xem `handlers/vnpay-return.ts`).
    if (url.startsWith(PaymentWorkerConstants.vnpayReturnUrl)) {
      context.read<PaymentCubit>().onReturnUrlReached();
    }
  }

  void _fallback() {
    if (mounted) context.read<PaymentCubit>().fallbackToBrowser();
  }

  /// Lỡ bấm Back khi đang nhập thẻ thì hỏi lại trước khi bỏ trang thanh toán.
  Future<void> _confirmLeave() async {
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rời trang thanh toán?'),
        content: const Text(
          'Lượt đặt chưa được thanh toán sẽ tự hủy khi hết 10 phút giữ chỗ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tiếp tục thanh toán'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Rời đi'),
          ),
        ],
      ),
    );
    if (leave == true) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Column(
        children: [
          if (_progress < 100) LinearProgressIndicator(value: _progress / 100),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
