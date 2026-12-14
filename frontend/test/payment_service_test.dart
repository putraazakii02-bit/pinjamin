import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinjamin/auth/auth_service.dart';

void main() {
  test('loads only rental_fee payments with bearer authentication', () async {
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-payment-token',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/rental-transactions/72/payments');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-payment-token',
        );
        return _jsonResponse({
          'data': [
            _paymentJson(),
            {'payment_type': 'extension_fee'},
          ],
        });
      }),
    );
    addTearDown(service.close);

    final payments = await service.loadRentalFeePayments('72');

    expect(payments, hasLength(1));
    expect(payments.single.paymentType, 'rental_fee');
    expect(payments.single.paymentStatus, 'reported');
    expect(payments.single.paymentMethod, 'bank_transfer');
    expect(payments.single.amount, '25000.00');
    expect(payments.single.paymentNote, 'Synthetic note');
    expect(payments.single.reportedAt, DateTime.utc(2035, 5, 10, 9));
    expect(payments.single.hasProof, isTrue);
  });

  test(
    'reports multipart proof without amount and with bearer token',
    () async {
      final requests = <http.BaseRequest>[];
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-upload-token',
        client: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'POST');
          expect(request.url.path, '/api/rental-transactions/72/payments');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-upload-token',
          );
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
          final multipartBody = String.fromCharCodes(request.bodyBytes);
          expect(multipartBody, contains('name="payment_method"'));
          expect(multipartBody, contains('bank_transfer'));
          expect(multipartBody, contains('name="payment_note"'));
          expect(multipartBody, contains('Transfer reference'));
          expect(multipartBody, contains('name="proof"'));
          expect(multipartBody, contains('filename="receipt.pdf"'));
          expect(multipartBody, isNot(contains('name="amount"')));
          return _jsonResponse({'data': _paymentJson()}, 201);
        }),
      );
      addTearDown(service.close);

      final payment = await service.reportRentalFeePayment(
        transactionId: '72',
        paymentMethod: 'bank_transfer',
        paymentNote: ' Transfer reference ',
        proof: PaymentProofFile(
          name: 'receipt.pdf',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      );

      expect(requests, hasLength(1));
      expect(payment.paymentType, 'rental_fee');
    },
  );

  test(
    'cash proof is optional while manual payment proof is required',
    () async {
      var requestCount = 0;
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-cash-token',
        client: MockClient((request) async {
          requestCount++;
          final multipartBody = String.fromCharCodes(request.bodyBytes);
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
          expect(multipartBody, contains('name="payment_method"'));
          expect(multipartBody, contains('cash'));
          expect(multipartBody, isNot(contains('name="proof"')));
          expect(multipartBody, isNot(contains('name="amount"')));
          return _jsonResponse({'data': _paymentJson(method: 'cash')}, 201);
        }),
      );
      addTearDown(service.close);

      await service.reportRentalFeePayment(
        transactionId: '72',
        paymentMethod: 'cash',
      );
      await expectLater(
        service.reportRentalFeePayment(
          transactionId: '72',
          paymentMethod: 'other_manual',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.message,
            'message',
            'Pilih bukti pembayaran terlebih dahulu.',
          ),
        ),
      );
      expect(requestCount, 1);
    },
  );

  test(
    'rejects unsupported and over-limit proof files before upload',
    () async {
      var requestCount = 0;
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-file-token',
        client: MockClient((request) async {
          requestCount++;
          return _jsonResponse({'data': _paymentJson()}, 201);
        }),
      );
      addTearDown(service.close);

      for (final proof in [
        PaymentProofFile(name: 'receipt.txt', bytes: Uint8List(1)),
        PaymentProofFile(
          name: 'receipt.pdf',
          bytes: Uint8List(5 * 1024 * 1024 + 1),
        ),
      ]) {
        await expectLater(
          service.reportRentalFeePayment(
            transactionId: '72',
            paymentMethod: 'cash',
            proof: proof,
          ),
          throwsA(isA<AuthFailure>()),
        );
      }
      expect(requestCount, 0);
    },
  );

  test('confirms without a payload and rejects with optional note', () async {
    final requests = <http.Request>[];
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-review-token',
      client: MockClient((request) async {
        final jsonRequest = request;
        requests.add(jsonRequest);
        expect(
          jsonRequest.headers['authorization'],
          'Bearer synthetic-review-token',
        );
        return _jsonResponse({
          'data': _paymentJson(
            status: jsonRequest.url.path.endsWith('/confirm')
                ? 'confirmed'
                : 'rejected',
          ),
        });
      }),
    );
    addTearDown(service.close);

    await service.confirmRentalFeePayment(transactionId: '72', paymentId: '91');
    await service.rejectRentalFeePayment(
      transactionId: '72',
      paymentId: '91',
      rejectionNote: ' Unclear proof ',
    );
    await service.rejectRentalFeePayment(transactionId: '72', paymentId: '91');

    expect(requests, hasLength(3));
    expect(requests.first.method, 'PATCH');
    expect(
      requests.first.url.path,
      '/api/rental-transactions/72/payments/91/confirm',
    );
    expect(requests.first.body, isEmpty);
    expect(
      requests.last.url.path,
      '/api/rental-transactions/72/payments/91/reject',
    );
    expect(jsonDecode(requests[1].body), {'rejection_note': 'Unclear proof'});
    expect(requests.last.body, isEmpty);
  });

  test('loads a same-origin proof without following redirects', () async {
    final requests = <http.Request>[];
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-proof-token',
      client: MockClient((request) async {
        requests.add(request);
        expect(request.followRedirects, isFalse);
        expect(
          request.headers['authorization'],
          'Bearer synthetic-proof-token',
        );
        return http.Response(
          'image-bytes',
          200,
          headers: const {'content-type': 'image/jpeg'},
        );
      }),
    );
    addTearDown(service.close);

    final proof = await service.loadRentalPaymentProof(
      transactionId: '72',
      payment: RentalPayment.fromApiJson(_paymentJson()),
    );

    expect(requests, hasLength(1));
    expect(
      requests.single.url.path,
      '/api/rental-transactions/72/payments/91/proof',
    );
    expect(proof.contentType, 'image/jpeg');
    expect(proof.bytes, utf8.encode('image-bytes'));
  });

  test('rejects cross-origin proof URL without sending a request', () async {
    var requestCount = 0;
    final service = AuthService(
      baseUrl: 'https://api.example.test/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-proof-token',
      client: MockClient((request) async {
        requestCount++;
        return http.Response('', 200);
      }),
    );
    addTearDown(service.close);

    for (final url in [
      'https://other.example.test/api/rental-transactions/72/payments/91/proof',
      'http://api.example.test/api/rental-transactions/72/payments/91/proof',
      'https://api.example.test:8443/api/rental-transactions/72/payments/91/proof',
    ]) {
      await expectLater(
        service.loadRentalPaymentProof(
          transactionId: '72',
          payment: RentalPayment.fromApiJson(_paymentJson(proofUrl: url)),
        ),
        throwsA(isA<AuthFailure>()),
      );
    }
    expect(requestCount, 0);
  });

  test(
    'does not forward the token when the proof endpoint redirects',
    () async {
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'https://api.example.test/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-proof-token',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            '',
            302,
            headers: const {'location': 'https://other.example.test/proof'},
          );
        }),
      );
      addTearDown(service.close);

      await expectLater(
        service.loadRentalPaymentProof(
          transactionId: '72',
          payment: RentalPayment.fromApiJson(_paymentJson()),
        ),
        throwsA(isA<AuthFailure>()),
      );
      expect(requests, hasLength(1));
      expect(requests.single.followRedirects, isFalse);
      expect(
        requests.single.headers['authorization'],
        'Bearer synthetic-proof-token',
      );
    },
  );

  test(
    'maps payment authorization, conflict, not-found, and validation errors',
    () async {
      for (final entry in {
        401: 'Sesi tidak valid. Silakan masuk kembali.',
        403: 'Only a transaction party.',
        404: 'Informasi pembayaran tidak dapat ditampilkan. Coba lagi.',
        409: 'Payment is no longer reported.',
        422: 'The proof field is required.',
      }.entries) {
        final service = AuthService(
          baseUrl: 'https://api.example.test/api',
          tokenStore: _MemoryTokenStore()..value = 'synthetic-error-token',
          client: MockClient(
            (request) async => _jsonResponse({
              'message': entry.key == 422
                  ? 'The given data was invalid.'
                  : entry.value,
              if (entry.key == 422)
                'errors': {
                  'proof': ['The proof field is required.'],
                },
            }, entry.key),
          ),
        );
        addTearDown(service.close);

        await expectLater(
          service.confirmRentalFeePayment(transactionId: '72', paymentId: '91'),
          throwsA(
            isA<AuthFailure>().having(
              (failure) => failure.message,
              'message',
              entry.value,
            ),
          ),
        );
      }
    },
  );
}

Map<String, dynamic> _paymentJson({
  String status = 'reported',
  String method = 'bank_transfer',
  String? proofUrl,
}) {
  return {
    'id': 91,
    'transaction_id': 72,
    'extension_id': null,
    'reported_by': 10,
    'payment_method': method,
    'payment_type': 'rental_fee',
    'amount': '25000.00',
    'payment_note': 'Synthetic note',
    'payment_status': status,
    'reported_at': '2035-05-10T09:00:00.000000Z',
    'confirmed_by': status == 'confirmed' ? 8 : null,
    'confirmed_at': status == 'confirmed'
        ? '2035-05-10T10:00:00.000000Z'
        : null,
    'rejected_by': status == 'rejected' ? 8 : null,
    'rejected_at': status == 'rejected' ? '2035-05-10T10:00:00.000000Z' : null,
    'rejection_note': status == 'rejected' ? 'Unclear proof' : null,
    'has_proof': true,
    'proof_url':
        proofUrl ??
        'https://api.example.test/api/rental-transactions/72/payments/91/proof',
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
