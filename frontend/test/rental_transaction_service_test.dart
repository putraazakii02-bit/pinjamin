import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinjamin/auth/auth_service.dart';

void main() {
  test(
    'loads both transaction lists with bearer auth and parses resources',
    () async {
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-transaction-token',
        client: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-transaction-token',
          );
          expect(
            request.url.path,
            anyOf(
              '/api/my/rental-transactions',
              '/api/incoming/rental-transactions',
            ),
          );
          return _jsonResponse({
            'data': [_transactionJson()],
          });
        }),
      );
      addTearDown(service.close);

      final borrowerTransactions = await service.loadMyRentalTransactions();
      final ownerTransactions = await service.loadIncomingRentalTransactions();

      expect(requests, hasLength(2));
      expect(requests[0].url.path, '/api/my/rental-transactions');
      expect(requests[1].url.path, '/api/incoming/rental-transactions');
      for (final transaction in [
        borrowerTransactions.single,
        ownerTransactions.single,
      ]) {
        expect(transaction.id, '72');
        expect(transaction.requestId, '64');
        expect(transaction.acceptedNegotiationId, '76');
        expect(transaction.itemId, '27');
        expect(transaction.ownerId, '8');
        expect(transaction.borrowerId, '10');
        expect(transaction.agreedDailyPrice, '25000.00');
        expect(transaction.totalPrice, '50000.00');
        expect(transaction.startAt, DateTime.utc(2035, 5, 10, 9));
        expect(transaction.dueAt, DateTime.utc(2035, 5, 12, 9));
        expect(transaction.status, 'awaiting_payment');
        expect(transaction.completedAt, isNull);
        expect(transaction.item?.title, 'Tripod Foto');
        expect(transaction.item?.images, isEmpty);
        expect(transaction.owner?.name, 'Synthetic Owner');
        expect(transaction.borrower?.name, 'Synthetic Borrower');
      }
    },
  );

  test(
    'loads transaction detail with bearer auth and parses available timestamps',
    () async {
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-detail-token',
        client: MockClient((request) async {
          requests.add(request);
          return _jsonResponse({
            'data': _transactionJson(
              status: 'active',
              ownerHandoverConfirmedAt: '2035-05-10T08:50:00.000000Z',
              borrowerReceivedConfirmedAt: '2035-05-10T09:00:00.000000Z',
              overdueAt: '2035-05-12T09:01:00.000000Z',
            ),
          });
        }),
      );
      addTearDown(service.close);

      final transaction = await service.loadRentalTransactionDetails('72');

      expect(requests, hasLength(1));
      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/rental-transactions/72');
      expect(
        requests.single.headers['authorization'],
        'Bearer synthetic-detail-token',
      );
      expect(transaction.status, 'active');
      expect(
        transaction.ownerHandoverConfirmedAt,
        DateTime.utc(2035, 5, 10, 8, 50),
      );
      expect(
        transaction.borrowerReceivedConfirmedAt,
        DateTime.utc(2035, 5, 10, 9),
      );
      expect(transaction.overdueAt, DateTime.utc(2035, 5, 12, 9, 1));
      expect(transaction.completedAt, isNull);
    },
  );

  test('reports transaction detail request failures', () async {
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-detail-token',
      client: MockClient(
        (request) async => _jsonResponse({'message': 'Unavailable'}, 404),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.loadRentalTransactionDetails('404'),
      throwsA(isA<AuthFailure>()),
    );
  });
}

Map<String, dynamic> _transactionJson({
  String status = 'awaiting_payment',
  String? ownerHandoverConfirmedAt,
  String? borrowerReceivedConfirmedAt,
  String? overdueAt,
}) {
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
    'owner_handover_confirmed_at': ownerHandoverConfirmedAt,
    'borrower_received_confirmed_at': borrowerReceivedConfirmedAt,
    'borrower_returned_at': null,
    'owner_return_received_at': null,
    'status': status,
    'overdue_at': overdueAt,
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
    'rental_request': {
      'id': 64,
      'item_id': 27,
      'borrower_id': 10,
      'request_message': null,
      'status': 'accepted',
      'cancelled_at': null,
      'created_at': '2035-05-01T09:00:00.000000Z',
    },
    'accepted_negotiation': {
      'id': 76,
      'request_id': 64,
      'proposer_id': 10,
      'proposed_daily_price': '25000.00',
      'proposed_start_at': '2035-05-10T09:00:00.000000Z',
      'proposed_due_at': '2035-05-12T09:00:00.000000Z',
      'message': null,
      'status': 'accepted',
      'responded_by': 8,
      'responded_at': '2035-05-01T10:00:00.000000Z',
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
