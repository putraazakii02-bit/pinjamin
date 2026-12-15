// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/main.dart';

void main() {
  testWidgets('logs in to the catalog and can open the profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: WidgetMemoryTokenStore(),
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          return _jsonResponse({
            'message': 'Login berhasil.',
            'token': 'synthetic-widget-token',
            'token_type': 'Bearer',
            'user': {
              'id': 9,
              'name': 'Test User',
              'email': 'test@example.test',
            },
          });
        }

        if (request.url.path == '/api/user') {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _jsonResponse({
            'id': 9,
            'name': 'Test User',
            'email': 'test@example.test',
            'role': 'student',
            'student_profile': {
              'user_id': 9,
              'nim': 'NIM-WIDGET-09',
              'university_name': 'Universitas Widget',
              'study_program': 'Desain Produk',
              'whatsapp_number': '081234567890',
              'profile_photo_path': null,
            },
          });
        }

        if (request.url.path == '/api/items/27') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _itemDetailResponse();
        }

        if (request.url.path == '/api/items') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _catalogResponse();
        }

        if (request.url.path == '/api/my/rental-requests') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _rentalRequestsResponse(id: 64);
        }

        if (request.url.path == '/api/incoming/rental-requests') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _rentalRequestsResponse(id: 65);
        }

        if (request.url.path == '/api/rental-requests/65') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-widget-token',
          );
          return _rentalRequestDetailResponse();
        }

        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MyApp(authService: service));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byKey(const Key('login.email')), findsOneWidget);
    expect(find.byKey(const Key('login.password')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login.email')),
      'test@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('login.password')),
      'synthetic-password',
    );
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Jelajahi barang'), findsOneWidget);
    expect(find.text('Kamera Analog'), findsOneWidget);
    expect(find.byKey(const Key('catalog.bottomNavigation')), findsOneWidget);
    expect(find.byKey(const Key('catalog.profile')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.item.27.open')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('itemDetail.title')), findsOneWidget);
    expect(find.text('Kamera Analog'), findsOneWidget);
    expect(find.text('Lensa bersih.'), findsOneWidget);
    expect(find.text('Test User'), findsNothing);
    expect(find.byKey(const Key('catalog.profile')), findsNothing);

    await tester.tap(find.byKey(const Key('itemDetail.back')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Jelajahi barang'), findsOneWidget);
    expect(find.text('Kamera Analog'), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.profile')));
    await tester.pump();

    expect(find.text('Profil berhasil dimuat'), findsOneWidget);
    expect(find.text('Test User'), findsOneWidget);
    expect(find.text('Universitas Widget'), findsOneWidget);
    expect(find.byKey(const Key('profile.logout')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile.back')));
    await tester.pump();
    expect(find.text('Jelajahi barang'), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.rentalRequests')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Pengajuan'), findsOneWidget);
    expect(find.text('Tripod Foto'), findsOneWidget);
    expect(find.text('Synthetic Owner'), findsOneWidget);
    expect(
      find.byKey(const Key('rentalRequests.request.64.status')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('rentalRequests.tab.incoming')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Synthetic Borrower'), findsOneWidget);
    expect(
      find.text('Negosiasi terakhir: Rp 23000.00 / hari · Menunggu respons'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('rentalRequests.request.65.open')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalRequestDetail.title')), findsOneWidget);
    expect(find.text('Tripod Foto'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('rentalRequestDetail.content')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rentalRequestDetail.accept')), findsOneWidget);

    await tester.tap(find.byKey(const Key('rentalRequestDetail.back')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Pengajuan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rentalRequests.back')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Jelajahi barang'), findsOneWidget);
    expect(find.byKey(const Key('catalog.rentalRequests')), findsOneWidget);
  });

  testWidgets('creates an account and displays the returned profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requestPaths = <String>[];
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: WidgetMemoryTokenStore(),
      client: MockClient((request) async {
        requestPaths.add(request.url.path);
        if (request.url.path == '/api/auth/register') {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {
            'name': 'Synthetic Student',
            'email': 'new-student@example.test',
            'password': 'synthetic-password',
            'password_confirmation': 'synthetic-password',
            'nim': 'NIM-WIDGET-12',
            'university_name': 'Universitas Widget',
            'study_program': 'Desain Produk',
            'whatsapp_number': '081234567890',
          });
          return _jsonResponse({
            'message': 'Registrasi berhasil.',
            'token': 'synthetic-registration-token',
            'token_type': 'Bearer',
            'user': {
              'id': 12,
              'name': 'Synthetic Student',
              'email': 'new-student@example.test',
            },
            'student_profile': {
              'user_id': 12,
              'nim': 'NIM-WIDGET-12',
              'university_name': 'Universitas Widget',
              'study_program': 'Desain Produk',
              'whatsapp_number': '081234567890',
              'profile_photo_path': null,
            },
          }, statusCode: 201);
        }

        expect(request.url.path, '/api/items');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-registration-token',
        );
        return _catalogResponse();
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MyApp(authService: service));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const Key('login.mode_toggle')));
    await tester.pump();

    expect(find.text('Buat akun mahasiswa'), findsOneWidget);
    expect(find.byKey(const Key('register.name')), findsOneWidget);
    expect(find.byKey(const Key('register.nim')), findsOneWidget);
    expect(
      find.byKey(const Key('register.password_confirmation')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('register.name')),
      'Synthetic Student',
    );
    await tester.enterText(
      find.byKey(const Key('register.email')),
      'new-student@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('register.nim')),
      'NIM-WIDGET-12',
    );
    await tester.enterText(
      find.byKey(const Key('register.university')),
      'Universitas Widget',
    );
    await tester.enterText(
      find.byKey(const Key('register.study_program')),
      'Desain Produk',
    );
    await tester.enterText(
      find.byKey(const Key('register.whatsapp')),
      '081234567890',
    );
    await tester.enterText(
      find.byKey(const Key('register.password')),
      'synthetic-password',
    );
    await tester.enterText(
      find.byKey(const Key('register.password_confirmation')),
      'synthetic-password',
    );

    await tester.ensureVisible(find.byKey(const Key('register.submit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('register.submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Jelajahi barang'), findsOneWidget);
    expect(find.text('Kamera Analog'), findsOneWidget);
    expect(requestPaths, ['/api/auth/register', '/api/items']);

    await tester.tap(find.byKey(const Key('catalog.profile')));
    await tester.pump();
    expect(find.text('Profil berhasil dimuat'), findsOneWidget);
    expect(find.text('Synthetic Student'), findsOneWidget);
    expect(find.text('Universitas Widget'), findsOneWidget);
  });
}

http.Response _rentalRequestDetailResponse() {
  final negotiation = {
    'id': 76,
    'request_id': 65,
    'proposer_id': 10,
    'proposed_daily_price': '23000.00',
    'proposed_start_at': '2035-05-10T09:00:00.000000Z',
    'proposed_due_at': '2035-05-11T09:00:00.000000Z',
    'message': 'Pesan negosiasi sintetis.',
    'status': 'pending',
    'responded_by': null,
    'responded_at': null,
  };
  return _jsonResponse({
    'data': {
      'id': 65,
      'item_id': 27,
      'borrower_id': 10,
      'request_message': 'Pesan pengajuan sintetis.',
      'status': 'negotiating',
      'cancelled_at': null,
      'created_at': '2035-05-01T10:00:00.000000Z',
      'item': {
        'id': 27,
        'owner_id': 9,
        'category_id': 3,
        'title': 'Tripod Foto',
        'description': 'Tripod sintetis untuk widget test.',
        'daily_price': '25000.00',
        'item_condition': 'good',
        'condition_notes': null,
        'listing_status': 'active',
      },
      'owner': {'id': 9, 'name': 'Synthetic Owner'},
      'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
      'negotiations': [negotiation],
      'latest_negotiation': negotiation,
      'initial_negotiation': negotiation,
      'transaction': null,
    },
  });
}

http.Response _catalogResponse() {
  return _jsonResponse({
    'data': [
      {
        'id': 27,
        'owner_id': 9,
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
    ],
  });
}

http.Response _itemDetailResponse() {
  return _jsonResponse({
    'data': {
      'id': 27,
      'owner_id': 8,
      'category_id': 3,
      'title': 'Kamera Analog',
      'description': 'Kamera untuk kebutuhan fotografi.',
      'daily_price': '25000.00',
      'item_condition': 'like_new',
      'condition_notes': 'Lensa bersih.',
      'listing_status': 'active',
      'created_at': '2026-12-10T09:00:00.000000Z',
      'updated_at': '2026-12-10T09:00:00.000000Z',
      'images': <Object>[],
    },
  });
}

http.Response _rentalRequestsResponse({required int id}) {
  return _jsonResponse({
    'data': [
      {
        'id': id,
        'item_id': 27,
        'borrower_id': 10,
        'request_message': null,
        'status': 'pending',
        'cancelled_at': null,
        'created_at': '2026-12-10T09:00:00.000000Z',
        'item': {
          'id': 27,
          'owner_id': 8,
          'category_id': 3,
          'title': 'Tripod Foto',
          'description': 'Tripod sintetis untuk widget test.',
          'daily_price': '25000.00',
          'item_condition': 'good',
          'condition_notes': null,
          'listing_status': 'active',
          'created_at': '2026-12-10T09:00:00.000000Z',
          'updated_at': '2026-12-10T09:00:00.000000Z',
        },
        'owner': {'id': 9, 'name': 'Synthetic Owner'},
        'borrower': {'id': 10, 'name': 'Synthetic Borrower'},
        'negotiations': [
          {
            'id': 76,
            'request_id': id,
            'proposer_id': 10,
            'proposed_daily_price': '23000.00',
            'proposed_start_at': '2026-12-15T09:00:00.000000Z',
            'proposed_due_at': '2026-12-16T09:00:00.000000Z',
            'message': null,
            'status': 'pending',
            'responded_by': null,
            'responded_at': null,
          },
        ],
        'latest_negotiation': {
          'id': 76,
          'request_id': id,
          'proposer_id': 10,
          'proposed_daily_price': '23000.00',
          'proposed_start_at': '2026-12-15T09:00:00.000000Z',
          'proposed_due_at': '2026-12-16T09:00:00.000000Z',
          'message': null,
          'status': 'pending',
          'responded_by': null,
          'responded_at': null,
        },
        'initial_negotiation': {
          'id': 76,
          'request_id': id,
          'proposer_id': 10,
          'proposed_daily_price': '23000.00',
          'proposed_start_at': '2026-12-15T09:00:00.000000Z',
          'proposed_due_at': '2026-12-16T09:00:00.000000Z',
          'message': null,
          'status': 'pending',
          'responded_by': null,
          'responded_at': null,
        },
        'transaction': null,
      },
    ],
  });
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

class WidgetMemoryTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}
