import 'dart:async';
import 'dart:convert';

import 'package:pusher_reverb_flutter/pusher_reverb_flutter.dart' as reverb;

enum RealtimeConnectionStatus {
  connecting,
  connected,
  disconnected,
  reconnecting,
  error,
}

class RealtimeMessageBuffer {
  RealtimeMessageBuffer() {
    _controller = StreamController<Map<String, dynamic>>.broadcast(
      onListen: _scheduleReplay,
      onCancel: () => _replaying = false,
    );
  }

  late final StreamController<Map<String, dynamic>> _controller;
  final List<void Function()> _pendingEvents = [];
  bool _replaying = false;
  bool _closed = false;

  Stream<Map<String, dynamic>> get stream => _controller.stream;

  void add(Map<String, dynamic> message) {
    _enqueue(() => _controller.add(message));
  }

  void addError(Object error, [StackTrace? stackTrace]) {
    _enqueue(() => _controller.addError(error, stackTrace));
  }

  void _enqueue(void Function() event) {
    if (_closed) throw StateError('Realtime message buffer is closed.');
    if (_controller.hasListener && !_replaying) {
      event();
    } else {
      _pendingEvents.add(event);
    }
  }

  void _scheduleReplay() {
    _replaying = true;
    scheduleMicrotask(() {
      if (_closed || !_controller.hasListener) {
        _replaying = false;
        return;
      }

      final events = List<void Function()>.from(_pendingEvents);
      _pendingEvents.clear();
      _replaying = false;
      for (final event in events) {
        event();
      }
    });
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pendingEvents.clear();
    await _controller.close();
  }
}

abstract interface class ConversationRealtimeSubscription {
  Stream<Map<String, dynamic>> get messages;

  Stream<RealtimeConnectionStatus> get connectionStatus;

  RealtimeConnectionStatus get currentConnectionStatus;

  Future<void> close();
}

abstract interface class ConversationRealtimeAdapter {
  Future<ConversationRealtimeSubscription> subscribe({
    required String channelName,
    required String eventName,
    required String authEndpoint,
    required Future<Map<String, String>> Function() authHeaders,
  });
}

typedef ReverbClientFactory = reverb.ReverbClient Function({
  required String host,
  required int port,
  required String appKey,
  required bool useTLS,
  required String authEndpoint,
  required Future<Map<String, String>> Function(
    String channelName,
    String socketId,
  )
  authorizer,
});

class ReverbConversationRealtime implements ConversationRealtimeAdapter {
  const ReverbConversationRealtime({this.clientFactory});

  final ReverbClientFactory? clientFactory;

  static const host = String.fromEnvironment('REVERB_HOST');
  static const port = int.fromEnvironment('REVERB_PORT', defaultValue: 0);
  static const scheme = String.fromEnvironment('REVERB_SCHEME');
  static const appKey = String.fromEnvironment('REVERB_APP_KEY');

  static bool get isConfigured =>
      host.trim().isNotEmpty &&
      port > 0 &&
      appKey.trim().isNotEmpty &&
      (scheme == 'http' || scheme == 'https');

  @override
  Future<ConversationRealtimeSubscription> subscribe({
    required String channelName,
    required String eventName,
    required String authEndpoint,
    required Future<Map<String, String>> Function() authHeaders,
  }) async {
    if (clientFactory == null && !isConfigured) {
      throw StateError('Konfigurasi realtime belum tersedia.');
    }

    Future<Map<String, String>> authorize(
      String channel,
      String socketId,
    ) async => <String, String>{
      'Content-Type': 'application/json',
      ...await authHeaders(),
    };
    final client =
        clientFactory?.call(
          host: host,
          port: port,
          appKey: appKey,
          useTLS: scheme == 'https',
          authEndpoint: authEndpoint,
          authorizer: authorize,
        ) ??
        reverb.ReverbClient.instance(
          host: host,
          port: port,
          appKey: appKey,
          useTLS: scheme == 'https',
          authEndpoint: authEndpoint,
          authorizer: authorize,
        );
    final subscription = _ReverbConversationSubscription(client);

    try {
      await subscription.connect();
      final channel = client.subscribeToPrivateChannel(channelName);
      subscription.attachChannel(channel, eventName);
      await subscription.waitUntilSubscribed();
      return subscription;
    } catch (_) {
      await subscription.close();
      rethrow;
    }
  }
}

