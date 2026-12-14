import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_transaction_detail_screen.dart';

void main() {
  for (final scenario in _actionScenarios()) {
    testWidgets(
      '${scenario.name} sends an empty authenticated PATCH and reloads detail',
      (tester) async {
        final operations = <String>[];
        var detailRequests = 0;
        final service = _service(
          MockClient((request) async {
            expect(
              request.headers['authorization'],
              'Bearer synthetic-transaction-action-token',
            );
            if (request.method == 'GET' &&
                request.url.path == '/api/rental-transactions/72') {
              operations.add('detail');
              detailRequests++;
              return _jsonResponse({
                'data': detailRequests == 1 ? scenario.before : scenario.after,
              });
            }
            if (request.method == 'GET' &&
                request.url.path == '/api/rental-transactions/72/payments') {
              operations.add('payments');
              return _jsonResponse({'data': <Object>[]});
            }
            if (request.method == 'GET' &&
                request.url.path == '/api/rental-transactions/72/extensions') {
              return _jsonResponse({'data': <Object>[]});
            }

            expect(request.method, 'PATCH');
            expect(request.url.path, scenario.endpoint);
            expect(request.body, isEmpty);
            operations.add('patch');
            return _jsonResponse(_actionResponse(scenario.after));
          }),
        );
        addTearDown(service.close);

        await tester.pumpWidget(_detailApp(service, user: scenario.user));
        await tester.pumpAndSettle();

        await _scrollTo(tester, find.byKey(Key(scenario.buttonKey)));
        expect(find.byKey(Key(scenario.buttonKey)), findsOneWidget);
        await tester.tap(find.byKey(Key(scenario.buttonKey)));
        await tester.pumpAndSettle();

        expect(detailRequests, 2);
        expect(operations, containsAllInOrder(['patch', 'detail']));
        await _scrollToTop(tester);
        expect(find.text(scenario.updatedStatusLabel), findsOneWidget);
        if (scenario.updatedTimestampKey != null) {
          expect(
            find.byKey(Key(scenario.updatedTimestampKey!)),
            findsOneWidget,
          );
        }
        await _scrollTo(tester, find.byKey(Key(scenario.buttonKey)));
        expect(find.byKey(Key(scenario.buttonKey)), findsNothing);
      },
    );
  }

  testWidgets(
    'only exposes actions for the matching student and workflow state',
    (tester) async {
      final scenarios = _visibilityScenarios();
      for (final scenario in scenarios) {
        final service = _service(
          MockClient((request) async {
            expect(request.method, 'GET');
            if (request.url.path == '/api/rental-transactions/72') {
              return _jsonResponse({'data': scenario.transaction});
            }
            if (request.url.path == '/api/rental-transactions/72/extensions') {
              return _jsonResponse({'data': <Object>[]});
            }
            expect(request.url.path, '/api/rental-transactions/72/payments');
            return _jsonResponse({'data': <Object>[]});
          }),
        );

        await tester.pumpWidget(_detailApp(service, user: scenario.user));
        await tester.pumpAndSettle();
        if (scenario.expectedButtonKey != null) {
          await _scrollTo(tester, find.byKey(Key(scenario.expectedButtonKey!)));
        }

        for (final buttonKey in _actionButtonKeys) {
          expect(
            find.byKey(Key(buttonKey)),
            buttonKey == scenario.expectedButtonKey
                ? findsOneWidget
                : findsNothing,
            reason: scenario.name,
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        service.close();
      }
    },
  );

  testWidgets(
    'shows an action error and does not reload detail after a conflict',
    (tester) async {
      var detailRequests = 0;
      final service = _service(
        MockClient((request) async {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-transaction-action-token',
          );
          if (request.url.path == '/api/rental-transactions/72' &&
              request.method == 'GET') {
            detailRequests++;
            return _jsonResponse({'data': _transactionJson()});
          }
          if (request.url.path == '/api/rental-transactions/72/payments') {
            return _jsonResponse({'data': <Object>[]});
          }
          if (request.url.path == '/api/rental-transactions/72/extensions') {
            return _jsonResponse({'data': <Object>[]});
          }
          expect(request.method, 'PATCH');
          expect(
            request.url.path,
            '/api/rental-transactions/72/handover/owner-confirm',
          );
          expect(request.body, isEmpty);
          return _jsonResponse({'message': 'Conflict'}, statusCode: 409);
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(_detailApp(service, user: _user(id: '8')));
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const Key('rentalTransactionDetail.handover.ownerConfirm')),
      );
      await tester.tap(
        find.byKey(const Key('rentalTransactionDetail.handover.ownerConfirm')),
      );
      await tester.pumpAndSettle();

      expect(detailRequests, 1);
      expect(
        find.byKey(const Key('rentalTransactionDetail.actionError')),
        findsOneWidget,
      );
      expect(
        find.text('Permintaan tidak dapat diproses. Coba lagi.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('disables the action while its request is pending', (
    tester,
  ) async {
    final patchResponse = Completer<http.Response>();
    var patchRequests = 0;
    var detailRequests = 0;
    final service = _service(
      MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-transaction-action-token',
        );
        if (request.url.path == '/api/rental-transactions/72' &&
            request.method == 'GET') {
          detailRequests++;
          return _jsonResponse({
            'data': detailRequests == 1
                ? _transactionJson()
                : _transactionJson(
                    ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
                  ),
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({'data': <Object>[]});
        }
        patchRequests++;
        expect(request.method, 'PATCH');
        expect(
          request.url.path,
          '/api/rental-transactions/72/handover/owner-confirm',
        );
        expect(request.body, isEmpty);
        return patchResponse.future;
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_detailApp(service, user: _user(id: '8')));
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const Key('rentalTransactionDetail.handover.ownerConfirm')),
    );
    final actionButton = find.byKey(
      const Key('rentalTransactionDetail.handover.ownerConfirm'),
    );

    await tester.tap(actionButton);
    await tester.pump();

    expect(patchRequests, 1);
    expect(find.text('Memproses...'), findsOneWidget);
    expect(tester.widget<FilledButton>(actionButton).onPressed, isNull);

    patchResponse.complete(
      _jsonResponse(
        _actionResponse(
          _transactionJson(
            ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(patchRequests, 1);
    expect(detailRequests, 2);
  });
}

class _ActionScenario {
  const _ActionScenario({
    required this.name,
    required this.user,
    required this.before,
    required this.after,
    required this.endpoint,
    required this.buttonKey,
    required this.updatedStatusLabel,
    this.updatedTimestampKey,
  });

  final String name;
  final AuthenticatedUser user;
  final Map<String, dynamic> before;
  final Map<String, dynamic> after;
  final String endpoint;
  final String buttonKey;
  final String updatedStatusLabel;
  final String? updatedTimestampKey;
}

class _VisibilityScenario {
  const _VisibilityScenario({
    required this.name,
    required this.user,
    required this.transaction,
    this.expectedButtonKey,
  });

  final String name;
  final AuthenticatedUser user;
  final Map<String, dynamic> transaction;
  final String? expectedButtonKey;
}

const _actionButtonKeys = [
  _ownerHandoverButtonKey,
  _borrowerReceiptButtonKey,
  _borrowerReturnButtonKey,
  _ownerReturnButtonKey,
];
const _ownerHandoverButtonKey = 'rentalTransactionDetail.handover.ownerConfirm';
const _borrowerReceiptButtonKey =
    'rentalTransactionDetail.handover.borrowerConfirm';
const _borrowerReturnButtonKey =
    'rentalTransactionDetail.return.borrowerConfirm';
const _ownerReturnButtonKey = 'rentalTransactionDetail.return.ownerConfirm';

List<_ActionScenario> _actionScenarios() {
  final ownerHandover = _transactionJson();
  final ownerHandoverUpdated = _transactionJson(
    ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
  );
  final borrowerReceipt = _transactionJson(
    ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
  );
  final borrowerReceiptUpdated = _transactionJson(
    ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
    borrowerReceivedConfirmedAt: '2035-05-10T09:05:00.000000Z',
    status: 'active',
  );
  final borrowerReturn = _transactionJson(status: 'active');
  final borrowerReturnUpdated = _transactionJson(
    status: 'return_pending_confirmation',
    borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
  );
  final ownerReturn = _transactionJson(
    status: 'return_pending_confirmation',
    borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
  );
  final ownerReturnUpdated = _transactionJson(
    status: 'completed',
    borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
    ownerReturnReceivedAt: '2035-05-12T09:05:00.000000Z',
  );

  return [
    _ActionScenario(
      name: 'owner confirms handover',
      user: _user(id: '8'),
      before: ownerHandover,
      after: ownerHandoverUpdated,
      endpoint: '/api/rental-transactions/72/handover/owner-confirm',
      buttonKey: _actionButtonKeys[0],
      updatedStatusLabel: 'Menunggu serah terima',
      updatedTimestampKey: 'rentalTransactionDetail.ownerHandoverAt',
    ),
    _ActionScenario(
      name: 'borrower confirms receipt',
      user: _user(id: '10'),
      before: borrowerReceipt,
      after: borrowerReceiptUpdated,
      endpoint: '/api/rental-transactions/72/handover/borrower-confirm',
      buttonKey: _actionButtonKeys[1],
      updatedStatusLabel: 'Sedang dipinjam',
      updatedTimestampKey: 'rentalTransactionDetail.borrowerReceivedAt',
    ),
    _ActionScenario(
      name: 'borrower starts return',
      user: _user(id: '10'),
      before: borrowerReturn,
      after: borrowerReturnUpdated,
      endpoint: '/api/rental-transactions/72/return/borrower-confirm',
      buttonKey: _actionButtonKeys[2],
      updatedStatusLabel: 'Menunggu konfirmasi pengembalian',
      updatedTimestampKey: 'rentalTransactionDetail.borrowerReturnedAt',
    ),
    _ActionScenario(
      name: 'owner confirms returned item',
      user: _user(id: '8'),
      before: ownerReturn,
      after: ownerReturnUpdated,
      endpoint: '/api/rental-transactions/72/return/owner-confirm',
      buttonKey: _actionButtonKeys[3],
      updatedStatusLabel: 'Selesai',
      updatedTimestampKey: 'rentalTransactionDetail.ownerReturnReceivedAt',
    ),
  ];
}

List<_VisibilityScenario> _visibilityScenarios() {
  return [
    _VisibilityScenario(
      name: 'student owner can confirm handover',
      user: _user(id: '8'),
      transaction: _transactionJson(),
      expectedButtonKey: _ownerHandoverButtonKey,
    ),
    _VisibilityScenario(
      name: 'admin owner cannot confirm handover',
      user: _user(id: '8', role: 'admin'),
      transaction: _transactionJson(),
    ),
    _VisibilityScenario(
      name: 'non-owner cannot confirm handover',
      user: _user(id: '99'),
      transaction: _transactionJson(),
    ),
    _VisibilityScenario(
      name: 'owner cannot confirm handover in another status',
      user: _user(id: '8'),
      transaction: _transactionJson(status: 'active'),
    ),
    _VisibilityScenario(
      name: 'owner cannot repeat handover',
      user: _user(id: '8'),
      transaction: _transactionJson(
        ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
      ),
    ),
    _VisibilityScenario(
      name: 'student borrower can confirm receipt after owner',
      user: _user(id: '10'),
      transaction: _transactionJson(
        ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
      ),
      expectedButtonKey: _borrowerReceiptButtonKey,
    ),
    _VisibilityScenario(
      name: 'borrower cannot confirm receipt before owner',
      user: _user(id: '10'),
      transaction: _transactionJson(),
    ),
    _VisibilityScenario(
      name: 'borrower cannot repeat receipt confirmation',
      user: _user(id: '10'),
      transaction: _transactionJson(
        ownerHandoverConfirmedAt: '2035-05-10T09:00:00.000000Z',
        borrowerReceivedConfirmedAt: '2035-05-10T09:05:00.000000Z',
      ),
    ),
    _VisibilityScenario(
      name: 'student borrower can start return from active status',
      user: _user(id: '10'),
      transaction: _transactionJson(status: 'active'),
      expectedButtonKey: _borrowerReturnButtonKey,
    ),
    _VisibilityScenario(
      name: 'student borrower can start return from overdue status',
      user: _user(id: '10'),
      transaction: _transactionJson(status: 'overdue'),
      expectedButtonKey: _borrowerReturnButtonKey,
    ),
    _VisibilityScenario(
      name: 'borrower cannot repeat return',
      user: _user(id: '10'),
      transaction: _transactionJson(
        status: 'active',
        borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
      ),
    ),
    _VisibilityScenario(
      name: 'admin borrower cannot start return',
      user: _user(id: '10', role: 'admin'),
      transaction: _transactionJson(status: 'active'),
    ),
    _VisibilityScenario(
      name: 'student owner can confirm return after borrower starts',
      user: _user(id: '8'),
      transaction: _transactionJson(
        status: 'return_pending_confirmation',
        borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
      ),
      expectedButtonKey: _ownerReturnButtonKey,
    ),
    _VisibilityScenario(
      name: 'owner cannot confirm return before borrower',
      user: _user(id: '8'),
      transaction: _transactionJson(status: 'return_pending_confirmation'),
    ),
    _VisibilityScenario(
      name: 'owner cannot repeat return confirmation',
      user: _user(id: '8'),
      transaction: _transactionJson(
        status: 'return_pending_confirmation',
        borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
        ownerReturnReceivedAt: '2035-05-12T09:05:00.000000Z',
      ),
    ),
    _VisibilityScenario(
      name: 'borrower cannot confirm owner return',
      user: _user(id: '10'),
      transaction: _transactionJson(
        status: 'return_pending_confirmation',
        borrowerReturnedAt: '2035-05-12T09:00:00.000000Z',
      ),
    ),
  ];
}

Map<String, dynamic> _transactionJson({
  String status = 'awaiting_handover',
  String? ownerHandoverConfirmedAt,
  String? borrowerReceivedConfirmedAt,
  String? borrowerReturnedAt,
  String? ownerReturnReceivedAt,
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
    'borrower_returned_at': borrowerReturnedAt,
    'owner_return_received_at': ownerReturnReceivedAt,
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
  };
}

Map<String, dynamic> _actionResponse(Map<String, dynamic> transaction) {
  return {
    'message': 'Action accepted.',
    'data': {
      for (final key in [
        'id',
        'request_id',
        'accepted_negotiation_id',
        'item_id',
        'owner_id',
        'borrower_id',
        'agreed_daily_price',
        'total_price',
        'start_at',
        'due_at',
        'owner_handover_confirmed_at',
        'borrower_received_confirmed_at',
        'borrower_returned_at',
        'owner_return_received_at',
        'status',
      ])
        key: transaction[key],
    },
  };
}

Widget _detailApp(AuthService service, {required AuthenticatedUser user}) {
  return MaterialApp(
    home: RentalTransactionDetailScreen(
      transactionId: '72',
      user: user,
      authService: service,
      onBack: () {},
    ),
  );
}

AuthService _service(http.Client client) {
  return AuthService(
    baseUrl: 'http://localhost:8000/api',
    tokenStore: _MemoryTokenStore()
      ..value = 'synthetic-transaction-action-token',
    client: client,
  );
}

AuthenticatedUser _user({required String id, String role = 'student'}) {
  return AuthenticatedUser(
    id: id,
    name: 'Synthetic User',
    email: 'user@example.test',
    role: role,
    studentProfile: null,
  );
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

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final list = find.byKey(const Key('rentalTransactionDetail.content'));
  for (var attempt = 0; attempt < 12; attempt++) {
    if (finder.evaluate().isNotEmpty) {
      final listRect = tester.getRect(list);
      final targetRect = tester.getRect(finder);
      if (listRect.contains(targetRect.center)) {
        await tester.pumpAndSettle();
        return;
      }
    }
    await tester.drag(list, const Offset(0, -250));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final list = find.byKey(const Key('rentalTransactionDetail.content'));
  for (var attempt = 0; attempt < 12; attempt++) {
    await tester.drag(list, const Offset(0, 350));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}
