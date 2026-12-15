import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_flow.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/admin_categories_screen.dart';

void main() {
  testWidgets('lists active and inactive categories with bearer auth', (
    tester,
  ) async {
    final service = _service((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/admin/categories');
      _expectBearer(request);
      return _jsonResponse({
        'data': [
          _categoryJson(id: 3, name: 'Audio', isActive: false),
          _categoryJson(id: 2, name: 'Aksesori', description: 'Perlengkapan'),
        ],
      });
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();

    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Aksesori'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);
    expect(find.text('Perlengkapan'), findsOneWidget);
    expect(find.byKey(const Key('adminCategories.list')), findsOneWidget);
  });

  testWidgets('creates a category with API payload and reloads the list', (
    tester,
  ) async {
    var listCount = 0;
    Map<String, dynamic>? sentPayload;
    final service = _service((request) async {
      _expectBearer(request);
      if (request.method == 'GET') {
        expect(request.url.path, '/api/admin/categories');
        listCount++;
        return _jsonResponse({
          'data': listCount == 1
              ? <Object>[]
              : [_categoryJson(id: 12, name: 'Tripod', description: 'Dudukan')],
        });
      }

      expect(request.method, 'POST');
      expect(request.url.path, '/api/admin/categories');
      sentPayload = jsonDecode(request.body) as Map<String, dynamic>;
      return _jsonResponse({
        'data': _categoryJson(id: 12, name: 'Tripod', description: 'Dudukan'),
      }, 201);
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adminCategories.add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adminCategories.form.name')),
      'Tripod',
    );
    await tester.enterText(
      find.byKey(const Key('adminCategories.form.description')),
      'Dudukan',
    );
    await tester.tap(find.byKey(const Key('adminCategories.form.submit')));
    await tester.pumpAndSettle();

    expect(sentPayload, {'name': 'Tripod', 'description': 'Dudukan'});
    expect(listCount, 2);
    expect(find.text('Tripod'), findsOneWidget);
    expect(find.text('Kategori berhasil ditambahkan.'), findsOneWidget);
  });

  testWidgets('validates required name before sending a request', (
    tester,
  ) async {
    var postCount = 0;
    final service = _service((request) async {
      _expectBearer(request);
      if (request.method == 'GET') return _jsonResponse({'data': <Object>[]});
      postCount++;
      return _jsonResponse({'data': <Object>[]}, 201);
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adminCategories.add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adminCategories.form.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Nama kategori wajib diisi.'), findsOneWidget);
    expect(postCount, 0);
  });

  testWidgets('shows server validation errors from category API', (
    tester,
  ) async {
    final service = _service((request) async {
      _expectBearer(request);
      if (request.method == 'GET') {
        return _jsonResponse({
          'data': [_categoryJson(id: 2, name: 'Audio')],
        });
      }

      expect(request.method, 'POST');
      expect(request.url.path, '/api/admin/categories');
      return _jsonResponse({
        'message': 'The given data was invalid.',
        'errors': {
          'name': ['Nama kategori sudah digunakan.'],
        },
      }, 422);
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adminCategories.add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adminCategories.form.name')),
      'Audio',
    );
    await tester.tap(find.byKey(const Key('adminCategories.form.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Nama kategori sudah digunakan.'), findsOneWidget);
    expect(find.byKey(const Key('adminCategories.form.error')), findsOneWidget);
  });

  testWidgets('edits category fields and refreshes server data', (
    tester,
  ) async {
    var listCount = 0;
    Map<String, dynamic>? sentPayload;
    final service = _service((request) async {
      _expectBearer(request);
      if (request.method == 'GET') {
        listCount++;
        return _jsonResponse({
          'data': [
            _categoryJson(
              id: 4,
              name: listCount == 1 ? 'Sebelum' : 'Sesudah',
              description: 'Keterangan',
            ),
          ],
        });
      }

      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/admin/categories/4');
      sentPayload = jsonDecode(request.body) as Map<String, dynamic>;
      return _jsonResponse({
        'data': _categoryJson(
          id: 4,
          name: 'Sesudah',
          description: 'Keterangan baru',
        ),
      });
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adminCategories.category.4.edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adminCategories.form.name')),
      'Sesudah',
    );
    await tester.enterText(
      find.byKey(const Key('adminCategories.form.description')),
      'Keterangan baru',
    );
    await tester.tap(find.byKey(const Key('adminCategories.form.submit')));
    await tester.pumpAndSettle();

    expect(sentPayload, {'name': 'Sesudah', 'description': 'Keterangan baru'});
    expect(listCount, 2);
    expect(find.text('Sesudah'), findsOneWidget);
    expect(find.text('Kategori berhasil diperbarui.'), findsOneWidget);
  });

  testWidgets('changes category active status through status endpoint', (
    tester,
  ) async {
    var listCount = 0;
    Map<String, dynamic>? sentPayload;
    final service = _service((request) async {
      _expectBearer(request);
      if (request.method == 'GET') {
        listCount++;
        return _jsonResponse({
          'data': [
            _categoryJson(id: 8, name: 'Kamera', isActive: listCount == 1),
          ],
        });
      }

      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/admin/categories/8/status');
      sentPayload = jsonDecode(request.body) as Map<String, dynamic>;
      return _jsonResponse({
        'data': _categoryJson(id: 8, name: 'Kamera', isActive: false),
      });
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('adminCategories.category.8.toggle')),
    );
    await tester.pumpAndSettle();

    expect(sentPayload, {'is_active': false});
    expect(listCount, 2);
    expect(find.text('Nonaktif'), findsOneWidget);
    expect(find.text('Kategori berhasil dinonaktifkan.'), findsOneWidget);
  });

  testWidgets('shows empty state and retries a failed category list', (
    tester,
  ) async {
    var getCount = 0;
    final service = _service((request) async {
      expect(request.method, 'GET');
      _expectBearer(request);
      getCount++;
      if (getCount == 1) {
        return _jsonResponse({'message': 'Unavailable'}, 500);
      }
      return _jsonResponse({'data': <Object>[]});
    });
    addTearDown(service.close);

    await tester.pumpWidget(_adminScreen(service));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adminCategories.error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('adminCategories.retry')));
    await tester.pumpAndSettle();
    expect(getCount, 2);
    expect(find.byKey(const Key('adminCategories.empty')), findsOneWidget);
  });

  testWidgets('admin can open category management but student cannot', (
    tester,
  ) async {
    Future<AuthService> makeFlowService(String role) async {
      return _service((request) async {
        _expectBearer(request);
        if (request.url.path == '/api/user') {
          return _jsonResponse({
            'id': role == 'admin' ? 1 : 2,
            'name': 'Synthetic $role',
            'email': '$role@example.test',
            'role': role,
            'student_profile': null,
          });
        }
        if (request.url.path == '/api/items') {
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/notifications') {
          expect(role, 'admin');
          return _jsonResponse({'data': <Object>[]});
        }
        if (request.url.path == '/api/admin/categories') {
          expect(role, 'admin');
          return _jsonResponse({
            'data': [_categoryJson(id: 2, name: 'Audio')],
          });
        }
        throw StateError('Unexpected request: ${request.url.path}');
      });
    }

    final adminService = await makeFlowService('admin');
    addTearDown(adminService.close);
    await tester.pumpWidget(_flow(adminService));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.bottomNavigation')), findsNothing);
    expect(find.byKey(const Key('catalog.adminCategories')), findsOneWidget);
    expect(find.byKey(const Key('catalog.notifications')), findsOneWidget);
    expect(find.byKey(const Key('catalog.profile')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.notifications')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('notifications.title')), findsOneWidget);
    expect(find.byKey(const Key('notifications.empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('notifications.back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('catalog.adminCategories')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('profile.logout')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile.back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('catalog.adminCategories')), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.adminCategories')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adminCategories.title')), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    await tester.tap(find.byKey(const Key('adminCategories.back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.adminCategories')), findsOneWidget);

    final studentService = await makeFlowService('student');
    addTearDown(studentService.close);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_flow(studentService));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog.adminCategories')), findsNothing);
    expect(find.byKey(const Key('catalog.bottomNavigation')), findsOneWidget);
    expect(find.byKey(const Key('catalog.notifications')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminCategoriesScreen(
          user: _user(role: 'student'),
          authService: studentService,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('adminCategories.accessDenied')),
      findsOneWidget,
    );
  });
}

Widget _adminScreen(AuthService service) {
  return MaterialApp(
    home: AdminCategoriesScreen(
      user: _user(role: 'admin'),
      authService: service,
      onBack: () {},
    ),
  );
}

Widget _flow(AuthService service) {
  return MaterialApp(home: AuthFlow(authService: service));
}

AuthenticatedUser _user({required String role}) {
  return AuthenticatedUser(
    id: role == 'admin' ? '1' : '2',
    name: 'Synthetic $role',
    email: '$role@example.test',
    role: role,
    studentProfile: null,
  );
}

AuthService _service(Future<http.Response> Function(http.Request) handler) {
  return AuthService(
    baseUrl: 'http://localhost:8000/api',
    tokenStore: _MemoryTokenStore()..value = 'synthetic-admin-category-token',
    client: MockClient(handler),
  );
}

void _expectBearer(http.Request request) {
  expect(
    request.headers['authorization'],
    'Bearer synthetic-admin-category-token',
  );
}

Map<String, dynamic> _categoryJson({
  required int id,
  required String name,
  String? description,
  bool isActive = true,
}) {
  return {
    'id': id,
    'name': name,
    'description': description,
    'is_active': isActive,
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
