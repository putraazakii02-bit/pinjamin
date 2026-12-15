import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/rental_extension_section.dart';
import 'package:pinjamin/screens/rental_transaction_detail_screen.dart';

void main() {
  test('extension service uses API contracts and extension_id mapping', () async {
    final requests = <http.BaseRequest>[];
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-extension-token',
      client: MockClient((request) async {
        requests.add(request);
        expect(
          request.headers['authorization'],
          'Bearer synthetic-extension-token',
        );
        final path = request.url.path;
        if (request.method == 'GET' &&
            path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson()],
          });
        }
        if (request.method == 'GET' &&
            path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({
            'data': [
              _paymentJson(type: 'rental_fee', extensionId: null),
              _paymentJson(id: 702, extensionId: 501),
              _paymentJson(id: 703, extensionId: 502),
            ],
          });
        }
        if (request.method == 'POST' &&
            path == '/api/rental-transactions/72/extensions') {
          final body = jsonDecode(request.body);
          expect(body.keys, ['proposed_due_at']);
          expect(
            DateTime.parse(body['proposed_due_at'] as String).isUtc,
            isTrue,
          );
          return _jsonResponse({'data': _extensionJson(id: 502)}, 201);
        }
        if (request.method == 'PATCH' &&
            path == '/api/rental-transactions/72/extensions/501/accept') {
          expect(request.bodyBytes, isEmpty);
          return _jsonResponse({
            'data': _extensionJson(id: 501, status: 'accepted'),
          });
        }
        if (request.method == 'PATCH' &&
            path == '/api/rental-transactions/72/extensions/501/reject') {
          expect(request.bodyBytes, isEmpty);
          return _jsonResponse({
            'data': _extensionJson(id: 501, status: 'rejected'),
          });
        }
        if (request.method == 'PATCH' &&
            path == '/api/rental-transactions/72/extensions/501/withdraw') {
          expect(request.bodyBytes, isEmpty);
          return _jsonResponse({
            'data': _extensionJson(id: 501, status: 'withdrawn'),
          });
        }
        if (request.method == 'POST' &&
            path == '/api/rental-transactions/72/extensions/501/payments') {
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
          final body = String.fromCharCodes(request.bodyBytes);
          expect(body, contains('name="payment_method"'));
          expect(body, contains('bank_transfer'));
          expect(body, contains('name="payment_note"'));
          expect(body, contains('Extension paid'));
          expect(body, contains('filename="extension-proof.pdf"'));
          expect(body, isNot(contains('name="amount"')));
          return _jsonResponse({
            'data': _paymentJson(id: 704, extensionId: 501, status: 'reported'),
          }, 201);
        }
        if (request.method == 'PATCH' &&
            path ==
                '/api/rental-transactions/72/extensions/501/payments/704/confirm') {
          expect(request.bodyBytes, isEmpty);
          return _jsonResponse({
            'data': _paymentJson(
              id: 704,
              extensionId: 501,
              status: 'confirmed',
            ),
          });
        }
        if (request.method == 'PATCH' &&
            path ==
                '/api/rental-transactions/72/extensions/501/payments/704/reject') {
          final body = jsonDecode(request.body);
          expect(body, {'rejection_note': 'Proof unclear'});
          return _jsonResponse({
            'data': _paymentJson(id: 704, extensionId: 501, status: 'rejected'),
          });
        }
        throw StateError('Unexpected ${request.method} $path');
      }),
    );
    addTearDown(service.close);

    final extensions = await service.loadRentalExtensions('72');
    final extensionPayments = await service.loadRentalExtensionPayments('72');
    expect(extensions.single.id, '501');
    expect(extensionPayments.map((payment) => payment.extensionId), [
      '501',
      '502',
    ]);

    final proposedDueAt = DateTime.utc(2035, 5, 15, 9);
    expect(
      (await service.submitRentalExtension(
        transactionId: '72',
        proposedDueAt: proposedDueAt,
      )).id,
      '502',
    );
    expect(
      (await service.acceptRentalExtension(
        transactionId: '72',
        extensionId: '501',
      )).status,
      'accepted',
    );
    expect(
      (await service.rejectRentalExtension(
        transactionId: '72',
        extensionId: '501',
      )).status,
      'rejected',
    );
    expect(
      (await service.withdrawRentalExtension(
        transactionId: '72',
        extensionId: '501',
      )).status,
      'withdrawn',
    );
    final reportedPayment = await service.reportRentalExtensionPayment(
      transactionId: '72',
      extensionId: '501',
      paymentMethod: 'bank_transfer',
      paymentNote: 'Extension paid',
      proof: PaymentProofFile(
        name: 'extension-proof.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
    );
    expect(reportedPayment.extensionId, '501');
    expect(
      (await service.confirmRentalExtensionPayment(
        transactionId: '72',
        extensionId: '501',
        paymentId: '704',
      )).paymentStatus,
      'confirmed',
    );
    expect(
      (await service.rejectRentalExtensionPayment(
        transactionId: '72',
        extensionId: '501',
        paymentId: '704',
        rejectionNote: ' Proof unclear ',
      )).paymentStatus,
      'rejected',
    );
    expect(requests, hasLength(9));
  });

  test(
    'extension service surfaces authorization and conflict failures',
    () async {
      for (final statusCode in [401, 403, 409]) {
        final service = AuthService(
          baseUrl: 'https://api.example.test/api',
          tokenStore: _MemoryTokenStore()..value = 'synthetic-failure-token',
          client: MockClient((request) async {
            expect(
              request.headers['authorization'],
              'Bearer synthetic-failure-token',
            );
            return _jsonResponse({
              'message': 'Extension state changed.',
            }, statusCode);
          }),
        );
        addTearDown(service.close);

        await expectLater(
          service.acceptRentalExtension(
            transactionId: '72',
            extensionId: '501',
          ),
          throwsA(isA<AuthFailure>()),
        );
      }
    },
  );

  for (final method in const {
    'bank_transfer': 'Transfer bank',
    'other_manual': 'Metode manual lainnya',
  }.entries) {
    testWidgets(
      '${method.key} requires proof before extension payment is sent',
      (tester) async {
        final dueAt = DateTime.now().add(const Duration(days: 2));
        var reportRequests = 0;
        var didReport = false;
        final proof = PaymentProofFile(
          name: 'synthetic-proof.pdf',
          bytes: Uint8List.fromList([1, 2, 3]),
        );
        final service = AuthService(
          baseUrl: 'https://api.example.test/api',
          tokenStore: _MemoryTokenStore()..value = 'synthetic-proof-token',
          client: MockClient((request) async {
            expect(
              request.headers['authorization'],
              'Bearer synthetic-proof-token',
            );
            if (request.method == 'GET' &&
                request.url.path == '/api/rental-transactions/72/extensions') {
              return _jsonResponse({
                'data': [_extensionJson(dueAt: dueAt)],
              });
            }
            if (request.method == 'GET' &&
                request.url.path == '/api/rental-transactions/72/payments') {
              return _jsonResponse({
                'data': didReport
                    ? [_paymentJson(status: 'reported', hasProof: true)]
                    : <Object>[],
              });
            }
            if (request.method == 'POST' &&
                request.url.path ==
                    '/api/rental-transactions/72/extensions/501/payments') {
              reportRequests++;
              expect(
                request.headers['content-type'],
                startsWith('multipart/form-data; boundary='),
              );
              final body = String.fromCharCodes(request.bodyBytes);
              expect(body, contains('name="payment_method"'));
              expect(body, contains(method.key));
              expect(body, contains('filename="synthetic-proof.pdf"'));
              expect(body, isNot(contains('name="amount"')));
              didReport = true;
              return _jsonResponse({
                'data': _paymentJson(status: 'reported', hasProof: true),
              }, 201);
            }
            throw StateError(
              'Unexpected ${request.method} ${request.url.path}',
            );
          }),
        );
        addTearDown(service.close);

        await tester.pumpWidget(
          _testApp(
            service: service,
            user: _user(id: '10'),
            transaction: _transaction(dueAt: dueAt),
            onMutationSuccess: () async {},
            pickPaymentProof: () async => proof,
          ),
        );
        await tester.pumpAndSettle();
        await _tap(tester, const Key('rentalExtension.payment.method.501'));
        await tester.tap(find.text(method.value).last);
        await tester.pumpAndSettle();

        final reportButton = find.byKey(
          const Key('rentalExtension.payment.report.501'),
        );
        expect(tester.widget<FilledButton>(reportButton).onPressed, isNull);
        expect(reportRequests, 0);

        await _tap(tester, const Key('rentalExtension.payment.pickProof.501'));
        expect(find.text('synthetic-proof.pdf'), findsOneWidget);
        expect(tester.widget<FilledButton>(reportButton).onPressed, isNotNull);
        await _tap(tester, const Key('rentalExtension.payment.report.501'));

        expect(reportRequests, 1);
        expect(
          find.byKey(const Key('rentalExtension.payment.701.proof')),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('owner can view extension payment proof before reviewing it', (
    tester,
  ) async {
    final dueAt = DateTime.now().subtract(const Duration(days: 1));
    const proofUrl =
        'https://api.example.test/api/rental-transactions/72/payments/701/proof';
    var proofRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-proof-view-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-proof-view-token',
        );
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({
            'data': _transactionJson(dueAt: dueAt, status: 'overdue'),
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson(dueAt: dueAt, status: 'accepted', id: 501)],
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({
            'data': [
              _paymentJson(
                id: 701,
                status: 'reported',
                hasProof: true,
                proofUrl: proofUrl,
              ),
            ],
          });
        }
        if (request.method == 'GET' && request.url.toString() == proofUrl) {
          proofRequests++;
          expect(request.headers['accept'], 'image/*, application/pdf');
          return http.Response.bytes(
            _onePixelPng,
            200,
            headers: const {'content-type': 'image/png'},
          );
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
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
    expect(
      find.byKey(const Key('rentalExtension.payment.701.proof')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalExtension.payment.confirm.701')),
      findsOneWidget,
    );
    expect(find.text('Nominal: Rp 25.000'), findsOneWidget);

    await _tap(tester, const Key('rentalExtension.payment.701.proof'));
    expect(proofRequests, 1);
    expect(find.text('Bukti pembayaran'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalExtension.payment.confirm.701')),
      findsOneWidget,
    );
  });

  testWidgets(
    'borrower submits due date and refreshes extension, payment, and transaction',
    (tester) async {
      final dueAt = DateTime.now().add(const Duration(days: 2));
      final proposedDueAt = dueAt.add(const Duration(days: 2));
      var extensionHistoryRequests = 0;
      var paymentHistoryRequests = 0;
      var transactionRequests = 0;
      var refreshCallbacks = 0;
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-borrower-token',
        client: MockClient((request) async {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-borrower-token',
          );
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72/extensions') {
            extensionHistoryRequests++;
            return _jsonResponse({
              'data': extensionHistoryRequests == 1
                  ? <Object>[]
                  : [_extensionJson(dueAt: dueAt, status: 'pending')],
            });
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72/payments') {
            paymentHistoryRequests++;
            return _jsonResponse({'data': <Object>[]});
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/rental-transactions/72/extensions') {
            final body = jsonDecode(request.body);
            expect(body.keys, ['proposed_due_at']);
            expect(
              DateTime.parse(body['proposed_due_at'] as String).toUtc(),
              proposedDueAt.toUtc(),
            );
            return _jsonResponse({
              'data': _extensionJson(dueAt: dueAt, status: 'pending'),
            }, 201);
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72') {
            transactionRequests++;
            return _jsonResponse({'data': _transactionJson(dueAt: dueAt)});
          }
          throw StateError('Unexpected ${request.method} ${request.url.path}');
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        _testApp(
          service: service,
          user: _user(id: '10'),
          transaction: _transaction(dueAt: dueAt),
          onMutationSuccess: () async {
            await service.loadRentalTransactionDetails('72');
            refreshCallbacks++;
          },
          pickProposedDueAt: (earliest) async {
            expect(earliest, dueAt.add(const Duration(hours: 24)));
            return proposedDueAt;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('rentalExtension.proposalForm')),
        findsOneWidget,
      );
      await _tap(tester, const Key('rentalExtension.chooseDueAt'));
      await _tap(tester, const Key('rentalExtension.submit'));
      await tester.pumpAndSettle();

      expect(extensionHistoryRequests, 2);
      expect(paymentHistoryRequests, 2);
      expect(transactionRequests, 1);
      expect(refreshCallbacks, 1);
      expect(find.text('Biaya usulan: Rp 25.500,50'), findsOneWidget);
      expect(find.byKey(const Key('rentalExtension.submit')), findsNothing);
    },
  );

  testWidgets('owner can respond to a pending extension while overdue', (
    tester,
  ) async {
    final dueAt = DateTime.now().subtract(const Duration(days: 1));
    var status = 'pending';
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-owner-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-owner-token',
        );
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson(dueAt: dueAt, status: status)],
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({
            'data': _transactionJson(dueAt: dueAt, status: 'overdue'),
          });
        }
        if (request.method == 'PATCH' &&
            request.url.path ==
                '/api/rental-transactions/72/extensions/501/accept') {
          expect(request.bodyBytes, isEmpty);
          status = 'accepted';
          return _jsonResponse({
            'data': _extensionJson(dueAt: dueAt, status: status),
          });
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '8'),
        transaction: _transaction(status: 'overdue', dueAt: dueAt),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalExtension.accept.501')), findsOneWidget);
    await _tap(tester, const Key('rentalExtension.accept.501'));
    await tester.pumpAndSettle();
    expect(find.text('Disetujui pemilik'), findsOneWidget);
    expect(find.text('Diajukan oleh: Synthetic Borrower'), findsOneWidget);
    expect(find.textContaining('Respons Synthetic Owner:'), findsOneWidget);
    expect(find.byKey(const Key('rentalExtension.accept.501')), findsNothing);
  });

  testWidgets(
    'borrower can retry rejected extension payment while overdue using extension_id',
    (tester) async {
      final dueAt = DateTime.now().subtract(const Duration(days: 1));
      var paymentHistoryRequests = 0;
      var reportRequests = 0;
      var didReport = false;
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-overdue-token',
        client: MockClient((request) async {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-overdue-token',
          );
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72/extensions') {
            return _jsonResponse({
              'data': [
                _extensionJson(dueAt: dueAt),
                _extensionJson(id: 502, dueAt: dueAt, status: 'accepted'),
              ],
            });
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72/payments') {
            paymentHistoryRequests++;
            return _jsonResponse({
              'data': [
                _paymentJson(
                  id: 701,
                  extensionId: 501,
                  status: 'rejected',
                  rejectionNote: 'Bukti belum jelas',
                ),
                _paymentJson(id: 702, extensionId: 502, status: 'confirmed'),
                if (didReport)
                  _paymentJson(id: 703, extensionId: 501, status: 'reported'),
              ],
            });
          }
          if (request.method == 'POST' &&
              request.url.path ==
                  '/api/rental-transactions/72/extensions/501/payments') {
            reportRequests++;
            final body = String.fromCharCodes(request.bodyBytes);
            expect(body, contains('name="payment_method"'));
            expect(body, contains('cash'));
            expect(body, contains('name="payment_note"'));
            expect(body, contains('Retry payment'));
            expect(body, isNot(contains('name="amount"')));
            didReport = true;
            return _jsonResponse({
              'data': _paymentJson(
                id: 703,
                extensionId: 501,
                status: 'reported',
              ),
            }, 201);
          }
          if (request.method == 'GET' &&
              request.url.path == '/api/rental-transactions/72') {
            return _jsonResponse({
              'data': _transactionJson(dueAt: dueAt, status: 'overdue'),
            });
          }
          throw StateError('Unexpected ${request.method} ${request.url.path}');
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        _testApp(
          service: service,
          user: _user(id: '10'),
          transaction: _transaction(status: 'overdue', dueAt: dueAt),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran ditolak'), findsOneWidget);
      expect(find.text('Catatan penolakan: Bukti belum jelas'), findsOneWidget);
      expect(
        find.byKey(const Key('rentalExtension.payment.701.proof')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('rentalExtension.payment.reportForm.501')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('rentalExtension.payment.reportForm.502')),
        findsNothing,
      );
      await tester.enterText(
        find.byKey(const Key('rentalExtension.payment.note.501')),
        'Retry payment',
      );
      await _tap(tester, const Key('rentalExtension.payment.report.501'));
      await tester.pumpAndSettle();

      expect(reportRequests, 1);
      expect(paymentHistoryRequests, 2);
      expect(find.text('Menunggu konfirmasi pembayaran'), findsOneWidget);
    },
  );

  testWidgets('409 payment response is shown and can be retried', (
    tester,
  ) async {
    final dueAt = DateTime.now().add(const Duration(days: 2));
    var reportRequests = 0;
    var didReport = false;
    var paymentHistoryRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-conflict-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-conflict-token',
        );
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson(dueAt: dueAt)],
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/payments') {
          paymentHistoryRequests++;
          return _jsonResponse({
            'data': didReport
                ? [_paymentJson(status: 'reported', hasProof: true)]
                : <Object>[],
          });
        }
        if (request.method == 'POST' &&
            request.url.path ==
                '/api/rental-transactions/72/extensions/501/payments') {
          reportRequests++;
          if (reportRequests == 1) {
            return _jsonResponse({'message': 'Payment state changed.'}, 409);
          }
          didReport = true;
          return _jsonResponse({'data': _paymentJson(status: 'reported')}, 201);
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({'data': _transactionJson(dueAt: dueAt)});
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '10'),
        transaction: _transaction(dueAt: dueAt),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, const Key('rentalExtension.payment.report.501'));
    expect(find.text('Payment state changed.'), findsOneWidget);

    await _tap(tester, const Key('rentalExtension.payment.report.501'));
    expect(reportRequests, 2);
    expect(paymentHistoryRequests, 2);
    expect(find.text('Menunggu konfirmasi pembayaran'), findsOneWidget);
  });

  testWidgets('owner confirmation refreshes transaction due date from the API', (
    tester,
  ) async {
    final dueAt = DateTime.now().subtract(const Duration(days: 1));
    final proposedDueAt = dueAt.add(const Duration(days: 2));
    var isConfirmed = false;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-owner-review-token',
      client: MockClient((request) async {
        expect(
          request.headers['authorization'],
          'Bearer synthetic-owner-review-token',
        );
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [
              _extensionJson(
                dueAt: dueAt,
                status: 'accepted',
                proposedDueAt: proposedDueAt,
              ),
            ],
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({
            'data': [
              _paymentJson(
                extensionId: 501,
                status: isConfirmed ? 'confirmed' : 'reported',
              ),
            ],
          });
        }
        if (request.method == 'PATCH' &&
            request.url.path ==
                '/api/rental-transactions/72/extensions/501/payments/701/confirm') {
          expect(request.bodyBytes, isEmpty);
          isConfirmed = true;
          return _jsonResponse({
            'data': _paymentJson(extensionId: 501, status: 'confirmed'),
          });
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/rental-transactions/72') {
          return _jsonResponse({
            'data': _transactionJson(
              dueAt: isConfirmed ? proposedDueAt : dueAt,
              status: isConfirmed ? 'active' : 'overdue',
            ),
          });
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '8'),
        transaction: _transaction(status: 'overdue', dueAt: dueAt),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rentalExtension.payment.confirm.701')),
      findsOneWidget,
    );

    await _tap(tester, const Key('rentalExtension.payment.confirm.701'));
    await tester.pumpAndSettle();

    expect(
      find.text('due:${proposedDueAt.toUtc().toIso8601String()}'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('rentalExtension.payment.confirm.701')),
      findsNothing,
    );
  });

  testWidgets('return pending hides extension and payment actions', (
    tester,
  ) async {
    final dueAt = DateTime.now().add(const Duration(days: 1));
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-return-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson(dueAt: dueAt, status: 'withdrawn')],
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({
            'data': [
              _paymentJson(
                extensionId: 501,
                status: 'rejected',
                rejectionNote: 'Return started',
              ),
            ],
          });
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '10'),
        transaction: _transaction(
          status: 'return_pending_confirmation',
          dueAt: dueAt,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengajuan ditarik'), findsOneWidget);
    expect(find.byKey(const Key('rentalExtension.proposalForm')), findsNothing);
    expect(find.byKey(const Key('rentalExtension.withdraw.501')), findsNothing);
    expect(find.byKey(const Key('rentalExtension.accept.501')), findsNothing);
    expect(
      find.byKey(const Key('rentalExtension.payment.reportForm.501')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('rentalExtension.payment.confirm.701')),
      findsNothing,
    );
  });

  testWidgets('extension history loading error can be retried', (tester) async {
    final responseCompleter = Completer<http.Response>();
    var extensionRequests = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-retry-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          extensionRequests++;
          if (extensionRequests == 1) return responseCompleter.future;
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({'data': <Object>[]});
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '10'),
        transaction: _transaction(),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('rentalExtension.loading')), findsOneWidget);
    responseCompleter.complete(_jsonResponse({'message': 'Unavailable'}, 503));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalExtension.error')), findsOneWidget);

    await _tap(tester, const Key('rentalExtension.retry'));
    await tester.pumpAndSettle();
    expect(extensionRequests, 2);
    expect(find.byKey(const Key('rentalExtension.empty')), findsOneWidget);
  });

  testWidgets('admin and non-participant cannot respond to extension', (
    tester,
  ) async {
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-other-student-token',
      client: MockClient((request) async {
        if (request.url.path == '/api/rental-transactions/72/extensions') {
          return _jsonResponse({
            'data': [_extensionJson()],
          });
        }
        if (request.url.path == '/api/rental-transactions/72/payments') {
          return _jsonResponse({'data': <Object>[]});
        }
        throw StateError('Unexpected ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '999'),
        transaction: _transaction(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalExtension.accept.501')), findsNothing);
    expect(find.byKey(const Key('rentalExtension.reject.501')), findsNothing);
    expect(find.byKey(const Key('rentalExtension.withdraw.501')), findsNothing);

    await tester.pumpWidget(
      _testApp(
        service: service,
        user: _user(id: '8', role: 'admin'),
        transaction: _transaction(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalExtension.accept.501')), findsNothing);
    expect(find.byKey(const Key('rentalExtension.reject.501')), findsNothing);
  });
}

Widget _testApp({
  required AuthService service,
  required AuthenticatedUser user,
  required RentalTransactionDetails transaction,
  Future<void> Function()? onMutationSuccess,
  ExtensionDueAtPicker? pickProposedDueAt,
  Future<PaymentProofFile?> Function()? pickPaymentProof,
  Future<void> Function(RentalPayment payment)? onViewPaymentProof,
}) {
  return MaterialApp(
    home: _ExtensionHarness(
      service: service,
      user: user,
      transaction: transaction,
      onMutationSuccess: onMutationSuccess,
      pickProposedDueAt: pickProposedDueAt,
      pickPaymentProof: pickPaymentProof,
      onViewPaymentProof: onViewPaymentProof,
    ),
  );
}

class _ExtensionHarness extends StatefulWidget {
  const _ExtensionHarness({
    required this.service,
    required this.user,
    required this.transaction,
    this.onMutationSuccess,
    this.pickProposedDueAt,
    this.pickPaymentProof,
    this.onViewPaymentProof,
  });

  final AuthService service;
  final AuthenticatedUser user;
  final RentalTransactionDetails transaction;
  final Future<void> Function()? onMutationSuccess;
  final ExtensionDueAtPicker? pickProposedDueAt;
  final Future<PaymentProofFile?> Function()? pickPaymentProof;
  final Future<void> Function(RentalPayment payment)? onViewPaymentProof;

  @override
  State<_ExtensionHarness> createState() => _ExtensionHarnessState();
}

class _ExtensionHarnessState extends State<_ExtensionHarness> {
  late RentalTransactionDetails _transaction = widget.transaction;

  Future<void> _refresh() async {
    if (widget.onMutationSuccess != null) {
      await widget.onMutationSuccess!();
    } else {
      final transaction = await widget.service.loadRentalTransactionDetails(
        widget.transaction.id,
      );
      if (mounted) setState(() => _transaction = transaction);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        children: [
          Text(
            'due:${_transaction.dueAt.toIso8601String()}',
            key: const Key('testHarness.dueAt'),
          ),
          RentalExtensionSection(
            transaction: _transaction,
            user: widget.user,
            authService: widget.service,
            onMutationSuccess: _refresh,
            pickPaymentProof: widget.pickPaymentProof ?? () async => null,
            onViewPaymentProof:
                widget.onViewPaymentProof ??
                (payment) async {
                  await widget.service.loadRentalPaymentProof(
                    transactionId: widget.transaction.id,
                    payment: payment,
                  );
                },
            pickProposedDueAt: widget.pickProposedDueAt,
          ),
        ],
      ),
    );
  }
}

RentalTransactionDetails _transaction({
  String status = 'active',
  DateTime? dueAt,
}) {
  final due = dueAt ?? DateTime.now().add(const Duration(days: 2));
  return RentalTransactionDetails(
    id: '72',
    requestId: '31',
    acceptedNegotiationId: '41',
    itemId: '51',
    ownerId: '8',
    borrowerId: '10',
    agreedDailyPrice: '12500.00',
    totalPrice: '25000.00',
    startAt: due.subtract(const Duration(days: 2)),
    dueAt: due,
    ownerHandoverConfirmedAt: null,
    borrowerReceivedConfirmedAt: null,
    borrowerReturnedAt: null,
    ownerReturnReceivedAt: null,
    status: status,
    overdueAt: null,
    completedAt: null,
    item: null,
    owner: const RentalRequestParty(id: '8', name: 'Synthetic Owner'),
    borrower: const RentalRequestParty(id: '10', name: 'Synthetic Borrower'),
  );
}

AuthenticatedUser _user({required String id, String role = 'student'}) {
  return AuthenticatedUser(
    id: id,
    name: 'Synthetic User $id',
    email: 'user$id@example.test',
    role: role,
    studentProfile: null,
  );
}

Map<String, dynamic> _extensionJson({
  int id = 501,
  String status = 'accepted',
  DateTime? dueAt,
  DateTime? proposedDueAt,
}) {
  final previousDue = dueAt ?? DateTime.now().add(const Duration(days: 2));
  return {
    'id': id,
    'transaction_id': 72,
    'proposer_id': 10,
    'previous_extension_id': null,
    'previous_due_at': previousDue.toUtc().toIso8601String(),
    'proposed_due_at':
        (proposedDueAt ?? previousDue.add(const Duration(days: 2)))
            .toUtc()
            .toIso8601String(),
    'proposed_fee': '25500.50',
    'message': null,
    'status': status,
    'responded_by': status == 'pending' ? null : 8,
    'responded_at': status == 'pending' ? null : '2035-05-10T09:00:00.000000Z',
    'created_at': '2035-05-09T09:00:00.000000Z',
    'updated_at': '2035-05-10T09:00:00.000000Z',
  };
}

Map<String, dynamic> _paymentJson({
  int id = 701,
  int? extensionId = 501,
  String type = 'extension_fee',
  String status = 'reported',
  String? rejectionNote,
  bool hasProof = false,
  String? proofUrl,
}) {
  return {
    'id': id,
    'transaction_id': 72,
    'extension_id': extensionId,
    'reported_by': 10,
    'payment_method': 'cash',
    'payment_type': type,
    'amount': '25000.00',
    'payment_note': 'Synthetic extension payment note',
    'payment_status': status,
    'reported_at': '2035-05-10T09:00:00.000000Z',
    'confirmed_by': status == 'confirmed' ? 8 : null,
    'confirmed_at': status == 'confirmed'
        ? '2035-05-10T10:00:00.000000Z'
        : null,
    'rejected_by': status == 'rejected' ? 8 : null,
    'rejected_at': status == 'rejected' ? '2035-05-10T10:00:00.000000Z' : null,
    'rejection_note':
        rejectionNote ?? (status == 'rejected' ? 'Unclear' : null),
    'has_proof': hasProof,
    'proof_url':
        proofUrl ??
        (hasProof
            ? 'https://api.example.test/api/rental-transactions/72/payments/$id/proof'
            : null),
  };
}

Map<String, dynamic> _transactionJson({
  required DateTime dueAt,
  String status = 'active',
}) {
  return {
    'id': 72,
    'request_id': 31,
    'accepted_negotiation_id': 41,
    'item_id': 51,
    'owner_id': 8,
    'borrower_id': 10,
    'agreed_daily_price': '12500.00',
    'total_price': '25000.00',
    'start_at': dueAt
        .subtract(const Duration(days: 2))
        .toUtc()
        .toIso8601String(),
    'due_at': dueAt.toUtc().toIso8601String(),
    'owner_handover_confirmed_at': null,
    'borrower_received_confirmed_at': null,
    'borrower_returned_at': null,
    'owner_return_received_at': null,
    'overdue_at': null,
    'completed_at': null,
    'status': status,
    'item': null,
    'owner': {'id': 8, 'name': 'Synthetic Owner'},
    'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
  };
}

Future<void> _tap(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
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
