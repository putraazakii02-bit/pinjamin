import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pinjamin/auth/auth_service.dart';
import 'package:pinjamin/screens/profile_screen.dart';

const _photoUrl = 'http://localhost:8000/api/user/profile/photo';
final _photoBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l0sAAAAASUVORK5CYII=',
);
final _replacementPhotoBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=',
);

void main() {
  testWidgets('student can upload, replace, and remove their profile photo', (
    tester,
  ) async {
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-profile-token',
      client: MockClient((request) async {
        expect(
          _headerValue(request, 'authorization'),
          'Bearer synthetic-profile-token',
        );
        if (request.method == 'POST') {
          expect(request.url.path, '/api/user/profile/photo');
          final body = String.fromCharCodes(request.bodyBytes);
          expect(body, contains('name="photo"'));
          expect(body, contains('profile-photo.png'));
          return _jsonResponse({
            'data': {'profile_photo_url': _photoUrl},
          });
        }
        if (request.method == 'GET') {
          expect(request.url.path, '/api/user/profile/photo');
          return http.Response.bytes(
            _photoBytes,
            200,
            headers: const {'content-type': 'image/png'},
          );
        }
        if (request.method == 'DELETE') {
          expect(request.url.path, '/api/user/profile/photo');
          return _jsonResponse({
            'data': {'profile_photo_url': null},
          });
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    final changedUrls = <String?>[];
    var pickCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ProfileScreen(
            user: _student(),
            authService: service,
            onBack: () {},
            onLogout: () async {},
            onProfilePhotoChanged: changedUrls.add,
            pickProfilePhoto: () async {
              pickCount++;
              return PaymentProofFile(
                name: 'profile-photo.png',
                bytes: Uint8List.fromList([pickCount, 2, 3]),
              );
            },
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('profile.photo.choose')));
    await tester.tap(find.byKey(const Key('profile.photo.choose')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.image')), findsOneWidget);
    expect(find.text('Ganti foto'), findsOneWidget);
    expect(changedUrls, [_photoUrl]);

    await tester.tap(find.byKey(const Key('profile.photo.choose')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.image')), findsOneWidget);
    expect(changedUrls, [_photoUrl, _photoUrl]);

    await tester.tap(find.byKey(const Key('profile.photo.delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.image')), findsNothing);
    expect(find.text('Unggah foto'), findsOneWidget);
    expect(changedUrls, [_photoUrl, _photoUrl, null]);
  });

  testWidgets('profile photo loading shows progress, error, and retry', (
    tester,
  ) async {
    final firstRead = Completer<http.Response>();
    var readCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-profile-token',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/user/profile/photo');
        readCount++;
        if (readCount == 1) return firstRead.future;
        return http.Response.bytes(
          _photoBytes,
          200,
          headers: const {'content-type': 'image/png'},
        );
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: ProfileScreen(
            user: _student(photoUrl: _photoUrl),
            authService: service,
            onBack: () {},
            onLogout: () async {},
            onProfilePhotoChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    firstRead.complete(
      _jsonResponse({'message': 'Foto tidak dapat dimuat.'}, statusCode: 500),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.error')), findsOneWidget);
    expect(find.byKey(const Key('profile.photo.retry')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('profile.photo.retry')));
    await tester.tap(find.byKey(const Key('profile.photo.retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.image')), findsOneWidget);
    expect(readCount, 2);
  });

  testWidgets('a pending old photo load cannot restore a deleted photo', (
    tester,
  ) async {
    final oldPhotoRead = Completer<http.Response>();
    final deletionComplete = Completer<void>();
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-profile-token',
      client: MockClient((request) async {
        if (request.method == 'GET') return oldPhotoRead.future;
        if (request.method == 'DELETE') {
          return _jsonResponse({
            'data': {'profile_photo_url': null},
          });
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _screenApp(
        ProfileScreen(
          user: _student(photoUrl: _photoUrl),
          authService: service,
          onBack: () {},
          onLogout: () async {},
          onProfilePhotoChanged: (url) {
            if (url == null) deletionComplete.complete();
          },
        ),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('profile.photo.delete')));
    await tester.tap(find.byKey(const Key('profile.photo.delete')));
    await tester.pump();
    await deletionComplete.future;
    await tester.pump();

    expect(find.byKey(const Key('profile.photo.image')), findsNothing);
    expect(find.text('Unggah foto'), findsOneWidget);

    oldPhotoRead.complete(
      http.Response.bytes(
        _photoBytes,
        200,
        headers: const {'content-type': 'image/png'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile.photo.image')), findsNothing);
    expect(find.byKey(const Key('profile.photo.error')), findsNothing);
  });

  testWidgets(
    'a pending old photo load cannot replace a newly uploaded photo',
    (tester) async {
      final oldPhotoRead = Completer<http.Response>();
      var photoReadCount = 0;
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: _MemoryTokenStore()..value = 'synthetic-profile-token',
        client: MockClient((request) async {
          if (request.method == 'GET') {
            photoReadCount++;
            if (photoReadCount == 1) return oldPhotoRead.future;
            return http.Response.bytes(
              _replacementPhotoBytes,
              200,
              headers: const {'content-type': 'image/png'},
            );
          }
          if (request.method == 'POST') {
            return _jsonResponse({
              'data': {'profile_photo_url': _photoUrl},
            });
          }
          fail('Unexpected request: ${request.method} ${request.url.path}');
        }),
      );
      addTearDown(service.close);

      await tester.pumpWidget(
        _screenApp(
          ProfileScreen(
            user: _student(photoUrl: _photoUrl),
            authService: service,
            onBack: () {},
            onLogout: () async {},
            onProfilePhotoChanged: (_) {},
            pickProfilePhoto: () async => PaymentProofFile(
              name: 'replacement.png',
              bytes: Uint8List.fromList([1, 2, 3]),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('profile.photo.choose')));
      await tester.tap(find.byKey(const Key('profile.photo.choose')));
      await tester.pumpAndSettle();

      expect(
        _displayedPhotoBytes(tester),
        orderedEquals(_replacementPhotoBytes),
      );

      oldPhotoRead.complete(
        http.Response.bytes(
          _photoBytes,
          200,
          headers: const {'content-type': 'image/png'},
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _displayedPhotoBytes(tester),
        orderedEquals(_replacementPhotoBytes),
      );
      expect(photoReadCount, 2);
    },
  );

  testWidgets('only one picker runs and its result is ignored after dispose', (
    tester,
  ) async {
    final pickerResult = Completer<PaymentProofFile?>();
    final pickerStarted = Completer<void>();
    var pickerCount = 0;
    final service = AuthService(
      baseUrl: 'http://localhost:8000/api',
      tokenStore: _MemoryTokenStore()..value = 'synthetic-profile-token',
      client: MockClient((request) async {
        fail('No request should be sent after the screen is disposed.');
      }),
    );
    addTearDown(service.close);

    await tester.pumpWidget(
      _screenApp(
        ProfileScreen(
          user: _student(),
          authService: service,
          onBack: () {},
          onLogout: () async {},
          onProfilePhotoChanged: (_) {},
          pickProfilePhoto: () {
            pickerCount++;
            if (!pickerStarted.isCompleted) pickerStarted.complete();
            return pickerResult.future;
          },
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('profile.photo.choose')));
    await tester.tap(find.byKey(const Key('profile.photo.choose')));
    await tester.pump();
    await pickerStarted.future;

    await tester.tap(find.byKey(const Key('profile.photo.choose')));
    await tester.pump();
    expect(pickerCount, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pickerResult.complete(
      PaymentProofFile(name: 'late.png', bytes: Uint8List.fromList([1, 2, 3])),
    );
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(pickerCount, 1);
  });
}

Widget _screenApp(ProfileScreen screen) {
  return MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: screen,
    ),
  );
}

List<int> _displayedPhotoBytes(WidgetTester tester) {
  final image = tester.widget<Image>(
    find.byKey(const Key('profile.photo.image')),
  );
  return (image.image as MemoryImage).bytes;
}

AuthenticatedUser _student({String? photoUrl}) {
  return AuthenticatedUser.fromApiJson({
    'id': 42,
    'name': 'Student',
    'email': 'student@example.test',
    'role': 'student',
    'student_profile': {
      'user_id': 42,
      'nim': 'NIM-TEST-42',
      'university_name': 'Universitas Contoh',
      'study_program': 'Teknik Informatika',
      'whatsapp_number': '081234567890',
      'profile_photo_url': photoUrl,
    },
  });
}

http.Response _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

String? _headerValue(http.BaseRequest request, String name) {
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
  }
  return null;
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
