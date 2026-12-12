import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/catalog_screen.dart';

void main() {
  testWidgets('shows loading while the catalog request is pending', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final service = _service(MockClient((_) => response.future));
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    expect(find.bySemanticsLabel('Memuat katalog barang'), findsOneWidget);

    response.complete(_jsonResponse({'data': <Object>[]}));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.empty')), findsOneWidget);
  });

  testWidgets('shows empty state for an empty API data list', (tester) async {
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        expect(request.method, 'GET');
        expect(request.url.path, '/api/items');
        expect(
          request.headers['authorization'],
          'Bearer synthetic-catalog-token',
        );
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.empty')), findsOneWidget);
    expect(find.byKey(const Key('catalog.retry')), findsNothing);
    expect(requests, hasLength(1));
  });

  testWidgets('shows error and retries the catalog request', (tester) async {
    var requestCount = 0;
    final service = _service(
      MockClient((request) async {
        requestCount++;
        expect(request.url.path, '/api/items');
        if (requestCount == 1) {
          return _jsonResponse({
            'message': 'Server detail is not displayed.',
          }, statusCode: 500);
        }
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.error')), findsOneWidget);
    expect(
      find.text('Server sedang bermasalah. Coba lagi nanti.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('catalog.retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.empty')), findsOneWidget);
    expect(requestCount, 2);
  });
}

Widget _catalogApp(AuthService service) {
  return MaterialApp(
    home: CatalogScreen(
      authService: service,
      onOpenProfile: () {},
      onOpenItem: (_) {},
    ),
  );
}

AuthService _service(http.Client client) {
  return AuthService(
    baseUrl: 'http://localhost:8000/api',
    tokenStore: _CatalogTokenStore(),
    client: client,
  );
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

class _CatalogTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => 'synthetic-catalog-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}
