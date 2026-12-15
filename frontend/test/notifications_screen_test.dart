import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/main.dart';
import 'package:pinjamin/screens/notifications_screen.dart';

void main() {
  test('loads and parses notifications with Bearer authentication', () async {
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        expect(request.method, 'GET');
        expect(request.url.path, '/api/notifications');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-notifications-token',
        );
        return _jsonResponse(_notificationsResponse());
      }),
    );
    addTearDown(service.close);

    final notifications = await service.loadNotifications();

    expect(requests, hasLength(1));
    expect(notifications, hasLength(2));
    expect(notifications.first.id, '81');
    expect(notifications.first.type, 'rental_request');
    expect(notifications.first.title, 'Permintaan sewa baru');
    expect(notifications.first.body, 'Ada pengajuan sewa baru.');
    expect(notifications.first.data, {
      'rental_request_id': 45,
      'item': {'id': 27, 'title': 'Kamera'},
    });
    expect(notifications.first.readAt, isNull);
    expect(notifications.first.isUnread, isTrue);
    expect(notifications.first.createdAt, DateTime.utc(2026, 12, 14, 8));
    expect(notifications.last.readAt, DateTime.utc(2026, 12, 13, 9));
    expect(notifications.last.isUnread, isFalse);
  });

  testWidgets('shows notifications and their read statuses', (tester) async {
    final service = _service(
      MockClient((_) async => _jsonResponse(_notificationsResponse())),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    await tester.pumpAndSettle();

    expect(find.text('Permintaan sewa baru'), findsOneWidget);
    expect(find.text('Pembayaran dikonfirmasi'), findsOneWidget);
    expect(find.text('Belum dibaca'), findsOneWidget);
    expect(find.text('Sudah dibaca'), findsOneWidget);
    expect(
      find.byKey(const Key('notifications.item.81.status')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('notifications.item.82.status')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('notifications.item.81.markRead')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('notifications.item.82.markRead')),
      findsNothing,
    );
  });

  testWidgets('marks an unread notification as read with Bearer token', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        expect(
          request.headers['authorization'],
          'Bearer synthetic-notifications-token',
        );
        if (request.method == 'GET') {
          expect(request.url.path, '/api/notifications');
          return _jsonResponse(_notificationsResponse());
        }

        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/notifications/81/read');
        expect(request.body, isEmpty);
        final firstNotification =
            (_notificationsResponse()['data'] as List<Object>).first
                as Map<String, dynamic>;
        return _jsonResponse({
          ...firstNotification,
          'read_at': '2026-12-14T09:00:00.000000Z',
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications.item.81.markRead')));
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(find.text('Belum dibaca'), findsNothing);
    expect(find.text('Sudah dibaca'), findsNWidgets(2));
    expect(
      find.byKey(const Key('notifications.item.81.markRead')),
      findsNothing,
    );
  });

  testWidgets('keeps notification unread and shows error when marking fails', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return _jsonResponse(_notificationsResponse());
        }
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/notifications/81/read');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-notifications-token',
        );
        return _jsonResponse({
          'message': 'Synthetic failure.',
        }, statusCode: 500);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications.item.81.markRead')));
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(
      find.byKey(const Key('notifications.item.81.actionError')),
      findsOneWidget,
    );
    expect(find.text('Belum dibaca'), findsOneWidget);
    expect(
      find.byKey(const Key('notifications.item.81.markRead')),
      findsOneWidget,
    );
  });

  testWidgets('shows loading while notifications are being fetched', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final service = _service(MockClient((_) => response.future));
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    expect(find.byKey(const Key('notifications.loading')), findsOneWidget);

    response.complete(_jsonResponse({'data': <Object>[]}));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications.empty')), findsOneWidget);
  });

  testWidgets('shows empty state when the API returns no notifications', (
    tester,
  ) async {
    final service = _service(
      MockClient((_) async => _jsonResponse({'data': <Object>[]})),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications.empty')), findsOneWidget);
    expect(find.byKey(const Key('notifications.retry')), findsNothing);
  });

  testWidgets('shows a safe error and retries the notification request', (
    tester,
  ) async {
    var requestCount = 0;
    final service = _service(
      MockClient((request) async {
        requestCount++;
        expect(request.url.path, '/api/notifications');
        if (requestCount == 1) {
          return _jsonResponse({
            'message': 'Synthetic server detail is not displayed.',
          }, statusCode: 500);
        }
        return _jsonResponse(_notificationsResponse());
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_notificationsApp(service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications.error')), findsOneWidget);
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );
    expect(
      find.text('Synthetic server detail is not displayed.'),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('notifications.retry')));
    await tester.pumpAndSettle();

    expect(requestCount, 2);
    expect(find.text('Permintaan sewa baru'), findsOneWidget);
  });

  testWidgets('opens notifications from the catalog and returns back', (
    tester,
  ) async {
    final requestPaths = <String>[];
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-flow-token',
      client: MockClient((request) async {
        requestPaths.add(request.url.path);
        expect(request.headers['authorization'], 'Bearer synthetic-flow-token');
        return switch (request.url.path) {
          '/api/user' => _jsonResponse({
            'id': 8,
            'name': 'Synthetic Student',
            'email': 'student@example.test',
            'role': 'student',
            'student_profile': null,
          }),
          '/api/items' => _jsonResponse({'data': <Object>[]}),
          '/api/notifications' => _jsonResponse(_notificationsResponse()),
          _ => throw StateError(
            'Unexpected request: ${request.method} ${request.url.path}',
          ),
        };
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MyApp(authService: service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.notifications')), findsOneWidget);
    await tester.tap(find.byKey(const Key('catalog.notifications')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications.title')), findsOneWidget);
    expect(find.text('Permintaan sewa baru'), findsOneWidget);
    expect(requestPaths, contains('/api/notifications'));

    await tester.tap(find.byKey(const Key('notifications.back')));
    await tester.pumpAndSettle();

    expect(find.text('Jelajahi barang'), findsOneWidget);
  });
}

Widget _notificationsApp(AuthService service) {
  return MaterialApp(
    home: NotificationsScreen(authService: service, onBack: () {}),
  );
}

AuthService _service(http.Client client) {
  return AuthService(
    baseUrl: 'http://localhost:8000/api',
    tokenStore: _MemoryTokenStore()..value = 'synthetic-notifications-token',
    client: client,
  );
}

Map<String, dynamic> _notificationsResponse() {
  return {
    'data': [
      {
        'id': 81,
        'type': 'rental_request',
        'title': 'Permintaan sewa baru',
        'body': 'Ada pengajuan sewa baru.',
        'data': {
          'rental_request_id': 45,
          'item': {'id': 27, 'title': 'Kamera'},
        },
        'read_at': null,
        'created_at': '2026-12-14T08:00:00.000000Z',
      },
      {
        'id': 82,
        'type': 'payment',
        'title': 'Pembayaran dikonfirmasi',
        'body': 'Pembayaran telah dikonfirmasi.',
        'data': null,
        'read_at': '2026-12-13T09:00:00.000000Z',
        'created_at': '2026-12-13T08:00:00.000000Z',
      },
    ],
  };
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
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
