import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../booking/presentation/pages/terms_confirmation_page.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/pending_booking_entity.dart';
import '../bloc/chat_cubit.dart';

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
                    itemBuilder: (context, index) => _MessageBubble(
                      message: state.messages[index],
                      confirming: state.confirmingIndex == index,
                      onConfirm: () => context.read<ChatCubit>().confirmBooking(index),
                      onCancel: () => context.read<ChatCubit>().cancelBooking(index),
                    ),
                  ),
                ),
                if (state.sending)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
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

/// Gemini trả lời kèm markdown `**in đậm**` — chat bubble là text thuần,
/// không cần cả package markdown chỉ để in đậm 1 kiểu, nên tự tách bằng
/// regex đơn giản thay vì thêm dependency.
List<TextSpan> _parseBoldMarkdown(String text, TextStyle baseStyle) {
  final boldPattern = RegExp(r'\*\*(.+?)\*\*');
  final spans = <TextSpan>[];
  var lastEnd = 0;
  for (final match in boldPattern.allMatches(text)) {
    if (match.start > lastEnd) {
      spans.add(TextSpan(text: text.substring(lastEnd, match.start), style: baseStyle));
    }
    spans.add(
      TextSpan(text: match.group(1), style: baseStyle.copyWith(fontWeight: FontWeight.bold)),
    );
    lastEnd = match.end;
  }
  if (lastEnd < text.length) {
    spans.add(TextSpan(text: text.substring(lastEnd), style: baseStyle));
  }
  return spans;
}

class _MessageBubble extends StatelessWidget {
  final ChatMessageEntity message;
  final bool confirming;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _MessageBubble({
    required this.message,
    required this.confirming,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == ChatRole.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
            decoration: BoxDecoration(
              color: isUser ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: RichText(
              text: TextSpan(
                children: _parseBoldMarkdown(
                  message.text,
                  TextStyle(
                    color: isUser ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          if (message.pendingBooking != null && !message.pendingBookingResolved)
            _PendingBookingCard(
              booking: message.pendingBooking!,
              confirming: confirming,
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

class _PendingBookingCard extends StatelessWidget {
  final PendingBookingEntity booking;
  final bool confirming;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _PendingBookingCard({
    required this.booking,
    required this.confirming,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      padding: const EdgeInsets.all(14),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(booking.courtName, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${booking.date} · ${booking.timeSlot}'),
          Text(formatVnd(booking.pricePerSlot)),
          const SizedBox(height: 8),
          if (confirming)
            const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: onCancel, child: const Text('Huỷ')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(onPressed: onConfirm, child: const Text('Xác nhận đặt')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