class _ReverbConversationSubscription
    implements ConversationRealtimeSubscription {
  _ReverbConversationSubscription(this._client);

  final reverb.ReverbClient _client;
  final RealtimeMessageBuffer _messages = RealtimeMessageBuffer();
  final StreamController<RealtimeConnectionStatus> _connectionStatus =
      StreamController<RealtimeConnectionStatus>.broadcast();

  StreamSubscription<reverb.ConnectionState>? _clientStateSubscription;
  StreamSubscription<reverb.ChannelEvent>? _eventSubscription;
  reverb.PrivateChannel? _channel;
  void Function(reverb.ChannelState)? _channelStateListener;
  Completer<void>? _connected;
  Completer<void>? _subscribed;
  bool _closed = false;
  RealtimeConnectionStatus _currentConnectionStatus =
      RealtimeConnectionStatus.disconnected;

  @override
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  @override
  Stream<RealtimeConnectionStatus> get connectionStatus =>
      _connectionStatus.stream;

  @override
  RealtimeConnectionStatus get currentConnectionStatus =>
      _currentConnectionStatus;

  Future<void> connect() async {
    _connected = Completer<void>();
    _emitStatus(RealtimeConnectionStatus.connecting);
    _clientStateSubscription = _client.onConnectionStateChange.listen((state) {
      final status = switch (state) {
        reverb.ConnectionState.connecting =>
          RealtimeConnectionStatus.connecting,
        reverb.ConnectionState.connected => RealtimeConnectionStatus.connected,
        reverb.ConnectionState.disconnected =>
          RealtimeConnectionStatus.disconnected,
        reverb.ConnectionState.reconnecting =>
          RealtimeConnectionStatus.reconnecting,
        reverb.ConnectionState.error => RealtimeConnectionStatus.error,
      };
      _emitStatus(status);
      if (state == reverb.ConnectionState.connected &&
          !(_connected?.isCompleted ?? true)) {
        _connected!.complete();
      } else if (state == reverb.ConnectionState.error &&
          !(_connected?.isCompleted ?? true)) {
        _connected!.complete();
      }
    });

    if (_client.connectionState == reverb.ConnectionState.connected) {
      _emitStatus(RealtimeConnectionStatus.connected);
      _connected!.complete();
    } else {
      await _client.connect();
    }
    await _connected!.future.timeout(const Duration(seconds: 15));
    if (_client.connectionState != reverb.ConnectionState.connected) {
      throw StateError('Koneksi realtime tidak tersedia.');
    }
  }

  void attachChannel(reverb.PrivateChannel channel, String eventName) {
    _channel = channel;
    _subscribed = Completer<void>();
    _channelStateListener = (state) {
      if (_subscribed?.isCompleted ?? true) return;
      if (state == reverb.ChannelState.subscribed) {
        _subscribed!.complete();
      } else if (state == reverb.ChannelState.unsubscribed) {
        _subscribed!.completeError(
          StateError('Langganan channel realtime gagal.'),
        );
      }
    };
    channel.addStateListener(_channelStateListener!);
    if (channel.state == reverb.ChannelState.unsubscribed) {
      _channelStateListener!(channel.state);
    }
    _eventSubscription = channel.on(eventName).listen((event) {
      final data = event.data;
      if (data is Map<String, dynamic>) {
        _messages.add(Map<String, dynamic>.from(data));
      } else if (data is String) {
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map<String, dynamic>) {
            _messages.add(Map<String, dynamic>.from(decoded));
          }
        } on FormatException {
          _messages.addError(
            const FormatException('Payload pesan realtime tidak valid.'),
          );
        }
      } else {
        _messages.addError(
          const FormatException('Payload pesan realtime tidak valid.'),
        );
      }
    });
  }

  Future<void> waitUntilSubscribed() =>
      _subscribed!.future.timeout(const Duration(seconds: 15));

  void _emitStatus(RealtimeConnectionStatus status) {
    _currentConnectionStatus = status;
    if (!_connectionStatus.isClosed) _connectionStatus.add(status);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _eventSubscription?.cancel();
    await _clientStateSubscription?.cancel();
    final channel = _channel;
    if (channel != null) {
      final stateListener = _channelStateListener;
      if (stateListener != null) {
        channel.removeStateListener(stateListener);
      }
      _client.unsubscribeFromChannel(channel.name);
    }
    _client.disconnect();
    await _messages.close();
    await _connectionStatus.close();
  }
}
