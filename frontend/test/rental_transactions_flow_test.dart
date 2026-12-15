import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/main.dart';

void main() {
  testWidgets('navigates catalog to transaction detail and back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
            'student_profile': {
              'user_id': 8,
              'nim': 'NIM-SYNTHETIC',
              'university_name': 'Universitas Contoh',
              'study_program': 'Teknik Informatika',
              'whatsapp_number': '08000000000',
              'profile_photo_path': null,
            },
          }),
          '/api/items' => _jsonResponse({'data': <Object>[]}),
          '/api/my/rental-transactions' => _jsonResponse({
            'data': [_transactionJson()],
          }),
          '/api/rental-transactions/72' => _jsonResponse({
            'data': _transactionJson(),
          }),
          _ => throw StateError(
            'Unexpected request: ${request.method} ${request.url.path}',
          ),
        };
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MyApp(authService: service));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.rentalTransactions')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.rentalTransactions')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalTransactions.title')), findsOneWidget);
    expect(find.text('Tripod Foto'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('rentalTransactions.transaction.72.open')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalTransactionDetail.title')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalTransactionDetail.dailyPrice')),
      findsOneWidget,
    );
    expect(find.text('Rp 25.000'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rentalTransactionDetail.back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalTransactions.title')), findsOneWidget);
    expect(find.text('Tripod Foto'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rentalTransactions.back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.rentalTransactions')), findsOneWidget);
    expect(
      requestPaths,
      containsAll([
        '/api/user',
        '/api/items',
        '/api/my/rental-transactions',
        '/api/rental-transactions/72',
      ]),
    );
    expect(
      requestPaths.where((path) => path == '/api/my/rental-transactions'),
      hasLength(2),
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
