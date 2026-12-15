import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_transaction_detail_screen.dart';
import 'package:pinjamin/screens/rental_transactions_screen.dart';

void main() {
  testWidgets('shows loading and empty state for both transaction tabs', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    final paths = <String>[];
    var borrowerRequestCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-list-token',
      client: MockClient((request) async {
        paths.add(request.url.path);
        expect(request.method, 'GET');
        expect(request.headers['authorization'], 'Bearer synthetic-list-token');
        if (request.url.path == '/api/my/rental-transactions' &&
            borrowerRequestCount++ == 0) {
          return firstResponse.future;
        }
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionsScreen(
          authService: service,
          onBack: () {},
          onOpenTransaction: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('rentalTransactions.loading')), findsOneWidget);
    firstResponse.complete(_jsonResponse({'data': <Object>[]}));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalTransactions.empty.borrower')),
      findsOneWidget,
    );
    expect(paths, ['/api/my/rental-transactions']);

    await tester.tap(find.byKey(const Key('rentalTransactions.tab.owner')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalTransactions.empty.owner')),
      findsOneWidget,
    );
    expect(paths, [
      '/api/my/rental-transactions',
      '/api/incoming/rental-transactions',
    ]);
  });

  testWidgets('shows error and retries the selected transaction list', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    var requestCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-retry-token',
      client: MockClient((request) async {
        requestCount++;
        expect(request.url.path, '/api/my/rental-transactions');
        if (requestCount == 1) return firstResponse.future;
        return _jsonResponse({
          'data': [_transactionJson()],
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionsScreen(
          authService: service,
          onBack: () {},
          onOpenTransaction: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('rentalTransactions.loading')), findsOneWidget);

    firstResponse.complete(_jsonResponse({'message': 'Server error'}, 503));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('rentalTransactions.retry')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(requestCount, 2);
    expect(find.text('Tripod Foto'), findsOneWidget);
  });

  testWidgets('opens a transaction from its list card', (tester) async {
    String? openedId;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-open-token',
      client: MockClient(
        (request) async => _jsonResponse({
          'data': [_transactionJson()],
        }),
      ),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionsScreen(
          authService: service,
          onBack: () {},
          onOpenTransaction: (id) => openedId = id,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Menunggu pembayaran'), findsOneWidget);
    expect(find.textContaining('Rp 25.000 / hari'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('rentalTransactions.transaction.72.open')),
    );
    expect(openedId, '72');
  });

  testWidgets('detail shows loading, error and retries the detail request', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    var requestCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-detail-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/payments') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-detail-token',
          );
          return _jsonResponse({'data': <Object>[]});
        }
        expect(request.url.path, '/api/rental-transactions/72');
        requestCount++;
        if (requestCount == 1) return firstResponse.future;
        return _jsonResponse({'data': _transactionJson()});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: const AuthenticatedUser(
            id: '8',
            name: 'Synthetic Owner',
            email: 'owner@example.test',
            role: 'student',
            studentProfile: null,
          ),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('rentalTransactionDetail.loading')),
      findsOneWidget,
    );

    firstResponse.complete(_jsonResponse({'message': 'Missing'}, 404));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalTransactionDetail.error')),
      findsOneWidget,
    );
    expect(
      find.text('Permintaan tidak dapat diproses. Coba lagi.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('rentalTransactionDetail.retry')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(requestCount, 2);
    expect(find.text('Tripod Foto'), findsOneWidget);
    expect(
      find.byKey(const Key('rentalTransactionDetail.completedAt')),
      findsNothing,
    );
  });
}

Map<String, dynamic> _transactionJson() {
  return {
    'id': 72,
    'request_id': 64,
    'accepted_negotiation_id': 76,
    'item_id': 27,
    'owner_id': 8,
    'borrower_id': 10,
    'agreed_daily_price': '25000.00',
    'total_price': '50000.00',
    'start_at': '2035-05-10T09:00:00.000000Z',
    'due_at': '2035-05-12T09:00:00.000000Z',
    'owner_handover_confirmed_at': null,
    'borrower_received_confirmed_at': null,
    'borrower_returned_at': null,
    'owner_return_received_at': null,
    'status': 'awaiting_payment',
    'overdue_at': null,
    'completed_at': null,
    'item': {
      'id': 27,
      'owner_id': 8,
      'category_id': 3,
      'title': 'Tripod Foto',
      'description': 'Barang sintetis untuk pengujian.',
      'daily_price': '25000.00',
      'item_condition': 'good',
      'condition_notes': null,
      'listing_status': 'active',
      'created_at': '2035-05-01T09:00:00.000000Z',
      'updated_at': '2035-05-01T09:00:00.000000Z',
      'images': <Object>[],
    },
    'owner': {'id': 8, 'name': 'Synthetic Owner'},
    'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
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
