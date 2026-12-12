import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_requests_screen.dart';

void main() {
  testWidgets('shows an empty state for each tab', (tester) async {
    final requestPaths = <String>[];
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-list-token',
      client: MockClient((request) async {
        requestPaths.add(request.url.path);
        expect(request.method, 'GET');
        expect(request.headers['authorization'], 'Bearer synthetic-list-token');
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalRequestsScreen(
          authService: service,
          onBack: () {},
          onOpenRequest: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('rentalRequests.empty.submitted')),
      findsOneWidget,
    );
    expect(requestPaths, ['/api/my/rental-requests']);

    await tester.tap(find.byKey(const Key('rentalRequests.tab.incoming')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('rentalRequests.empty.incoming')),
      findsOneWidget,
    );
    expect(requestPaths, [
      '/api/my/rental-requests',
      '/api/incoming/rental-requests',
    ]);
  });

  testWidgets('shows loading, server error and retries the active tab', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    var requestCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-list-token',
      client: MockClient((request) async {
        requestCount++;
        expect(request.url.path, '/api/my/rental-requests');
        expect(request.headers['authorization'], 'Bearer synthetic-list-token');
        if (requestCount == 1) return firstResponse.future;
        return _jsonResponse(_rentalRequestsResponse());
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalRequestsScreen(
          authService: service,
          onBack: () {},
          onOpenRequest: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('rentalRequests.loading')), findsOneWidget);

    firstResponse.complete(_jsonResponse({'message': 'Server error'}, 503));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('rentalRequests.retry')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(requestCount, 2);
    expect(find.text('Tripod Foto'), findsOneWidget);
  });

  testWidgets('back button returns through the supplied navigation callback', (
    tester,
  ) async {
    var didGoBack = false;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-list-token',
      client: MockClient(
        (request) async => _jsonResponse({'data': <Object>[]}),
      ),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalRequestsScreen(
          authService: service,
          onBack: () => didGoBack = true,
          onOpenRequest: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rentalRequests.back')));

    expect(didGoBack, isTrue);
  });

  testWidgets('opens the selected rental request from its card', (tester) async {
    String? openedRequestId;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-list-token',
      client: MockClient((request) async => _jsonResponse(_rentalRequestsResponse())),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalRequestsScreen(
          authService: service,
          onBack: () {},
          onOpenRequest: (id) => openedRequestId = id,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rentalRequests.request.64.open')));

    expect(openedRequestId, '64');
  });
}

Map<String, dynamic> _rentalRequestsResponse() {
  return {
    'data': [
      {
        'id': 64,
        'item_id': 27,
        'borrower_id': 10,
        'request_message': null,
        'status': 'negotiating',
        'cancelled_at': null,
        'created_at': '2026-12-10T09:00:00.000000Z',
        'item': {
          'id': 27,
          'owner_id': 8,
          'category_id': 3,
          'title': 'Tripod Foto',
          'description': 'Tripod sintetis untuk pengujian.',
          'daily_price': '25000.00',
          'item_condition': 'good',
          'condition_notes': null,
          'listing_status': 'active',
          'created_at': '2026-12-10T09:00:00.000000Z',
          'updated_at': '2026-12-10T09:00:00.000000Z',
        },
        'owner': {'id': 8, 'name': 'Synthetic Owner'},
        'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
        'negotiations': <Object>[],
        'latest_negotiation': null,
        'initial_negotiation': null,
        'transaction': null,
      },
    ],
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
