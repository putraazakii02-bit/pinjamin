import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pinjamin/auth/auth_service.dart';

void main() {
  group('AuthService', () {
    test(
      'logs in, loads the current user, and then stores the token',
      () async {
        final tokenStore = MemoryTokenStore();
        final requests = <http.Request>[];
        final service = AuthService(
          baseUrl: 'http://localhost:8000/api/',
          tokenStore: tokenStore,
          client: MockClient((request) async {
            requests.add(request);
            if (request.url.path == '/api/auth/login') {
              expect(request.method, 'POST');
              expect(jsonDecode(request.body), {
                'email': 'student@example.test',
                'password': 'synthetic-password',
              });
              return _jsonResponse({
                'message': 'Login berhasil.',
                'token': 'synthetic-bearer-token',
                'token_type': 'Bearer',
                'user': {
                  'id': 42,
                  'name': 'Student',
                  'email': 'student@example.test',
                },
              });
            }

            expect(request.url.path, '/api/user');
            expect(request.method, 'GET');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-bearer-token',
            );
            expect(tokenStore.value, isNull);
            return _jsonResponse(_profileResponse());
          }),
        );
        addTearDown(service.close);

        final user = await service.login(
          email: 'student@example.test',
          password: 'synthetic-password',
        );

        expect(user.id, '42');
        expect(user.name, 'Student');
        expect(user.email, 'student@example.test');
        expect(user.studentProfile?['nim'], 'NIM-TEST-42');
        expect(tokenStore.value, 'synthetic-bearer-token');
        expect(requests, hasLength(2));
      },
    );

    test(
      'registers from its response without fetching the current user',
      () async {
        final tokenStore = MemoryTokenStore();
        final requests = <http.Request>[];
        final registration = StudentRegistration(
          name: 'Synthetic Student',
          email: 'new-student@example.test',
          password: 'synthetic-password',
          passwordConfirmation: 'synthetic-password',
          nim: 'NIM-SYNTHETIC-01',
          universityName: 'Universitas Contoh',
          studyProgram: 'Teknik Informatika',
          whatsappNumber: '081234567890',
        );
        final service = AuthService(
          baseUrl: 'http://localhost:8000/api',
          tokenStore: tokenStore,
          client: MockClient((request) async {
            requests.add(request);
            expect(request.url.path, '/api/auth/register');
            if (request.url.path == '/api/auth/register') {
              expect(request.method, 'POST');
              expect(jsonDecode(request.body), registration.toRequestBody());
              expect(tokenStore.value, isNull);
              return _jsonResponse({
                'message': 'Registrasi berhasil.',
                'token': 'synthetic-registration-token',
                'token_type': 'Bearer',
                'user': {
                  'id': 51,
                  'name': 'Synthetic Student',
                  'email': 'new-student@example.test',
                },
                'student_profile': {
                  'user_id': 51,
                  'nim': 'NIM-SYNTHETIC-01',
                  'university_name': 'Universitas Contoh',
                  'study_program': 'Teknik Informatika',
                  'whatsapp_number': '081234567890',
                  'profile_photo_path': null,
                },
              }, statusCode: 201);
            }

            expect(request.url.path, '/api/user');
            expect(request.method, 'GET');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-registration-token',
            );
            expect(tokenStore.value, isNull);
            return _jsonResponse(_profileResponse());
          }),
        );
        addTearDown(service.close);

        final user = await service.register(registration: registration);

        expect(user.name, registration.name);
        expect(user.email, registration.email);
        expect(user.id, user.studentProfile?['user_id'].toString());
        expect(user.studentProfile?['nim'], registration.nim);
        expect(
          user.studentProfile?['university_name'],
          registration.universityName,
        );
        expect(
          user.studentProfile?['study_program'],
          registration.studyProgram,
        );
        expect(
          user.studentProfile?['whatsapp_number'],
          registration.whatsappNumber,
        );
        expect(user.studentProfile?['profile_photo_path'], isNull);
        expect(tokenStore.value, 'synthetic-registration-token');
        expect(requests, hasLength(1));
        expect(requests.single.url.path, '/api/auth/register');
      },
    );

    test('does not store token for an invalid registration response', () async {
      final tokenStore = MemoryTokenStore();
      final requests = <http.Request>[];
      final service = AuthService(
        tokenStore: tokenStore,
        client: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'POST');
          expect(request.url.path, '/api/auth/register');
          return _jsonResponse({
            'token': 'test-token',
            'token_type': 'Bearer',
            'user': {'id': 'test-id', 'name': '', 'email': ''},
            'student_profile': {
              'user_id': 'test-id',
              'nim': 'test-nim',
              'university_name': '',
              'study_program': '',
              'whatsapp_number': '',
            },
          }, statusCode: 201);
        }),
      );
      addTearDown(service.close);

      await expectLater(
        service.register(
          registration: const StudentRegistration(
            name: '',
            email: '',
            password: '',
            passwordConfirmation: '',
            nim: '',
            universityName: '',
            studyProgram: '',
            whatsappNumber: '',
          ),
        ),
        throwsA(isA<AuthFailure>()),
      );

      expect(tokenStore.value, isNull);
      expect(requests, hasLength(1));
    });

    test(
      'maps registration validation errors without storing a token',
      () async {
        final tokenStore = MemoryTokenStore();
        final service = AuthService(
          tokenStore: tokenStore,
          client: MockClient(
            (_) async => _jsonResponse({
              'message': 'The given data was invalid.',
              'errors': {
                'email': ['The email has already been taken.'],
              },
            }, statusCode: 422),
          ),
        );
        addTearDown(service.close);

        await expectLater(
          service.register(
            registration: const StudentRegistration(
              name: 'Synthetic Student',
              email: 'existing@example.test',
              password: 'synthetic-password',
              passwordConfirmation: 'synthetic-password',
              nim: 'NIM-SYNTHETIC-02',
              universityName: 'Universitas Contoh',
              studyProgram: 'Teknik Informatika',
              whatsappNumber: '081234567890',
            ),
          ),
          throwsA(
            isA<AuthFailure>().having(
              (error) => error.message,
              'message',
              'Periksa kembali data pendaftaran.',
            ),
          ),
        );
        expect(tokenStore.value, isNull);
      },
    );

    test('maps invalid credentials without exposing request secrets', () async {
      const password = 'synthetic-password';
      final tokenStore = MemoryTokenStore();
      final service = AuthService(
        tokenStore: tokenStore,
        client: MockClient(
          (_) async => _jsonResponse({
            'message': 'Email atau password salah.',
          }, statusCode: 401),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.login(email: 'student@example.test', password: password),
        throwsA(
          isA<AuthFailure>()
              .having(
                (error) => error.message,
                'message',
                'Email atau kata sandi salah.',
              )
              .having(
                (error) => error.message,
                'message',
                isNot(contains(password)),
              ),
        ),
      );
      expect(tokenStore.value, isNull);
    });

    test('rejects inactive accounts and validation failures', () async {
      for (final status in [403, 422]) {
        final service = AuthService(
          tokenStore: MemoryTokenStore(),
          client: MockClient(
            (_) async => _jsonResponse({
              'message': 'Sensitive backend detail is not shown.',
            }, statusCode: status),
          ),
        );
        addTearDown(service.close);

        await expectLater(
          service.login(
            email: 'student@example.test',
            password: 'synthetic-password',
          ),
          throwsA(
            isA<AuthFailure>().having(
              (error) => error.message,
              'message',
              status == 403
                  ? 'Akun tidak aktif atau tidak dapat digunakan.'
                  : 'Periksa kembali format email dan kata sandi.',
            ),
          ),
        );
      }
    });

    test('uses the logout endpoint and deletes the local token', () async {
      final tokenStore = MemoryTokenStore()..value = 'synthetic-bearer-token';
      final service = AuthService(
        tokenStore: tokenStore,
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/auth/logout');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-bearer-token',
          );
          return _jsonResponse({'message': 'Logout berhasil.'});
        }),
      );
      addTearDown(service.close);

      await service.logout();

      expect(tokenStore.value, isNull);
    });
  });
}

Map<String, dynamic> _profileResponse() {
  return {
    'id': 42,
    'name': 'Student',
    'email': 'student@example.test',
    'role': 'student',
    'account_status': 'active',
    'student_profile': {
      'user_id': 42,
      'nim': 'NIM-TEST-42',
      'university_name': 'Universitas Contoh',
      'study_program': 'Teknik Informatika',
      'whatsapp_number': '081234567890',
      'profile_photo_path': null,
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

class MemoryTokenStore implements SessionTokenStore {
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
