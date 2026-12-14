import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../chat/conversation_realtime.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

const conversationChannelPrefix = 'private-rental-requests.';
const conversationMessageEvent = 'conversation.message.sent';

class ConversationChatScreen extends StatefulWidget {
  const ConversationChatScreen({
    super.key,
    required this.rentalRequestId,
    required this.user,
    required this.authService,
    required this.realtimeAdapter,
  });

  final String rentalRequestId;
  final AuthenticatedUser user;
  final AuthService authService;
  final ConversationRealtimeAdapter realtimeAdapter;

  @override
  State<ConversationChatScreen> createState() => _ConversationChatScreenState();
}

class _ConversationChatScreenState extends State<ConversationChatScreen> {
  final _messageController = TextEditingController();
  final Map<String, ConversationMessage> _messages = {};

  ConversationRealtimeSubscription? _realtimeSubscription;
  StreamSubscription<Map<String, dynamic>>? _messageSubscription;
  StreamSubscription<RealtimeConnectionStatus>? _statusSubscription;
  RealtimeConnectionStatus _connectionStatus =
      RealtimeConnectionStatus.disconnected;
  bool _isLoading = true;
  bool _isSending = false;
  String? _loadError;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _loadChat();
  }

  @override
  void dispose() {
    _messageController.dispose();
    unawaited(_messageSubscription?.cancel());
    unawaited(_statusSubscription?.cancel());
    unawaited(_realtimeSubscription?.close());
    super.dispose();
  }

  Future<void> _loadChat() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    if (_realtimeSubscription == null) {
      await _connectRealtime();
    }

    try {
      final history = await widget.authService.loadConversationMessages(
        widget.rentalRequestId,
      );
      if (!mounted) return;
      setState(() {
        for (final message in history) {
          _messages[message.id] = message;
        }
        _sortMessages();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = _userFacingError(error);
        _isLoading = false;
      });
    }
  }

  Future<void> _connectRealtime() async {
    try {
      final subscription = await widget.realtimeAdapter.subscribe(
        channelName: '$conversationChannelPrefix${widget.rentalRequestId}',
        eventName: conversationMessageEvent,
        authEndpoint: widget.authService.broadcastingAuthUrl,
        authHeaders: widget.authService.conversationAuthorizationHeaders,
      );
      if (!mounted) {
        await subscription.close();
        return;
      }

      _realtimeSubscription = subscription;
      _connectionStatus = subscription.currentConnectionStatus;
      _messageSubscription = subscription.messages.listen(
        _receiveMessage,
        onError: (Object _) {
          if (mounted) {
            setState(() {
              _connectionStatus = RealtimeConnectionStatus.error;
            });
          }
        },
      );
      _statusSubscription = subscription.connectionStatus.listen((status) {
        if (mounted) setState(() => _connectionStatus = status);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _connectionStatus = RealtimeConnectionStatus.error;
      });
    }
  }

  void _receiveMessage(Map<String, dynamic> json) {
    try {
      final message = ConversationMessage.fromApiJson(json);
      if (!mounted) return;
      setState(() {
        _messages[message.id] = message;
        _sortMessages();
      });
    } on AuthFailure {
      if (mounted) {
        setState(() => _connectionStatus = RealtimeConnectionStatus.error);
      }
    }
  }

  void _sortMessages() {
    final sorted = _messages.values.toList()
      ..sort((first, second) {
        final byTime = first.createdAt.compareTo(second.createdAt);
        if (byTime != 0) return byTime;
        final firstId = int.tryParse(first.id);
        final secondId = int.tryParse(second.id);
        if (firstId != null && secondId != null) {
          return firstId.compareTo(secondId);
        }
        return first.id.compareTo(second.id);
      });
    _messages
      ..clear()
      ..addEntries(sorted.map((message) => MapEntry(message.id, message)));
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _isSending) return;
    setState(() {
      _isSending = true;
      _sendError = null;
    });

    try {
      final message = await widget.authService.sendConversationMessage(
        rentalRequestId: widget.rentalRequestId,
        content: content,
      );
      if (!mounted) return;
      setState(() {
        _messages[message.id] = message;
        _sortMessages();
        if (_messageController.text.trim() == content) {
          _messageController.clear();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _sendError = _userFacingError(error));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String _userFacingError(Object error) {
    if (error is AuthFailure) return error.message;
    return 'Percakapan belum dapat dimuat. Coba lagi.';
  }

  String get _connectionLabel {
    if (_connectionStatus == RealtimeConnectionStatus.error &&
        !ReverbConversationRealtime.isConfigured) {
      return 'Realtime belum dikonfigurasi';
    }
    return switch (_connectionStatus) {
      RealtimeConnectionStatus.connecting => 'Realtime menghubungkan',
      RealtimeConnectionStatus.connected => 'Realtime terhubung',
      RealtimeConnectionStatus.disconnected => 'Realtime terputus',
      RealtimeConnectionStatus.reconnecting => 'Realtime menyambungkan ulang',
      RealtimeConnectionStatus.error => 'Realtime tidak tersedia',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 10),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('conversation.back'),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Kembali ke detail pengajuan',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Percakapan',
                        key: const Key('conversation.title'),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontSize: 25),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('conversation.connectionStatus'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                color: PinjaminColors.softLavenderWhite,
                child: Text(
                  _connectionLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: PinjaminColors.deepInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(child: _buildMessages()),
              if (_sendError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    _sendError!,
                    key: const Key('conversation.sendError'),
                    style: const TextStyle(color: Color(0xFFB3261E)),
                  ),
                ),
              _buildComposer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessages() {
    if (_isLoading) {
      return const Center(
        key: Key('conversation.loading'),
        child: CircularProgressIndicator(
          color: PinjaminColors.powderBlue,
          semanticsLabel: 'Memuat percakapan',
        ),
      );
    }
    if (_loadError != null) {
      return Center(
        key: const Key('conversation.errorState'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError!,
                key: const Key('conversation.error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('conversation.retry'),
                onPressed: _loadChat,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
                style: FilledButton.styleFrom(
                  backgroundColor: PinjaminColors.deepInk,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
        key: Key('conversation.empty'),
        child: Text('Belum ada pesan. Mulai percakapan.'),
      );
    }

    final messages = _messages.values.toList(growable: false);
    return ListView.builder(
      key: const Key('conversation.messages'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final isOwnMessage = message.senderId == widget.user.id;
        return Align(
          alignment: isOwnMessage
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Container(
            key: Key('conversation.message.${message.id}'),
            constraints: const BoxConstraints(maxWidth: 320),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isOwnMessage
                  ? PinjaminColors.powderBlue
                  : PinjaminColors.softLavenderWhite,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(message.content),
          ),
        );
      },
    );
  }

  Widget _buildComposer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('conversation.input'),
              controller: _messageController,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Tulis pesan...'),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('conversation.send'),
            onPressed: _isSending ? null : _sendMessage,
            tooltip: 'Kirim pesan',
            style: IconButton.styleFrom(
              backgroundColor: PinjaminColors.warmSunsetPeach,
              foregroundColor: PinjaminColors.deepInk,
            ),
            icon: _isSending
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
