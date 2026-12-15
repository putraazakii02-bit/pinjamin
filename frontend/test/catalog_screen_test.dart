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

  testWidgets('formats the daily price in the catalog', (tester) async {
    final service = _service(
      MockClient(
        (_) async =>
            _itemResponse(title: 'Decimal price item', dailyPrice: '25500.50'),
      ),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();

    expect(find.text('Rp 25.500,50 / hari'), findsOneWidget);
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

  testWidgets('searches with Enter and clear restores the normal catalog', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        final search = request.url.queryParameters['search'];
        if (search == null) {
          return _itemResponse(title: 'Normal catalog item');
        }
        return _itemResponse(title: 'Search result');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();
    expect(find.text('Normal catalog item'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('catalog.searchInput')),
      '  camera & bag/one?  ',
    );
    expect(find.byKey(const Key('catalog.search')), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(requests[1].url.queryParameters, {'search': 'camera & bag/one?'});
    expect(find.text('Search result'), findsOneWidget);

    await tester.tap(find.byKey(const Key('catalog.clearSearch')));
    await tester.pumpAndSettle();

    expect(requests.last.url.hasQuery, isFalse);
    expect(find.text('Normal catalog item'), findsOneWidget);
  });

  testWidgets('submits catalog search when the user presses Enter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final requests = <http.Request>[];
    final service = _service(
      MockClient((request) async {
        requests.add(request);
        return _jsonResponse({'data': <Object>[]});
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service, student: true));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('catalog.searchInput')),
      'tripod',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(requests.last.url.queryParameters, {'search': 'tripod'});
    expect(find.byKey(const Key('catalog.bottomNavigation')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('catalog cards are compact, scroll horizontally, and open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? openedItemId;
    final service = _service(
      MockClient(
        (_) async => _itemResponse(
          title: 'A very long catalog item title that should wrap safely',
          count: 5,
        ),
      ),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _catalogApp(
        service,
        student: true,
        onOpenItem: (id) => openedItemId = id,
      ),
    );
    await tester.pumpAndSettle();

    final firstCardSize = tester.getSize(
      find.byKey(const ValueKey('catalog.item.27')),
    );
    expect(firstCardSize.width, 252);
    expect(firstCardSize.height, 300);
    expect(firstCardSize.width, lessThan(320));
    expect(find.byKey(const Key('catalog.item.27.title')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byKey(const Key('catalog.items.horizontal')),
      const Offset(-800, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final lastCard = find.byKey(const Key('catalog.item.31.open'));
    expect(lastCard, findsOneWidget);
    await tester.drag(
      find.byKey(const Key('catalog.items.horizontal')),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(lastCard);
    expect(openedItemId, '31');
  });

  testWidgets('shows a search-specific empty state for no matches', (
    tester,
  ) async {
    final service = _service(
      MockClient((request) async => _jsonResponse({'data': <Object>[]})),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('catalog.searchInput')),
      'unmatched item',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog.search.empty')), findsOneWidget);
    expect(
      find.text('Tidak ada barang yang cocok dengan "unmatched item".'),
      findsOneWidget,
    );
  });

  testWidgets('ignores stale search responses after a newer search completes', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    final secondResponse = Completer<http.Response>();
    final service = _service(
      MockClient((request) {
        switch (request.url.queryParameters['search']) {
          case 'first':
            return firstResponse.future;
          case 'second':
            return secondResponse.future;
          default:
            return Future.value(_jsonResponse({'data': <Object>[]}));
        }
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(_catalogApp(service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('catalog.searchInput')),
      'first',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('catalog.searchInput')),
      'second',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();

    secondResponse.complete(_itemResponse(title: 'Latest result', id: 2));
    await tester.pumpAndSettle();
    expect(find.text('Latest result'), findsOneWidget);

    firstResponse.complete(_itemResponse(title: 'Stale result', id: 1));
    await tester.pumpAndSettle();
    expect(find.text('Latest result'), findsOneWidget);
    expect(find.text('Stale result'), findsNothing);
  });
}

Widget _catalogApp(
  AuthService service, {
  bool student = false,
  ValueChanged<String>? onOpenItem,
}) {
  return MaterialApp(
    home: CatalogScreen(
      authService: service,
      onOpenProfile: () {},
      onOpenItem: onOpenItem ?? (_) {},
      onOpenMyItems: student ? () {} : null,
      onOpenNotifications: student ? () {} : null,
      onOpenRentalRequests: student ? () {} : null,
      onOpenRentalTransactions: student ? () {} : null,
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

http.Response _itemResponse({
  required String title,
  int id = 27,
  String dailyPrice = '25000.00',
  int count = 1,
}) {
  return _jsonResponse({
    'data': List.generate(
      count,
      (index) => {
        'id': id + index,
        'owner_id': 9,
        'category_id': 3,
        'title': index == 0 ? title : '$title ${id + index}',
        'description': 'Catalog test description.',
        'daily_price': dailyPrice,
        'item_condition': 'like_new',
        'condition_notes': null,
        'listing_status': 'active',
        'created_at': '2026-12-10T09:00:00.000000Z',
        'updated_at': '2026-12-10T09:00:00.000000Z',
        'images': <Object>[],
      },
    ),
  });
}

class _CatalogTokenStore implements SessionTokenStore {
  @override
  Future<String?> read() async => 'synthetic-catalog-token';

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> delete() async {}
}
