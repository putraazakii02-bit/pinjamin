import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_transaction_detail_screen.dart';

void main() {
  testWidgets('borrower can select, preview, and report a cash payment', (
    tester,
  ) async {
    var detailRequests = 0;
    var paymentHistoryRequests = 0;
    var uploadRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-borrower-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-borrower-token',
        );
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72') {
          detailRequests++;
          return _jsonResponse({
            'data': _transactionJson(
              status: detailRequests == 1
                  ? 'awaiting_payment'
                  : 'awaiting_payment_confirmation',
            ),
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments' &&
            request.method == 'GET') {
          paymentHistoryRequests++;
          return _jsonResponse({
            'data': paymentHistoryRequests == 1
                ? <Object>[]
                : [_paymentJson(method: 'cash', status: 'reported')],
          });
        }
        uploadRequests++;
        expect(request.method, 'POST');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        final multipartBody = String.fromCharCodes(request.bodyBytes);
        expect(multipartBody, contains('name="payment_method"'));
        expect(multipartBody, contains('cash'));
        expect(multipartBody, contains('name="payment_note"'));
        expect(multipartBody, contains('Paid in person'));
        expect(multipartBody, contains('filename="receipt.png"'));
        expect(multipartBody, isNot(contains('name="amount"')));
        return _jsonResponse({
          'data': _paymentJson(method: 'cash', status: 'reported'),
        }, 201);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '10'),
          authService: service,
          onBack: () {},
          pickPaymentProof: () async =>
              PaymentProofFile(name: 'receipt.png', bytes: _onePixelPng),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _scrollToPayments(tester);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.reportForm')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
      findsNothing,
    );
    await tester.enterText(
      find.byKey(const Key('rentalTransactionDetail.payment.note')),
      'Paid in person',
    );
    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.payment.pickProof')),
    );
    await tester.tap(
      find.byKey(const Key('rentalTransactionDetail.payment.pickProof')),
    );
    await tester.pumpAndSettle();
    expect(find.text('receipt.png'), findsOneWidget);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.imagePreview')),
      findsOneWidget,
    );

    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.payment.report')),
    );
    await tester.tap(
      find.byKey(const Key('rentalTransactionDetail.payment.report')),
    );
    await tester.pumpAndSettle();

    expect(uploadRequests, 1);
    expect(detailRequests, 2);
    expect(paymentHistoryRequests, 3);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.91')),
      findsOneWidget,
    );
    expect(find.text('Nominal: Rp 25.500,50'), findsOneWidget);
    expect(find.text('Menunggu konfirmasi'), findsOneWidget);
  });

  testWidgets(
    'only transaction owner sees review actions for reported payment',
    (tester) async {
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-owner-token',
        client: MockClient((request) async {
          if (request.url.path == '/api/rental-transactions/72/extensions') {
            return _jsonResponse({'data': <Object>[]});
          }
          if (request.url.path == '/api/rental-transactions/72') {
            return _jsonResponse({
              'data': _transactionJson(status: 'awaiting_payment_confirmation'),
            });
          }
          return _jsonResponse({
            'data': [_paymentJson(status: 'reported')],
          });
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          home: RentalTransactionDetailScreen(
            transactionId: '72',
            user: _user(id: '8'),
            authService: service,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollToPayments(tester);

      expect(
        find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('rentalTransactionDetail.payment.reject.91')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('rentalTransactionDetail.payment.reportForm')),
        findsNothing,
      );
    },
  );

  testWidgets('payment history shows loading, error, retry, and empty states', (
    tester,
  ) async {
    final pendingHistory = Completer<http.Response>();
    var historyRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-history-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({'data': _transactionJson(status: 'completed')});
        }
        historyRequests++;
        if (historyRequests == 1) {
          return pendingHistory.future;
        }
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '10'),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (
      var index = 0;
      index < 10 && find.text('Tripod Foto').evaluate().isEmpty;
      index++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _scrollToPayments(tester, settle: false);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payments.loading')),
      findsOneWidget,
    );
    pendingHistory.complete(_jsonResponse({'message': 'Unavailable'}, 503));
    await tester.pumpAndSettle();
    await _scrollToPayments(tester);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payments.error')),
      findsOneWidget,
    );
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );
    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.payments.retry')),
    );
    await tester.tap(
      find.byKey(const Key('rentalTransactionDetail.payments.retry')),
    );
    await tester.pumpAndSettle();

    expect(historyRequests, 3);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payments.empty')),
      findsOneWidget,
    );
  });

  testWidgets('borrower and owner see no payment actions when not eligible', (
    tester,
  ) async {
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-ineligible-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({'data': _transactionJson(status: 'completed')});
        }
        return _jsonResponse({
          'data': [_paymentJson(status: 'reported')],
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '10'),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToPayments(tester);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.reportForm')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
      findsNothing,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '99'),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToPayments(tester);
    expect(
      find.byKey(const Key('rentalTransactionDetail.payment.reject.91')),
      findsNothing,
    );
  });

  testWidgets(
    'owner confirm has no payload and reloads transaction and history',
    (tester) async {
      var detailRequests = 0;
      var historyRequests = 0;
      var confirmRequests = 0;
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-confirm-token',
        client: MockClient((request) async {
          if (request.url.path == '/api/rental-transactions/72/extensions') {
            return _jsonResponse({'data': <Object>[]});
          }
          if (request.url.path == '/api/rental-transactions/72') {
            detailRequests++;
            return _jsonResponse({
              'data': _transactionJson(
                status: detailRequests > 1
                    ? 'awaiting_handover'
                    : 'awaiting_payment_confirmation',
              ),
            });
          }
          if (request.url.path == '/api/rental-transactions/72/payments' &&
              request.method == 'GET') {
            historyRequests++;
            return _jsonResponse({
              'data': [
                _paymentJson(
                  status: confirmRequests == 0 ? 'reported' : 'confirmed',
                ),
              ],
            });
          }
          final patch = request;
          confirmRequests++;
          expect(patch.method, 'PATCH');
          expect(patch.url.path, endsWith('/payments/91/confirm'));
          expect(patch.body, isEmpty);
          return _jsonResponse({'data': _paymentJson(status: 'confirmed')});
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          home: RentalTransactionDetailScreen(
            transactionId: '72',
            user: _user(id: '8'),
            authService: service,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollToPayments(tester);
      await _scrollTo(
        tester,
        find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
      );
      await tester.tap(
        find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
      );
      await tester.pumpAndSettle();

      expect(confirmRequests, 1);
      expect(detailRequests, 2);
      expect(historyRequests, 4);
      expect(find.text('Menunggu serah terima'), findsOneWidget);
      expect(find.text('Terkonfirmasi'), findsOneWidget);
    },
  );

  testWidgets('does not reload after payment action completes when disposed', (
    tester,
  ) async {
    final pendingAction = Completer<http.Response>();
    var detailRequests = 0;
    var historyRequests = 0;
    var actionRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-dispose-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72') {
          detailRequests++;
          return _jsonResponse({
            'data': _transactionJson(status: 'awaiting_payment_confirmation'),
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments' &&
            request.method == 'GET') {
          historyRequests++;
          return _jsonResponse({
            'data': [_paymentJson(status: 'reported')],
          });
        }
        actionRequests++;
        expect(request.method, 'PATCH');
        expect(request.url.path, endsWith('/payments/91/confirm'));
        return pendingAction.future;
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '8'),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToPayments(tester);
    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
    );

    await tester.tap(
      find.byKey(const Key('rentalTransactionDetail.payment.confirm.91')),
    );
    await tester.pump();
    expect(actionRequests, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    pendingAction.complete(
      _jsonResponse({'data': _paymentJson(status: 'confirmed')}),
    );
    await tester.pumpAndSettle();

    expect(detailRequests, 1);
    expect(historyRequests, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner reject sends optional note and reloads history', (
    tester,
  ) async {
    var historyRequests = 0;
    var rejectRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-reject-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({
            'data': _transactionJson(
              status: rejectRequests > 0
                  ? 'awaiting_payment'
                  : 'awaiting_payment_confirmation',
            ),
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments' &&
            request.method == 'GET') {
          historyRequests++;
          return _jsonResponse({
            'data': [
              _paymentJson(
                status: rejectRequests == 0 ? 'reported' : 'rejected',
              ),
            ],
          });
        }
        final patch = request;
        rejectRequests++;
        expect(patch.url.path, endsWith('/payments/91/reject'));
        expect(jsonDecode(patch.body), {'rejection_note': 'Image is unclear'});
        return _jsonResponse({'data': _paymentJson(status: 'rejected')});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RentalTransactionDetailScreen(
          transactionId: '72',
          user: _user(id: '8'),
          authService: service,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToPayments(tester);
    await tester.enterText(
      find.byKey(const Key('rentalTransactionDetail.payment.rejectionNote.91')),
      'Image is unclear',
    );
    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.payment.reject.91')),
    );
    await tester.tap(
      find.byKey(const Key('rentalTransactionDetail.payment.reject.91')),
    );
    await tester.pumpAndSettle();

    expect(rejectRequests, 1);
    expect(historyRequests, 3);
    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.text('Catatan penolakan: Image is unclear'), findsOneWidget);
  });
}

Future<void> _scrollToPayments(
  WidgetTester tester, {
  bool settle = true,
}) async {
  await _scrollTo(
    tester,
    find.byKey(const Key('rentalTransactionDetail.payments.title')),
    settle: settle,
  );
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  final list = find.byKey(const Key('rentalTransactionDetail.content'));
  for (var attempt = 0; attempt < 12; attempt++) {
    if (finder.evaluate().isNotEmpty) {
      final listRect = tester.getRect(list);
      final targetRect = tester.getRect(finder);
      if (listRect.contains(targetRect.center)) {
        if (settle) await tester.pumpAndSettle();
        return;
      }
    }
    await tester.drag(list, const Offset(0, -250));
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (settle) await tester.pumpAndSettle();
}

AuthenticatedUser _user({required String id}) => AuthenticatedUser(
  id: id,
  name: 'Synthetic user',
  email: 'user@example.test',
  role: 'student',
  studentProfile: null,
);

Map<String, dynamic> _transactionJson({String status = 'awaiting_payment'}) {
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
    'status': status,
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

Map<String, dynamic> _paymentJson({
  String method = 'bank_transfer',
  String status = 'reported',
}) {
  return {
    'id': 91,
    'transaction_id': 72,
    'extension_id': null,
    'reported_by': 10,
    'payment_method': method,
    'payment_type': 'rental_fee',
    'amount': '25500.50',
    'payment_note': 'Synthetic payment note',
    'payment_status': status,
    'reported_at': '2035-05-10T09:00:00.000000Z',
    'confirmed_by': status == 'confirmed' ? 8 : null,
    'confirmed_at': status == 'confirmed'
        ? '2035-05-10T10:00:00.000000Z'
        : null,
    'rejected_by': status == 'rejected' ? 8 : null,
    'rejected_at': status == 'rejected' ? '2035-05-10T10:00:00.000000Z' : null,
    'rejection_note': status == 'rejected' ? 'Image is unclear' : null,
    'has_proof': false,
    'proof_url': null,
  };
}

http.Response _jsonResponse(Object body, [int statusCode = 200]) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

final Uint8List _onePixelPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=',
  ),
);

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
