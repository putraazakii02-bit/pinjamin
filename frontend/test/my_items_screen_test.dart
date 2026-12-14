import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinjamin/auth/auth_flow.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/my_items_screen.dart';

void main() {
  testWidgets('lists owned items with every listing status and bearer auth', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        expect(request.method, 'GET');
        expect(request.url.path, '/api/my/items');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        return _jsonResponse({
          'data': [
            _itemJson(id: 11, status: 'active'),
            _itemJson(id: 12, status: 'inactive'),
            _itemJson(id: 13, status: 'archived'),
          ],
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();

    expect(find.text('Barang Saya'), findsOneWidget);
    expect(find.text('Barang 11'), findsOneWidget);
    expect(find.text('Barang 12'), findsOneWidget);
    expect(find.text('Barang 13'), findsOneWidget);
    expect(find.text('active · Rp 25000.00 / hari'), findsOneWidget);
    expect(find.text('inactive · Rp 25000.00 / hari'), findsOneWidget);
    expect(find.text('archived · Rp 25000.00 / hari'), findsOneWidget);
    expect(requests, hasLength(1));
  });

  testWidgets('shows list error and retries the my-items request', (
    tester,
  ) async {
    _configureViewport(tester);
    var requestCount = 0;
    final service = _service(
      MockClient((request) async {
        expect(request.url.path, '/api/my/items');
        requestCount++;
        if (requestCount == 1) {
          return _jsonResponse({}, statusCode: 500);
        }
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('myItems.error')), findsOneWidget);

    await tester.tap(find.byKey(const Key('myItems.retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('myItems.empty')), findsOneWidget);
    expect(requestCount, 2);
  });

  testWidgets('creates an item with API fields and refreshes the list', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var listCount = 0;
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/my/items') {
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-item-token',
          );
          listCount++;
          return _jsonResponse({
            'data': listCount == 1 ? <Object>[] : [_itemJson(id: 21)],
          });
        }
        if (request.url.path == '/api/categories') {
          expect(request.method, 'GET');
          return _categoryResponse();
        }
        expect(request.url.path, '/api/items');
        expect(request.method, 'POST');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        expect(jsonDecode(request.body), {
          'category_id': '3',
          'title': 'Tripod sintetis',
          'description': 'Tripod ringan untuk kamera.',
          'daily_price': '12500.50',
          'item_condition': 'good',
          'condition_notes': 'Kaki tripod stabil.',
        });
        return _jsonResponse({'data': _itemJson(id: 21)}, statusCode: 201);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('myItems.form.category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamera').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('myItems.form.title')),
      'Tripod sintetis',
    );
    await tester.enterText(
      find.byKey(const Key('myItems.form.description')),
      'Tripod ringan untuk kamera.',
    );
    await tester.enterText(
      find.byKey(const Key('myItems.form.dailyPrice')),
      '12500.50',
    );
    await tester.enterText(
      find.byKey(const Key('myItems.form.conditionNotes')),
      'Kaki tripod stabil.',
    );
    await tester.ensureVisible(find.byKey(const Key('myItems.form.submit')));
    await tester.tap(find.byKey(const Key('myItems.form.submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('myItems.actionResult')), findsOneWidget);
    expect(find.text('Barang berhasil ditambahkan.'), findsOneWidget);
    expect(find.text('Tripod sintetis'), findsOneWidget);
    expect(requests.map((request) => request.url.path), [
      '/api/my/items',
      '/api/categories',
      '/api/items',
      '/api/my/items',
    ]);
  });

  testWidgets('edits item fields and listing status using allowed values', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var listCount = 0;
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/my/items') {
          listCount++;
          return _jsonResponse({
            'data': [
              _itemJson(id: 11, status: listCount == 1 ? 'active' : 'archived'),
            ],
          });
        }
        if (request.url.path == '/api/categories') {
          return _categoryResponse();
        }
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/items/11');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        expect(jsonDecode(request.body), {
          'title': 'Barang 11',
          'description': 'Deskripsi barang.',
          'daily_price': '25000.00',
          'item_condition': 'good',
          'condition_notes': 'Catatan barang.',
          'listing_status': 'archived',
          'category_id': '3',
        });
        return _jsonResponse({'data': _itemJson(id: 11, status: 'archived')});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.edit')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('myItems.form.listingStatus')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('archived').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('myItems.form.submit')));
    await tester.tap(find.byKey(const Key('myItems.form.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Perubahan barang berhasil disimpan.'), findsOneWidget);
    expect(find.text('archived · Rp 25000.00 / hari'), findsOneWidget);
    expect(
      requests.where((request) => request.method == 'PATCH'),
      hasLength(1),
    );
  });

  testWidgets('requires confirmation before deleting and refreshes afterward', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var listCount = 0;
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/my/items') {
          listCount++;
          return _jsonResponse({
            'data': listCount == 1 ? [_itemJson(id: 11)] : <Object>[],
          });
        }
        expect(request.url.path, '/api/items/11');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        expect(request.method, 'DELETE');
        return http.Response('', 204);
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('myItems.delete.confirm')), findsOneWidget);
    expect(requests.where((request) => request.method == 'DELETE'), isEmpty);

    await tester.tap(find.byKey(const Key('myItems.delete.cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Barang 11'), findsOneWidget);
    expect(requests.where((request) => request.method == 'DELETE'), isEmpty);

    await tester.tap(find.byKey(const Key('myItems.item.11.delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.delete.confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('myItems.empty')), findsOneWidget);
    expect(find.text('Barang berhasil dihapus.'), findsOneWidget);
    expect(
      requests.where((request) => request.method == 'DELETE'),
      hasLength(1),
    );
  });

  testWidgets('student catalog navigation opens Barang Saya', (tester) async {
    _configureViewport(tester);
    final service = _service(
      MockClient((request) async {
        if (request.url.path == '/api/user') {
          return _jsonResponse({
            'id': 8,
            'name': 'Student',
            'email': 'student@example.test',
            'role': 'student',
            'student_profile': null,
          });
        }
        if (request.url.path == '/api/items') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/my/items') {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-item-token',
          );
          return _jsonResponse({'data': <Object>[]});
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MaterialApp(home: AuthFlow(authService: service)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.myItems')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.myItems')));
    await tester.pumpAndSettle();
    expect(find.text('Barang Saya'), findsOneWidget);
    expect(find.byKey(const Key('myItems.empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('myItems.back')));
    await tester.pumpAndSettle();
    expect(find.text('Jelajahi barang'), findsOneWidget);
  });

  testWidgets('non-student catalog does not expose Barang Saya', (
    tester,
  ) async {
    _configureViewport(tester);
    final service = _service(
      MockClient((request) async {
        if (request.url.path == '/api/user') {
          return _jsonResponse({
            'id': 8,
            'name': 'Admin',
            'email': 'admin@example.test',
            'role': 'admin',
            'student_profile': null,
          });
        }
        if (request.url.path == '/api/items') {
          return _jsonResponse({'data': <Object>[]});
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(MaterialApp(home: AuthFlow(authService: service)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.myItems')), findsNothing);
  });
}

void _configureViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _screenApp(AuthService service) {
  return MaterialApp(
    home: MyItemsScreen(
      user: const AuthenticatedUser(
        id: '8',
        name: 'Student',
        email: 'student@example.test',
        role: 'student',
        studentProfile: null,
      ),
      authService: service,
      onBack: () {},
    ),
  );
}

AuthService _service(http.Client client) {
  return AuthService(
    baseUrl: 'http://localhost:8000/api',
    tokenStore: _ItemTokenStore(),
    client: client,
  );
}

Map<String, dynamic> _itemJson({int id = 21, String status = 'active'}) {
  return {
    'id': id,
    'owner_id': 8,
    'category_id': 3,
    'title': id == 21 ? 'Tripod sintetis' : 'Barang $id',
    'description': 'Deskripsi barang.',
    'daily_price': '25000.00',
    'item_condition': 'good',
    'condition_notes': 'Catatan barang.',
    'listing_status': status,
    'created_at': '2026-12-10T09:00:00.000000Z',
    'updated_at': '2026-12-10T09:00:00.000000Z',
    'images': <Object>[],
  };
}

http.Response _categoryResponse() {
  return _jsonResponse({
    'data': [
      {'id': 3, 'name': 'Kamera', 'description': null, 'is_active': true},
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

class _ItemTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => 'synthetic-item-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}
