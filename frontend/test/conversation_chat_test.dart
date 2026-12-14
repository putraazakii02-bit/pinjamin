import 'dart:async';
import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:async/async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/chat/conversation_realtime.dart';
import 'package:pusher_reverb_flutter/pusher_reverb_flutter.dart' as reverb;
import 'package:pinjamin/screens/conversation_chat_screen.dart';
import 'package:pinjamin/screens/rental_request_detail_screen.dart';
// ignore: depend_on_referenced_packages
import 'package:stream_channel/stream_channel.dart';
// ignore: depend_on_referenced_packages
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  test(
    'loads and sends messages with bearer auth and expected resource fields',
    () async {
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-chat-token',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return _jsonResponse({
              'data': [_messageJson()],
            });
          }
          return _jsonResponse({'data': _messageJson(id: 12)}, 201);
        }),
      );
      addTearDown(service.close);

      final history = await service.loadConversationMessages('64');
      final sent = await service.sendConversationMessage(
        rentalRequestId: '64',
        content: 'Pesan sintetis',
      );

      expect(requests, hasLength(2));
      expect(requests.map((request) => request.url.path), [
        '/api/rental-requests/64/conversation/messages',
        '/api/rental-requests/64/conversation/messages',
      ]);
      expect(requests.map((request) => request.method), ['GET', 'POST']);
      for (final request in requests) {
        expect(request.headers['authorization'], 'Bearer synthetic-chat-token');
      }
      expect(jsonDecode(requests.last.body), {'content': 'Pesan sintetis'});
      expect(history.single.id, '11');
      expect(history.single.conversationId, '20');
      expect(history.single.senderId, '10');
      expect(history.single.content, 'Pesan awal sintetis');
      expect(history.single.readAt, isNull);
      expect(history.single.createdAt, DateTime.utc(2035, 5, 10, 9));
      expect(sent.id, '12');
    },
  );

  test(
    'provides the Laravel broadcasting auth endpoint and bearer header',
    () async {
      final service = AuthService(
        baseUrl: 'https://api.example.test:8443/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-auth-token',
        client: MockClient((_) async => _jsonResponse({'data': []})),
      );
      addTearDown(service.close);

      expect(
        service.broadcastingAuthUrl,
        'https://api.example.test:8443/broadcasting/auth',
      );
      expect(await service.conversationAuthorizationHeaders(), {
        'Authorization': 'Bearer synthetic-auth-token',
      });
    },
  );

  for (final status in [401, 403, 409]) {
    test('maps conversation HTTP $status errors', () async {
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-error-token',
        client: MockClient((_) async {
          return _jsonResponse({
            'message': status == 409 ? 'Percakapan sudah ditutup.' : 'Error',
          }, status);
        }),
      );
      addTearDown(service.close);

      await expectLater(
        service.loadConversationMessages('64'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.message,
            'message',
            status == 401
                ? 'Sesi tidak valid. Silakan masuk kembali.'
                : status == 403
                ? 'Anda tidak dapat mengakses percakapan ini.'
                : 'Percakapan sudah ditutup.',
          ),
        ),
      );
    });
  }

  testWidgets(
    'subscribes before history, shows realtime messages, and deduplicates POST broadcast',
    (tester) async {
      final operations = <String>[];
      final realtime = _FakeRealtime(operations: operations);
      var postCount = 0;
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-widget-token',
        client: MockClient((request) async {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          if (request.method == 'GET') {
            operations.add('history');
            return _jsonResponse({
              'data': [_messageJson()],
            });
          }
          postCount++;
          return _jsonResponse({'data': _messageJson(id: 12)}, 201);
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(_chatApp(service, realtime));
      await tester.pumpAndSettle();

      expect(operations, ['subscribe', 'history']);
      expect(realtime.channelName, 'private-rental-requests.64');
      expect(realtime.eventName, 'conversation.message.sent');
      expect(realtime.authEndpoint, 'http://localhost:8000/broadcasting/auth');
      expect(realtime.authHeaders, {
        'Authorization': 'Bearer synthetic-widget-token',
      });
      expect(find.text('Realtime terhubung'), findsOneWidget);
      expect(find.text('Pesan awal sintetis'), findsOneWidget);

      realtime.subscription.emit(
        _messageJson(id: 13, content: 'Pesan realtime'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pesan realtime'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('conversation.input')),
        'Pesan balasan sintetis',
      );
      await tester.tap(find.byKey(const Key('conversation.send')));
      await tester.pumpAndSettle();
      expect(postCount, 1);
      expect(find.byKey(const Key('conversation.message.12')), findsOneWidget);

      realtime.subscription.emit(
        _messageJson(id: 12, content: 'Pesan balasan sintetis'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conversation.message.12')), findsOneWidget);
      expect(find.text('Pesan balasan sintetis'), findsOneWidget);
    },
  );

  testWidgets('keeps a realtime message emitted before subscribe completes', (
    tester,
  ) async {
    final subscribeGate = Completer<void>();
    final realtime = _FakeRealtime(subscribeGate: subscribeGate);
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-buffer-token',
      client: MockClient((request) async {
        realtime.operations.add('history');
        return _jsonResponse({'data': []});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_chatApp(service, realtime));
    await tester.pump();
    expect(realtime.operations, ['subscribe']);

    realtime.subscription.emit(
      _messageJson(id: 14, content: 'Pesan sebelum subscribe selesai'),
    );
    subscribeGate.complete();
    await tester.pumpAndSettle();

    expect(realtime.operations, ['subscribe', 'history']);
    expect(find.byKey(const Key('conversation.message.14')), findsOneWidget);
    expect(find.text('Pesan sebelum subscribe selesai'), findsOneWidget);
  });

  test(
    'replays buffered messages once and closes without a listener',
    () async {
      final buffer = RealtimeMessageBuffer();
      final message = _messageJson(id: 15, content: 'Buffered message');
      buffer.add(message);

      final received = <Map<String, dynamic>>[];
      final listener = buffer.stream.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      expect(received, [message]);

      buffer.add(message);
      await Future<void>.delayed(Duration.zero);
      expect(received, [message, message]);

      await listener.cancel();
      final unopenedBuffer = RealtimeMessageBuffer()..add(message);
      await expectLater(
        unopenedBuffer.close().timeout(const Duration(seconds: 1)),
        completes,
      );
      await buffer.close();
    },
  );

  test(
    'production Reverb adapter cleans up when private channel auth fails',
    () async {
      final socket = _FakeWebSocketChannel();
      late reverb.ReverbClient client;
      reverb.PrivateChannel? failedChannel;
      client = reverb.ReverbClient.forTesting(
        host: 'reverb.test',
        port: 8080,
        appKey: 'synthetic-app-key',
        authEndpoint: 'http://127.0.0.1:1/broadcasting/auth',
        authorizer: (channelName, socketId) async {
          throw StateError('Synthetic authorization failure');
        },
        channelFactory: (_) => socket,
        onError: (_) {
          failedChannel =
              client.subscribedChannels.single as reverb.PrivateChannel;
        },
      );
      final adapter = ReverbConversationRealtime(
        clientFactory: ({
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
        }) => client,
      );

      final subscribe = adapter.subscribe(
        channelName: 'private-rental-requests.64',
        eventName: 'conversation.message.sent',
        authEndpoint: 'http://127.0.0.1:1/broadcasting/auth',
        authHeaders: () async => {'Authorization': 'Bearer synthetic-token'},
      );
      await Future<void>.delayed(Duration.zero);
      socket.emit(
        jsonEncode({
          'event': 'pusher:connection_established',
          'data': jsonEncode({'socket_id': '123.456'}),
        }),
      );

      await expectLater(
        subscribe.timeout(const Duration(seconds: 2)),
        throwsA(isA<StateError>()),
      );

      expect(failedChannel, isNotNull);
      expect(client.subscribedChannels, isEmpty);
      expect(client.connectionState, reverb.ConnectionState.disconnected);
      expect(socket.isClosed, isTrue);
      expect(socket.hasListener, isFalse);
      expect(await failedChannel!.stream.isEmpty, isTrue);
    },
  );

  testWidgets(
    'cleans buffered events when connection fails before subscribe returns',
    (tester) async {
      final realtime = _FakeRealtime(failBeforeReturn: true);
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-failure-token',
        client: MockClient((request) async {
          realtime.operations.add('history');
          return _jsonResponse({'data': []});
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(_chatApp(service, realtime));
      await tester.pumpAndSettle();

      expect(realtime.subscription.isClosed, isTrue);
      expect(realtime.operations, ['subscribe', 'history']);
      expect(find.byKey(const Key('conversation.empty')), findsOneWidget);
    },
  );

  testWidgets('closes after chat is disposed during a pending subscribe', (
    tester,
  ) async {
    final subscribeGate = Completer<void>();
    final realtime = _FakeRealtime(subscribeGate: subscribeGate);
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-dispose-token',
      client: MockClient((request) async => _jsonResponse({'data': []})),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('conversation.openForDisposeTest'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ConversationChatScreen(
                        rentalRequestId: '64',
                        user: _studentUser,
                        authService: service,
                        realtimeAdapter: realtime,
                      ),
                    ),
                  );
                },
                child: const Text('Open chat'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('conversation.openForDisposeTest')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('conversation.title')), findsOneWidget);
    realtime.subscription.emit(
      _messageJson(id: 16, content: 'Buffered before dispose'),
    );

    await tester.tap(find.byKey(const Key('conversation.back')));
    await tester.pumpAndSettle();
    subscribeGate.complete();
    await tester.pumpAndSettle();

    expect(realtime.subscription.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an empty state and retries a failed history request', (
    tester,
  ) async {
    final realtime = _FakeRealtime();
    var historyRequests = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-retry-token',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          historyRequests++;
          if (historyRequests == 1) {
            return _jsonResponse({'message': 'Server unavailable'}, 503);
          }
          return _jsonResponse({'data': []});
        }
        throw StateError('Unexpected request');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_chatApp(service, realtime));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conversation.errorState')), findsOneWidget);
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('conversation.retry')));
    await tester.pumpAndSettle();
    expect(historyRequests, 2);
    expect(find.byKey(const Key('conversation.empty')), findsOneWidget);
  });

  testWidgets('shows loading until the history request completes', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-loading-token',
      client: MockClient((request) async => response.future),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_chatApp(service, _FakeRealtime()));
    await tester.pump();
    expect(find.byKey(const Key('conversation.loading')), findsOneWidget);

    response.complete(_jsonResponse({'data': []}));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conversation.empty')), findsOneWidget);
  });

  testWidgets('shows server conflict error when a message cannot be sent', (
    tester,
  ) async {
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-conflict-token',
      client: MockClient((request) async {
        if (request.method == 'GET') return _jsonResponse({'data': []});
        return _jsonResponse({'message': 'Percakapan sudah ditutup.'}, 409);
      }),
    );
    final realtime = _FakeRealtime();
    addTearDown(service.close);

    await tester.pumpWidget(_chatApp(service, realtime));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('conversation.input')),
      'Pesan yang belum terkirim',
    );
    await tester.tap(find.byKey(const Key('conversation.send')));
    await tester.pumpAndSettle();

    expect(find.text('Percakapan sudah ditutup.'), findsOneWidget);
    expect(find.text('Pesan yang belum terkirim'), findsOneWidget);
  });

  testWidgets(
    'opens chat from request detail and closes realtime subscription on back',
    (tester) async {
      final realtime = _FakeRealtime();
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-navigation-token',
        client: MockClient((request) async {
          if (request.url.path == '/api/rental-requests/64') {
            return _jsonResponse(_requestDetails());
          }
          return _jsonResponse({'data': []});
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          home: RentalRequestDetailScreen(
            rentalRequestId: '64',
            user: _studentUser,
            authService: service,
            onBack: () {},
            realtimeAdapter: realtime,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('rentalRequestDetail.openConversation')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conversation.title')), findsOneWidget);

      await tester.tap(find.byKey(const Key('conversation.back')));
      await tester.pumpAndSettle();
      expect(find.text('Tripod Foto'), findsOneWidget);
      expect(realtime.subscription.isClosed, isTrue);
    },
  );
}

Widget _chatApp(AuthService service, _FakeRealtime realtime) {
  return MaterialApp(
    home: ConversationChatScreen(
      rentalRequestId: '64',
      user: _studentUser,
      authService: service,
      realtimeAdapter: realtime,
    ),
  );
}

const _studentUser = AuthenticatedUser(
  id: '9',
  name: 'Synthetic Student',
  email: 'student@example.test',
  role: 'student',
  studentProfile: null,
);

Map<String, dynamic> _messageJson({
  int id = 11,
  String content = 'Pesan awal sintetis',
  String createdAt = '2035-05-10T09:00:00.000000Z',
}) {
  return {
    'id': id,
    'conversation_id': 20,
    'sender_id': id == 11 ? 10 : 9,
    'content': content,
    'read_at': null,
    'created_at': createdAt,
  };
}

Map<String, dynamic> _requestDetails() {
  final negotiation = {
    'id': 76,
    'request_id': 64,
    'proposer_id': 10,
    'proposed_daily_price': '23000.00',
    'proposed_start_at': '2035-05-10T09:00:00.000000Z',
    'proposed_due_at': '2035-05-11T09:00:00.000000Z',
    'message': 'Pesan penawaran sintetis.',
    'status': 'accepted',
    'responded_by': 9,
    'responded_at': '2035-05-01T10:01:00.000000Z',
  };
  return {
    'data': {
      'id': 64,
      'item_id': 27,
      'borrower_id': 10,
      'request_message': 'Pesan pengajuan sintetis.',
      'status': 'accepted',
      'cancelled_at': null,
      'created_at': '2035-05-01T10:00:00.000000Z',
      'item': {
        'id': 27,
        'owner_id': 9,
        'category_id': 3,
        'title': 'Tripod Foto',
        'description': 'Barang sintetis.',
        'daily_price': '25000.00',
        'item_condition': 'good',
        'condition_notes': null,
        'listing_status': 'active',
      },
      'owner': {'id': 9, 'name': 'Synthetic Student'},
      'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
      'negotiations': [negotiation],
      'latest_negotiation': negotiation,
      'initial_negotiation': negotiation,
      'transaction': null,
    },
  };
}

http.Response _jsonResponse(Object body, [int statusCode = 200]) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

class _MemoryTokenStore implements SessionTokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async {
    value = token;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

class _FakeWebSocketChannel extends StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  final StreamController<dynamic> _incoming = StreamController<dynamic>();
  late final _FakeWebSocketSink _sink = _FakeWebSocketSink(() {
    isClosed = true;
    _incoming.close();
  });

  bool isClosed = false;

  bool get hasListener => _incoming.hasListener;

  void emit(dynamic message) => _incoming.add(message);

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  String? get protocol => null;

  @override
  WebSocketSink get sink => _sink;

  @override
  Stream<dynamic> get stream => _incoming.stream;
}

class _FakeWebSocketSink extends DelegatingStreamSink<dynamic>
    implements WebSocketSink {
  _FakeWebSocketSink(void Function() onClose)
    : this._(onClose, StreamController<dynamic>.broadcast());

  _FakeWebSocketSink._(this.onClose, StreamController<dynamic> controller)
    : super(controller);

  final void Function() onClose;

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    onClose();
    await super.close();
  }
}

class _FakeRealtime implements ConversationRealtimeAdapter {
  _FakeRealtime({
    List<String>? operations,
    this.subscribeGate,
    this.failBeforeReturn = false,
  }) : operations = operations ?? <String>[];

  final List<String> operations;
  final Completer<void>? subscribeGate;
  final bool failBeforeReturn;
  final subscription = _FakeRealtimeSubscription();
  String? channelName;
  String? eventName;
  String? authEndpoint;
  Map<String, String>? authHeaders;

  @override
  Future<ConversationRealtimeSubscription> subscribe({
    required String channelName,
    required String eventName,
    required String authEndpoint,
    required Future<Map<String, String>> Function() authHeaders,
  }) async {
    operations.add('subscribe');
    this.channelName = channelName;
    this.eventName = eventName;
    this.authEndpoint = authEndpoint;
    this.authHeaders = await authHeaders();
    subscription.emitStatus(RealtimeConnectionStatus.connected);
    if (failBeforeReturn) {
      subscription.emit(_messageJson(id: 17, content: 'Not delivered'));
      await subscription.close();
      throw StateError('Connection failed before subscription handoff.');
    }
    await subscribeGate?.future;
    return subscription;
  }
}

class _FakeRealtimeSubscription implements ConversationRealtimeSubscription {
  final _messages = RealtimeMessageBuffer();
  final _statuses = StreamController<RealtimeConnectionStatus>.broadcast();
  bool isClosed = false;
  RealtimeConnectionStatus currentStatus =
      RealtimeConnectionStatus.disconnected;

  @override
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  @override
  Stream<RealtimeConnectionStatus> get connectionStatus => _statuses.stream;

  @override
  RealtimeConnectionStatus get currentConnectionStatus => currentStatus;

  void emit(Map<String, dynamic> message) => _messages.add(message);

  void emitStatus(RealtimeConnectionStatus status) {
    currentStatus = status;
    _statuses.add(status);
  }

  @override
  Future<void> close() async {
    isClosed = true;
    await _messages.close();
    await _statuses.close();
  }
}
