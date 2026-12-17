import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../booking/presentation/pages/terms_confirmation_page.dart';
import '../bloc/chat_cubit.dart';
import '../widgets/chat_bubbles.dart';

/// Trợ lý ảo (Google Gemini API + Function Calling) — chat văn bản, không
/// có giọng nói (đúng phạm vi đề cương: "ngôn ngữ tự nhiên" ở đây là chữ,
/// minh chứng kết quả trong báo cáo cũng là ảnh chụp màn hình hội thoại).
class AssistantChatPage extends StatelessWidget {
  const AssistantChatPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ChatCubit>(param1: FirebaseAuth.instance.currentUser!.uid),
      child: const _ChatView(),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView();

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    context.read<ChatCubit>().sendMessage(text);
    _controller.clear();
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trợ lý ảo HoopSpot'),
      ),
      body: SafeArea(
        child: BlocConsumer<ChatCubit, ChatState>(
          listenWhen: (prev, curr) => curr.bookingEvent != prev.bookingEvent,
          listener: (context, state) {
            final event = state.bookingEvent;
            if (event == null) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TermsConfirmationPage(
                  court: event.court,
                  date: event.date,
                  timeSlots: event.timeSlots,
                  bookingIds: event.bookingIds,
                  userId: event.userId,
                ),
              ),
            );
          },
          builder: (context, state) {
            _scrollToBottom();
            return Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: state.messages.length,
                    itemBuilder: (context, index) => ChatMessageBubble(
                      message: state.messages[index],
                      confirming: state.confirmingIndex == index,
                      isLastError: index == state.messages.length - 1,
                      onConfirm: () => context.read<ChatCubit>().confirmBooking(index),
                      onCancel: () => context.read<ChatCubit>().cancelBooking(index),
                      onRetry: () => context.read<ChatCubit>().retryLast(),
                    ),
                  ),
                ),
                if (state.sending)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Trợ lý đang tra cứu dữ liệu…'),
                  ),
                if (state.messages.length == 1 && !state.sending)
                  _SuggestionChips(onTap: (text) {
                    context.read<ChatCubit>().sendMessage(text);
                    _scrollToBottom();
                  }),
                _buildInputBar(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildInputBar(BuildContext context, ChatState state) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: !state.sending,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Hỏi mình tìm sân bóng rổ...',
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: state.sending ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gợi ý câu hỏi mẫu khi mới mở trợ lý, giúp người dùng biết hỏi gì.
class _SuggestionChips extends StatelessWidget {
  final ValueChanged<String> onTap;

  const _SuggestionChips({required this.onTap});

  static const _samples = [
    'Tìm sân gần tôi dưới 200k',
    'Sân trong nhà có bãi đỗ xe',
    'So sánh các sân được đánh giá cao',
    'Lịch đặt sân sắp tới của tôi',
    'Chính sách hủy sân thế nào?',
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final text in _samples)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(label: Text(text), onPressed: () => onTap(text)),
            ),
        ],
      ),
    );
  }
}
