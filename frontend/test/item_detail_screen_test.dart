import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/item_detail_screen.dart';

void main() {
  testWidgets('shows a loading state then retries a 404 detail request', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    var requestCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _DetailTokenStore(),
      client: MockClient((request) async {
        requestCount++;
        expect(request.method, 'GET');
        expect(request.url.path, '/api/items/27');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-detail-token',
        );
        if (requestCount == 1) return firstResponse.future;
        return _jsonResponse(_itemDetailResponse());
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          itemId: '27',
          user: _studentUser(),
          authService: service,
          onBack: () {},
        ),
      ),
    );

    expect(find.bySemanticsLabel('Memuat detail barang'), findsOneWidget);

    firstResponse.complete(
      _jsonResponse({'message': 'No resource details.'}, statusCode: 404),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('itemDetail.error')), findsOneWidget);
    expect(find.text('Detail barang tidak dapat ditampilkan.'), findsOneWidget);
    expect(find.textContaining('No resource details'), findsNothing);

    await tester.tap(find.byKey(const Key('itemDetail.retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('itemDetail.title')), findsOneWidget);
    expect(find.text('Kamera Analog'), findsOneWidget);
    expect(find.text('Rp 25.000 / hari'), findsOneWidget);
    expect(requestCount, 2);
  });

  testWidgets('submits an editable-price request and shows the sent summary', (
    tester,
  ) async {
    final now = DateTime(2035, 5, 10, 9);
    final requests = <http.Request>[];
    var returnedToCatalog = false;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _DetailTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        expect(
          request.headers['authorization'],
          'Bearer synthetic-detail-token',
        );
        if (request.method == 'GET') {
          expect(request.url.path, '/api/items/27');
          return _jsonResponse(_itemDetailResponse());
        }

        expect(request.method, 'POST');
        expect(request.url.path, '/api/items/27/rental-requests');
        return _jsonResponse({
          'data': {'id': 64, 'status': 'pending'},
        }, statusCode: 201);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          itemId: '27',
          user: _studentUser(),
          authService: service,
          onBack: () => returnedToCatalog = true,
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.open')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.open')));
    await tester.pumpAndSettle();

    final priceField = tester.widget<TextField>(
      find.byKey(const Key('itemDetail.request.price')),
    );
    expect(priceField.controller?.text, '25000.00');
    await tester.enterText(
      find.byKey(const Key('itemDetail.request.price')),
      '42.75',
    );
    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.submit')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Pengajuan terkirim, menunggu respons pemilik.'),
      findsOneWidget,
    );
    expect(find.text('Harga tawaran: Rp 42.75 / hari'), findsOneWidget);
    expect(find.text('Mulai: 10/05/2035 09:01'), findsOneWidget);
    expect(find.text('Selesai: 11/05/2035 09:01'), findsOneWidget);
    final request = requests.singleWhere((request) => request.method == 'POST');
    final payload = jsonDecode(request.body) as Map<String, dynamic>;
    expect(payload.keys.toSet(), {
      'proposed_daily_price',
      'proposed_start_at',
      'proposed_due_at',
    });
    expect(payload['proposed_daily_price'], '42.75');
    expect(payload['proposed_start_at'], endsWith('Z'));
    expect(payload['proposed_due_at'], endsWith('Z'));
    final startAt = DateTime.parse(payload['proposed_start_at'] as String);
    final dueAt = DateTime.parse(payload['proposed_due_at'] as String);
    expect(dueAt.difference(startAt), const Duration(hours: 24));

    await tester.tap(find.byKey(const Key('itemDetail.request.success.back')));
    expect(returnedToCatalog, isTrue);
  });

  testWidgets('revalidates a start time that passed while the form was open', (
    tester,
  ) async {
    var now = DateTime(2035, 5, 10, 9);
    var postCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _DetailTokenStore(),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return _jsonResponse(_itemDetailResponse());
        }
        postCount++;
        return _jsonResponse({
          'data': {'id': 64},
        }, statusCode: 201);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          itemId: '27',
          user: _studentUser(),
          authService: service,
          onBack: () {},
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.open')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.open')));
    await tester.pumpAndSettle();
    now = now.add(const Duration(minutes: 2));
    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.submit')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Waktu mulai harus sekarang atau waktu mendatang.'),
      findsOneWidget,
    );
    expect(postCount, 0);
  });

  testWidgets('validates rental prices against the API limits', (tester) async {
    var postCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _DetailTokenStore(),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return _jsonResponse(_itemDetailResponse());
        }
        postCount++;
        return _jsonResponse({
          'data': {'id': 64},
        }, statusCode: 201);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          itemId: '27',
          user: _studentUser(),
          authService: service,
          onBack: () {},
          clock: () => DateTime(2035, 5, 10, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.open')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.open')));
    await tester.pumpAndSettle();

    final priceField = find.byKey(const Key('itemDetail.request.price'));
    final submitButton = find.byKey(const Key('itemDetail.request.submit'));
    await tester.enterText(priceField, '0');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text('Harga tawaran harus lebih dari 0.'), findsOneWidget);

    await tester.enterText(priceField, '12.345');
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Masukkan harga lebih dari 0 dengan maksimal 2 angka desimal.'),
      findsOneWidget,
    );

    await tester.enterText(priceField, '10000000000.00');
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text('Harga tawaran melebihi batas maksimum.'), findsOneWidget);
    expect(postCount, 0);
  });

  testWidgets('shows validation and conflict messages returned by the API', (
    tester,
  ) async {
    var postCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _DetailTokenStore(),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return _jsonResponse(_itemDetailResponse());
        }

        postCount++;
        if (postCount == 1) {
          return _jsonResponse({
            'message': 'The given data was invalid.',
            'errors': {
              'proposed_due_at': ['Durasi peminjaman minimal 24 jam penuh.'],
            },
          }, statusCode: 422);
        }

        return _jsonResponse({
          'message': 'Anda masih memiliki permintaan aktif untuk barang ini.',
        }, statusCode: 409);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          itemId: '27',
          user: _studentUser(),
          authService: service,
          onBack: () {},
          clock: () => DateTime(2035, 5, 10, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.open')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.open')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('itemDetail.request.submit')),
    );
    await tester.tap(find.byKey(const Key('itemDetail.request.submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Durasi peminjaman minimal 24 jam penuh.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('itemDetail.request.submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Anda masih memiliki permintaan aktif untuk barang ini.'),
      findsOneWidget,
    );
    expect(postCount, 2);
  });

  testWidgets('hides the request form for admins and the item owner', (
    tester,
  ) async {
    for (final user in [
      _studentUser(id: '8'),
      _studentUser(id: '9', role: 'admin'),
    ]) {
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _DetailTokenStore(),
        client: MockClient((_) async => _jsonResponse(_itemDetailResponse())),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            itemId: '27',
            user: user,
            authService: service,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('itemDetail.request.open')), findsNothing);
    }
  });

  test('validates start time and accepts a period of exactly 24 hours', () {
    final now = DateTime.utc(2035, 5, 10, 9);
    final exactlyNowDueAt = now.add(const Duration(hours: 24));
    expect(
      rentalRequestDateError(startAt: now, dueAt: exactlyNowDueAt, now: now),
      isNull,
    );
    expect(
      rentalRequestDateError(
        startAt: now.add(const Duration(seconds: 1)),
        dueAt: now.add(const Duration(hours: 24, seconds: 1)),
        now: now,
      ),
      isNull,
    );
    expect(
      rentalRequestDateError(
        startAt: now,
        dueAt: now.add(const Duration(hours: 23, minutes: 59)),
        now: now,
      ),
      'Durasi peminjaman minimal 24 jam penuh.',
    );
    expect(
      rentalRequestDateError(
        startAt: now.subtract(const Duration(seconds: 1)),
        dueAt: exactlyNowDueAt,
        now: now,
      ),
      'Waktu mulai harus sekarang atau waktu mendatang.',
    );
  });
}

Map<String, dynamic> _itemDetailResponse() {
  return {
    'data': {
      'id': 27,
      'owner_id': 8,
      'category_id': 3,
      'title': 'Kamera Analog',
      'description': 'Kamera untuk kebutuhan fotografi.',
      'daily_price': '25000.00',
      'item_condition': 'like_new',
      'condition_notes': null,
      'listing_status': 'active',
      'created_at': '2026-12-10T09:00:00.000000Z',
      'updated_at': '2026-12-10T09:00:00.000000Z',
      'images': <Object>[],
    },
  };
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

class _DetailTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => 'synthetic-detail-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}

AuthenticatedUser _studentUser({String id = '9', String role = 'student'}) {
  return AuthenticatedUser(
    id: id,
    name: 'Synthetic Student',
    email: 'student@example.test',
    role: role,
    studentProfile: null,
  );
}
