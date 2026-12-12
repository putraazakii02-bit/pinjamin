import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_request_detail_screen.dart';

void main() {
  testWidgets('shows loading and a retryable detail error', (tester) async {
    final firstResponse = Completer<http.Response>();
    var getCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-detail-token',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/rental-requests/64');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-detail-token',
        );
        getCount++;
        if (getCount == 1) return firstResponse.future;
        return _jsonResponse(_detailsResponse());
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_app(service));
    await tester.pump();
    expect(
      find.byKey(const Key('rentalRequestDetail.loading')),
      findsOneWidget,
    );

    firstResponse.complete(
      _jsonResponse({'message': 'Sensitive unavailable reason.'}, 404),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.text('Pengajuan tidak dapat diproses. Silakan coba lagi.'),
      findsOneWidget,
    );
    expect(find.text('Sensitive unavailable reason.'), findsNothing);

    await tester.tap(find.byKey(const Key('rentalRequestDetail.retry')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(getCount, 2);
    expect(find.text('Tripod Foto'), findsOneWidget);
  });

  testWidgets('accepts a pending offer and reloads detail from the server', (
    tester,
  ) async {
    var getCount = 0;
    var acceptCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-action-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-action-token',
        );
        if (request.method == 'GET') {
          expect(request.url.path, '/api/rental-requests/64');
          getCount++;
          return _jsonResponse(
            _detailsResponse(
              requestStatus: getCount == 1 ? 'negotiating' : 'accepted',
              negotiationStatus: getCount == 1 ? 'pending' : 'accepted',
              respondedBy: getCount == 1 ? null : 9,
              respondedAt: getCount == 1 ? null : '2035-05-01T10:01:00.000000Z',
            ),
          );
        }

        expect(request.method, 'PATCH');
        expect(
          request.url.path,
          '/api/rental-requests/64/negotiations/76/accept',
        );
        acceptCount++;
        return _jsonResponse({'data': _detailsResponse()});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await _scrollToActions(tester);
    expect(find.byKey(const Key('rentalRequestDetail.accept')), findsOneWidget);
    expect(
      find.byKey(const Key('rentalRequestDetail.counter')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('rentalRequestDetail.reject')), findsOneWidget);

    await tester.tap(find.byKey(const Key('rentalRequestDetail.accept')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(acceptCount, 1);
    expect(getCount, 2);
    expect(
      find.byKey(const Key('rentalRequestDetail.requestStatus')),
      findsOneWidget,
    );
    expect(find.text('Disetujui'), findsNWidgets(2));
    expect(find.byKey(const Key('rentalRequestDetail.accept')), findsNothing);
  });

  testWidgets('submits a counter offer without identity fields', (
    tester,
  ) async {
    var getCount = 0;
    Map<String, dynamic>? sentPayload;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-counter-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-counter-token',
        );
        if (request.method == 'GET') {
          getCount++;
          return _jsonResponse(
            _detailsResponse(
              proposerId: getCount == 1 ? 10 : 9,
              requestStatus: 'negotiating',
            ),
          );
        }

        expect(request.method, 'PATCH');
        expect(
          request.url.path,
          '/api/rental-requests/64/negotiations/76/counter',
        );
        sentPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse({'data': _detailsResponse(proposerId: 9)});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await _scrollToActions(tester);
    await tester.tap(find.byKey(const Key('rentalRequestDetail.counter')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('rentalRequestDetail.counter.startDate')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalRequestDetail.counter.startTime')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalRequestDetail.counter.dueDate')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalRequestDetail.counter.dueTime')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('rentalRequestDetail.counter.price')),
      '24500.50',
    );
    await tester.enterText(
      find.byKey(const Key('rentalRequestDetail.counter.message')),
      'Pesan counter sintetis.',
    );
    await tester.drag(
      find.byKey(const Key('rentalRequestDetail.content')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('rentalRequestDetail.counter.submit')),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(getCount, 2);
    expect(sentPayload, isNotNull);
    expect(sentPayload!['proposed_daily_price'], '24500.50');
    expect(sentPayload!['proposed_start_at'], '2035-05-10T09:00:00.000Z');
    expect(sentPayload!['proposed_due_at'], '2035-05-11T09:00:00.000Z');
    expect(sentPayload!['message'], 'Pesan counter sintetis.');
    expect(sentPayload, isNot(contains('borrower_id')));
    expect(sentPayload, isNot(contains('proposer_id')));
    expect(
      find.byKey(const Key('rentalRequestDetail.counter.submit')),
      findsNothing,
    );
  });

  testWidgets('shows the server conflict message after an action fails', (
    tester,
  ) async {
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-conflict-token',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return _jsonResponse(_detailsResponse());
        }
        return _jsonResponse({
          'message': 'Waktu mulai penawaran sudah lewat.',
        }, 409);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await _scrollToActions(tester);
    await tester.tap(find.byKey(const Key('rentalRequestDetail.accept')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Waktu mulai penawaran sudah lewat.'), findsOneWidget);
    expect(
      find.byKey(const Key('rentalRequestDetail.actionError')),
      findsOneWidget,
    );
  });
}

Future<void> _scrollToActions(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const Key('rentalRequestDetail.content')),
    const Offset(0, -500),
  );
  await tester.pumpAndSettle();
}

Widget _app(AuthService service) {
  return MaterialApp(
    home: RentalRequestDetailScreen(
      rentalRequestId: '64',
      user: const AuthenticatedUser(
        id: '9',
        name: 'Synthetic Owner',
        email: 'owner@example.test',
        role: 'student',
        studentProfile: null,
      ),
      authService: service,
      onBack: () {},
    ),
  );
}

Map<String, dynamic> _detailsResponse({
  String requestStatus = 'negotiating',
  String negotiationStatus = 'pending',
  int proposerId = 10,
  int? respondedBy,
  String? respondedAt,
}) {
  final negotiation = {
    'id': 76,
    'request_id': 64,
    'proposer_id': proposerId,
    'proposed_daily_price': '23000.00',
    'proposed_start_at': '2035-05-10T09:00:00.000000Z',
    'proposed_due_at': '2035-05-11T09:00:00.000000Z',
    'message': 'Pesan tawaran sintetis.',
    'status': negotiationStatus,
    'responded_by': respondedBy,
    'responded_at': respondedAt,
  };
  return {
    'data': {
      'id': 64,
      'item_id': 27,
      'borrower_id': 10,
      'request_message': 'Pesan pengajuan sintetis.',
      'status': requestStatus,
      'cancelled_at': null,
      'created_at': '2035-05-01T10:00:00.000000Z',
      'item': {
        'id': 27,
        'owner_id': 9,
        'category_id': 3,
        'title': 'Tripod Foto',
        'description': 'Tripod sintetis untuk pengujian.',
        'daily_price': '25000.00',
        'item_condition': 'good',
        'condition_notes': 'Kondisi sintetis terawat.',
        'listing_status': 'active',
      },
      'owner': {'id': 9, 'name': 'Synthetic Owner'},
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
