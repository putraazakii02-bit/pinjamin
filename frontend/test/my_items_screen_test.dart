import 'dart:typed_data';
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
            _itemJson(id: 12, status: 'inactive', dailyPrice: '25500.50'),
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
    expect(find.text('active · Rp 25.000 / hari'), findsOneWidget);
    expect(find.text('inactive · Rp 25.500,50 / hari'), findsOneWidget);
    expect(find.text('archived · Rp 25.000 / hari'), findsOneWidget);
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
    expect(find.text('archived · Rp 25.000 / hari'), findsOneWidget);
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

  testWidgets(
    'uploads allowed image multipart with bearer and refreshes detail',
    (tester) async {
      _configureViewport(tester);
      final requests = <http.BaseRequest>[];
      var detailCount = 0;
      final service = _service(
        MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/api/my/items') {
            expect(
              request.headers['authorization'],
              'Bearer synthetic-item-token',
            );
            return _jsonResponse({
              'data': [_itemJson(id: 11)],
            });
          }
          if (request.url.path == '/api/items/11') {
            expect(
              request.headers['authorization'],
              'Bearer synthetic-item-token',
            );
            detailCount++;
            return _jsonResponse({
              'data': _itemJson(
                id: 11,
                images: detailCount == 1 ? [] : [_photoJson(id: 91)],
              ),
            });
          }
          if (request.url.path == '/api/items/11/images') {
            expect(request.method, 'POST');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-item-token',
            );
            expect(
              request.headers['content-type'],
              startsWith('multipart/form-data; boundary='),
            );
            final body = String.fromCharCodes(request.bodyBytes);
            expect(body, contains('name="images[]"'));
            expect(body, contains('filename="new-photo.webp"'));
            return _jsonResponse({
              'data': [_imageResource(id: 91)],
              'message': 'Item images uploaded successfully.',
            }, statusCode: 201);
          }
          if (request.url.path == '/api/items/11/images/91/file') {
            expect(request.method, 'GET');
            expect(request.url.origin, 'http://localhost:8000');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-item-token',
            );
            return http.Response.bytes(
              [137, 80, 78, 71],
              200,
              headers: const {'content-type': 'image/png'},
            );
          }
          fail('Unexpected request: ${request.method} ${request.url.path}');
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        _screenApp(
          service,
          pickItemImages: () async => [
            PaymentProofFile(
              name: 'new-photo.webp',
              bytes: Uint8List.fromList([1, 2, 3]),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('myItems.photos.upload')));
      await tester.pumpAndSettle();

      expect(find.text('Foto berhasil diunggah.'), findsOneWidget);
      expect(find.byKey(const Key('myItems.photos.count')), findsOneWidget);
      expect(find.text('1 dari 5 foto'), findsOneWidget);
      expect(detailCount, 2);
      expect(
        requests.map((request) => request.url.path),
        containsAllInOrder([
          '/api/my/items',
          '/api/items/11',
          '/api/items/11/images',
          '/api/items/11',
          '/api/items/11/images/91/file',
        ]),
      );
    },
  );

  testWidgets('disables upload at five photos and rejects excess selection', (
    tester,
  ) async {
    _configureViewport(tester);
    var pickerCalls = 0;
    var uploadCalls = 0;
    final service = _service(
      MockClient((request) async {
        if (request.url.path == '/api/my/items') {
          return _jsonResponse({
            'data': [_itemJson(id: 11)],
          });
        }
        if (request.url.path == '/api/items/11') {
          return _jsonResponse({
            'data': _itemJson(
              id: 11,
              images: List.generate(5, (i) => _photoJson(id: 90 + i)),
            ),
          });
        }
        if (request.url.path == '/api/items/11/images') uploadCalls++;
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _screenApp(
        service,
        pickItemImages: () async {
          pickerCalls++;
          return [
            PaymentProofFile(name: 'extra.jpg', bytes: Uint8List.fromList([1])),
          ];
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('myItems.photos.limit')), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('myItems.photos.upload')),
    );
    expect(button.onPressed, isNull);
    expect(pickerCalls, 0);
    expect(uploadCalls, 0);
  });

  testWidgets('blocks two selected files when four photos already exist', (
    tester,
  ) async {
    _configureViewport(tester);
    var uploadCalls = 0;
    final service = _service(
      MockClient((request) async {
        if (request.url.path == '/api/my/items') {
          return _jsonResponse({
            'data': [
              _itemJson(
                id: 11,
                images: List.generate(4, (index) => _photoJson(id: 90 + index)),
              ),
            ],
          });
        }
        if (request.url.path == '/api/items/11') {
          return _jsonResponse({
            'data': _itemJson(
              id: 11,
              images: List.generate(4, (index) => _photoJson(id: 90 + index)),
            ),
          });
        }
        if (request.url.path == '/api/items/11/images') {
          uploadCalls++;
          fail(
            'Upload API must not be called when selection exceeds the limit.',
          );
        }
        if (request.url.path.startsWith('/api/items/11/images/') &&
            request.url.path.endsWith('/file')) {
          return http.Response.bytes(
            [137, 80, 78, 71],
            200,
            headers: const {'content-type': 'image/png'},
          );
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _screenApp(
        service,
        pickItemImages: () async => [
          PaymentProofFile(
            name: 'extra-one.jpg',
            bytes: Uint8List.fromList([1, 2]),
          ),
          PaymentProofFile(
            name: 'extra-two.webp',
            bytes: Uint8List.fromList([3, 4]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.photos.upload')));
    await tester.pumpAndSettle();

    expect(uploadCalls, 0);
    expect(find.text('4 dari 5 foto'), findsOneWidget);
    expect(
      find.text('Maksimal lima foto dapat disimpan untuk setiap barang.'),
      findsOneWidget,
    );
  });

  testWidgets('selects primary image with PATCH and reloads detail', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var detailCount = 0;
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/my/items') {
          return _jsonResponse({
            'data': [_itemJson(id: 11)],
          });
        }
        if (request.url.path == '/api/items/11') {
          expect(
            request.headers['authorization'],
            'Bearer synthetic-item-token',
          );
          detailCount++;
          return _jsonResponse({
            'data': _itemJson(
              id: 11,
              images: [
                _photoJson(id: 91, isPrimary: detailCount == 1),
                _photoJson(id: 92, isPrimary: detailCount > 1),
              ],
            ),
          });
        }
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/items/11/images/92/primary');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        expect(request.bodyBytes, isEmpty);
        return _jsonResponse({
          'message': 'Primary item image updated successfully.',
          'data': _imageResource(id: 92, isPrimary: true),
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.photo.92.primary')));
    await tester.pumpAndSettle();

    expect(find.text('Foto utama berhasil diperbarui.'), findsOneWidget);
    expect(detailCount, 2);
    expect(
      requests.where((request) => request.method == 'PATCH'),
      hasLength(1),
    );
    expect(find.byKey(const Key('myItems.photo.primaryLabel')), findsOneWidget);
  });

  testWidgets('deletes photo only after confirmation and refreshes detail', (
    tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var detailCount = 0;
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/my/items') {
          return _jsonResponse({
            'data': [_itemJson(id: 11)],
          });
        }
        if (request.url.path == '/api/items/11') {
          detailCount++;
          return _jsonResponse({
            'data': _itemJson(
              id: 11,
              images: detailCount == 1 ? [_photoJson(id: 91)] : [],
            ),
          });
        }
        expect(request.method, 'DELETE');
        expect(request.url.path, '/api/items/11/images/91');
        expect(request.headers['authorization'], 'Bearer synthetic-item-token');
        return _jsonResponse({
          'message': 'Item image record deleted successfully.',
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.photo.91.delete')));
    await tester.pumpAndSettle();
    expect(requests.where((request) => request.method == 'DELETE'), isEmpty);
    await tester.tap(find.byKey(const Key('myItems.photo.91.delete.cancel')));
    await tester.pumpAndSettle();
    expect(requests.where((request) => request.method == 'DELETE'), isEmpty);

    await tester.tap(find.byKey(const Key('myItems.photo.91.delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.photo.91.delete.confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Foto berhasil dihapus.'), findsOneWidget);
    expect(find.byKey(const Key('myItems.photos.empty')), findsOneWidget);
    expect(detailCount, 2);
    expect(
      requests.where((request) => request.method == 'DELETE'),
      hasLength(1),
    );
  });

  testWidgets('photo detail error can be retried', (tester) async {
    _configureViewport(tester);
    var detailCount = 0;
    final service = _service(
      MockClient((request) async {
        if (request.url.path == '/api/my/items') {
          return _jsonResponse({
            'data': [_itemJson(id: 11)],
          });
        }
        if (request.url.path == '/api/items/11') {
          detailCount++;
          if (detailCount == 1) return _jsonResponse({}, statusCode: 500);
          return _jsonResponse({'data': _itemJson(id: 11)});
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('myItems.item.11.photos')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('myItems.photos.error')), findsOneWidget);

    await tester.tap(find.byKey(const Key('myItems.photos.retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('myItems.photos.empty')), findsOneWidget);
    expect(detailCount, 2);
  });

  testWidgets('does not expose photo management for another owner item', (
    tester,
  ) async {
    _configureViewport(tester);
    final service = _service(
      MockClient((request) async {
        expect(request.url.path, '/api/my/items');
        return _jsonResponse({
          'data': [_itemJson(id: 11, ownerId: 99)],
        });
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_screenApp(service));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('myItems.item.11.photos')), findsNothing);
  });
}

void _configureViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _screenApp(
  AuthService service, {
  Future<List<PaymentProofFile>?> Function()? pickItemImages,
}) {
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
      pickItemImages: pickItemImages,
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

Map<String, dynamic> _itemJson({
  int id = 21,
  String status = 'active',
  int ownerId = 8,
  String dailyPrice = '25000.00',
  List<Map<String, dynamic>> images = const [],
}) {
  return {
    'id': id,
    'owner_id': ownerId,
    'category_id': 3,
    'title': id == 21 ? 'Tripod sintetis' : 'Barang $id',
    'description': 'Deskripsi barang.',
    'daily_price': dailyPrice,
    'item_condition': 'good',
    'condition_notes': 'Catatan barang.',
    'listing_status': status,
    'created_at': '2026-12-10T09:00:00.000000Z',
    'updated_at': '2026-12-10T09:00:00.000000Z',
    'images': images,
  };
}

Map<String, dynamic> _photoJson({required int id, bool isPrimary = false}) {
  return {
    'id': id,
    'url': 'http://localhost:8000/api/items/11/images/$id/file',
    'is_primary': isPrimary,
    'sort_order': id - 90,
  };
}

Map<String, dynamic> _imageResource({required int id, bool isPrimary = false}) {
  return _photoJson(id: id, isPrimary: isPrimary);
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
