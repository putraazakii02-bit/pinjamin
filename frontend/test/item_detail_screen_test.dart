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
    expect(requestCount, 2);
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
