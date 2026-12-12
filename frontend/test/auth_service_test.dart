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
        expect(user.role, 'student');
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
        expect(user.role, 'student');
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

    test(
      'loads and parses catalog items with the stored bearer token',
      () async {
        final tokenStore = MemoryTokenStore()
          ..value = 'synthetic-catalog-token';
        final requests = <http.Request>[];
        final service = AuthService(
          baseUrl: 'http://localhost:8000/api',
          tokenStore: tokenStore,
          client: MockClient((request) async {
            requests.add(request);
            expect(request.method, 'GET');
            expect(request.url.path, '/api/items');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-catalog-token',
            );
            return _jsonResponse({
              'data': [
                {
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
                  'images': [
                    {
                      'id': 15,
                      'url':
                          'http://localhost:8000/api/items/27/images/15/file',
                      'is_primary': true,
                      'sort_order': 0,
                    },
                  ],
                },
              ],
            });
          }),
        );
        addTearDown(service.close);

        final items = await service.loadItems();

        expect(requests, hasLength(1));
        expect(items, hasLength(1));
        expect(items.single.id, '27');
        expect(items.single.ownerId, '8');
        expect(items.single.categoryId, '3');
        expect(items.single.title, 'Kamera Analog');
        expect(items.single.dailyPrice, '25000.00');
        expect(items.single.itemCondition, 'like_new');
        expect(items.single.conditionNotes, isNull);
        expect(items.single.listingStatus, 'active');
        expect(items.single.primaryImage?.id, '15');
        expect(
          items.single.primaryImage?.url,
          'http://localhost:8000/api/items/27/images/15/file',
        );
      },
    );

    test('loads and parses item detail with the stored bearer token', () async {
      final tokenStore = MemoryTokenStore()..value = 'synthetic-detail-token';
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'GET');
          expect(request.url.path, '/api/items/27');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-detail-token',
          );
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
              'images': [
                {
                  'id': 15,
                  'url': 'http://localhost:8000/api/items/27/images/15/file',
                  'is_primary': true,
                  'sort_order': 0,
                },
              ],
            },
          });
        }),
      );
      addTearDown(service.close);

      final item = await service.loadItemDetail('27');

      expect(requests, hasLength(1));
      expect(item.id, '27');
      expect(item.ownerId, '8');
      expect(item.categoryId, '3');
      expect(item.title, 'Kamera Analog');
      expect(item.description, 'Kamera untuk kebutuhan fotografi.');
      expect(item.dailyPrice, '25000.00');
      expect(item.itemCondition, 'like_new');
      expect(item.conditionNotes, 'Lensa bersih.');
      expect(item.listingStatus, 'active');
      expect(item.createdAt, '2026-12-10T09:00:00.000000Z');
      expect(item.updatedAt, '2026-12-10T09:00:00.000000Z');
      expect(item.images, hasLength(1));
      expect(item.images.single.id, '15');
      expect(
        item.images.single.url,
        'http://localhost:8000/api/items/27/images/15/file',
      );
      expect(item.images.single.isPrimary, isTrue);
      expect(item.images.single.sortOrder, 0);
    });

    test('loads both rental request listings with bearer auth and parses summaries', () async {
      final tokenStore = MemoryTokenStore()
        ..value = 'synthetic-rental-list-token';
      final requests = <http.Request>[];
      final service = AuthService(
        baseUrl: 'http://localhost:8000/api',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'GET');
          expect(
            request.headers['authorization'],
            'Bearer synthetic-rental-list-token',
          );
          expect(
            request.url.path,
            anyOf('/api/my/rental-requests', '/api/incoming/rental-requests'),
          );

          final id = request.url.path == '/api/my/rental-requests' ? 64 : 65;
          return _jsonResponse({
            'data': [
              {
                'id': id,
                'item_id': 27,
                'borrower_id': 10,
                'request_message': null,
                'status': 'negotiating',
                'cancelled_at': null,
                'created_at': '2026-12-10T09:00:00.000000Z',
                'item': {
                  'id': 27,
                  'owner_id': 8,
                  'category_id': 3,
                  'title': 'Tripod Foto',
                  'description': 'Tripod sintetis untuk pengujian.',
                  'daily_price': '25000.00',
                  'item_condition': 'good',
                  'condition_notes': null,
                  'listing_status': 'active',
                  'created_at': '2026-12-10T09:00:00.000000Z',
                  'updated_at': '2026-12-10T09:00:00.000000Z',
                },
                'owner': {'id': 8, 'name': 'Synthetic Owner'},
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
        }),
      );
      addTearDown(service.close);

      final submitted = await service.loadMyRentalRequests();
      final incoming = await service.loadIncomingRentalRequests();

      expect(requests, hasLength(2));
      expect(requests[0].url.path, '/api/my/rental-requests');
      expect(requests[1].url.path, '/api/incoming/rental-requests');
      for (final listing in [submitted, incoming]) {
        expect(listing, hasLength(1));
        expect(listing.single.itemTitle, 'Tripod Foto');
        expect(listing.single.ownerName, 'Synthetic Owner');
        expect(listing.single.borrowerName, 'Synthetic Borrower');
        expect(listing.single.status, 'negotiating');
        expect(
          listing.single.latestNegotiation?.proposedDailyPrice,
          '23000.00',
        );
        expect(listing.single.latestNegotiation?.status, 'pending');
      }
      expect(submitted.single.id, '64');
      expect(incoming.single.id, '65');
    });

    test(
      'submits rental requests with the bearer token and UTC instants',
      () async {
        final tokenStore = MemoryTokenStore()
          ..value = 'synthetic-request-token';
        final requests = <http.Request>[];
        final service = AuthService(
          baseUrl: 'http://localhost:8000/api',
          tokenStore: tokenStore,
          client: MockClient((request) async {
            requests.add(request);
            expect(request.method, 'POST');
            expect(request.url.path, '/api/items/27/rental-requests');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-request-token',
            );
            return _jsonResponse({
              'data': {'id': 64, 'status': 'pending'},
            }, statusCode: 201);
          }),
        );
        addTearDown(service.close);
        final startAt = DateTime.utc(2035, 5, 10, 9);
        final dueAt = startAt.add(const Duration(hours: 24));

        await service.submitRentalRequest(
          itemId: '27',
          proposedDailyPrice: '42.75',
          proposedStartAt: startAt,
          proposedDueAt: dueAt,
        );
        await service.submitRentalRequest(
          itemId: '27',
          proposedDailyPrice: '42.75',
          proposedStartAt: startAt,
          proposedDueAt: dueAt,
          requestMessage: '  Pesan sintetis  ',
        );

        expect(requests, hasLength(2));
        final firstPayload =
            jsonDecode(requests.first.body) as Map<String, dynamic>;
        expect(firstPayload, {
          'proposed_daily_price': '42.75',
          'proposed_start_at': '2035-05-10T09:00:00.000Z',
          'proposed_due_at': '2035-05-11T09:00:00.000Z',
        });
        expect(firstPayload, isNot(contains('request_message')));
        expect(firstPayload, isNot(contains('borrower_id')));
        expect(firstPayload, isNot(contains('proposer_id')));
        expect(jsonDecode(requests.last.body), {
          'proposed_daily_price': '42.75',
          'proposed_start_at': '2035-05-10T09:00:00.000Z',
          'proposed_due_at': '2035-05-11T09:00:00.000Z',
          'request_message': 'Pesan sintetis',
        });
      },
    );

    test(
      'maps rental request authorization, availability and validation errors',
      () async {
        final cases = [
          (
            status: 401,
            body: {'message': 'Sensitive authentication detail.'},
            expected: 'Sesi tidak valid. Silakan masuk kembali.',
          ),
          (
            status: 403,
            body: {
              'message': 'Pemilik barang tidak dapat mengajukan permintaan.',
            },
            expected: 'Pemilik barang tidak dapat mengajukan permintaan.',
          ),
          (
            status: 404,
            body: {'message': 'Sensitive unavailable-item reason.'},
            expected: 'Pengajuan tidak dapat diproses. Silakan coba lagi.',
          ),
          (
            status: 409,
            body: {
              'message':
                  'Anda masih memiliki permintaan aktif untuk barang ini.',
            },
            expected: 'Anda masih memiliki permintaan aktif untuk barang ini.',
          ),
          (
            status: 422,
            body: {
              'message': 'The given data was invalid.',
              'errors': {
                'proposed_start_at': [
                  'Waktu mulai peminjaman tidak boleh sebelum waktu sekarang.',
                ],
              },
            },
            expected:
                'Waktu mulai peminjaman tidak boleh sebelum waktu sekarang.',
          ),
        ];

        for (final testCase in cases) {
          final service = AuthService(
            tokenStore: MemoryTokenStore()..value = 'synthetic-request-token',
            client: MockClient(
              (_) async =>
                  _jsonResponse(testCase.body, statusCode: testCase.status),
            ),
          );
          addTearDown(service.close);

          await expectLater(
            service.submitRentalRequest(
              itemId: '27',
              proposedDailyPrice: '42.75',
              proposedStartAt: DateTime.utc(2035, 5, 10, 9),
              proposedDueAt: DateTime.utc(2035, 5, 11, 9),
            ),
            throwsA(
              isA<AuthFailure>().having(
                (error) => error.message,
                'message',
                testCase.expected,
              ),
            ),
          );
        }
      },
    );

    test('maps item detail 404 without inventing its cause', () async {
      final service = AuthService(
        tokenStore: MemoryTokenStore()..value = 'synthetic-detail-token',
        client: MockClient(
          (_) async => _jsonResponse({
            'message': 'Sensitive resource detail.',
          }, statusCode: 404),
        ),
      );
      addTearDown(service.close);

      await expectLater(
        service.loadItemDetail('27'),
        throwsA(
          isA<AuthFailure>()
              .having(
                (error) => error.message,
                'message',
                'Detail barang tidak dapat ditampilkan.',
              )
              .having(
                (error) => error.message,
                'message',
                isNot(contains('Sensitive resource detail')),
              ),
        ),
      );
    });

    test(
      'loads same-origin item image with bearer and without redirects',
      () async {
        final requests = <http.Request>[];
        final service = AuthService(
          baseUrl: 'https://api.pinjamin.test:8443/api',
          tokenStore: MemoryTokenStore()..value = 'synthetic-image-token',
          client: MockClient((request) async {
            requests.add(request);
            expect(request.url.origin, 'https://api.pinjamin.test:8443');
            expect(
              request.headers['authorization'],
              'Bearer synthetic-image-token',
            );
            expect(request.followRedirects, isFalse);
            return http.Response.bytes(
              [137, 80, 78, 71],
              200,
              headers: const {'content-type': 'image/png'},
            );
          }),
        );
        addTearDown(service.close);

        final bytes = await service.loadItemImage(
          'https://api.pinjamin.test:8443/api/items/27/images/15/file',
        );

        expect(bytes, [137, 80, 78, 71]);
        expect(requests, hasLength(1));
      },
    );

    test(
      'rejects image URL with a different scheme, host, or port before request',
      () async {
        var requestCount = 0;
        final service = AuthService(
          baseUrl: 'https://api.pinjamin.test:8443/api',
          tokenStore: MemoryTokenStore()..value = 'synthetic-image-token',
          client: MockClient((request) async {
            requestCount++;
            return http.Response.bytes([1], 200);
          }),
        );
        addTearDown(service.close);

        for (final imageUrl in [
          'http://api.pinjamin.test:8443/api/items/27/images/15/file',
          'https://other.pinjamin.test:8443/api/items/27/images/15/file',
          'https://api.pinjamin.test:8444/api/items/27/images/15/file',
        ]) {
          await expectLater(
            service.loadItemImage(imageUrl),
            throwsA(isA<AuthFailure>()),
          );
        }

        expect(requestCount, 0);
      },
    );

    test(
      'does not follow a same-origin image redirect to another origin',
      () async {
        final requests = <http.Request>[];
        final service = AuthService(
          baseUrl: 'https://api.pinjamin.test:8443/api',
          tokenStore: MemoryTokenStore()..value = 'synthetic-image-token',
          client: MockClient((request) async {
            requests.add(request);
            return http.Response(
              '',
              302,
              headers: const {
                'location': 'https://other.pinjamin.test/image.png',
              },
            );
          }),
        );
        addTearDown(service.close);

        await expectLater(
          service.loadItemImage(
            'https://api.pinjamin.test:8443/api/items/27/images/15/file',
          ),
          throwsA(isA<AuthFailure>()),
        );

        expect(requests, hasLength(1));
        expect(requests.single.url.origin, 'https://api.pinjamin.test:8443');
      },
    );

    test('returns an empty catalog when the API data list is empty', () async {
      final service = AuthService(
        tokenStore: MemoryTokenStore()..value = 'synthetic-catalog-token',
        client: MockClient((_) async => _jsonResponse({'data': <Object>[]})),
      );
      addTearDown(service.close);

      expect(await service.loadItems(), isEmpty);
    });

    test(
      'maps catalog server errors without exposing response details',
      () async {
        final service = AuthService(
          tokenStore: MemoryTokenStore()..value = 'synthetic-catalog-token',
          client: MockClient(
            (_) async => _jsonResponse({
              'message': 'Sensitive backend detail.',
            }, statusCode: 500),
          ),
        );
        addTearDown(service.close);

        await expectLater(
          service.loadItems(),
          throwsA(
            isA<AuthFailure>().having(
              (error) => error.message,
              'message',
              'Server sedang bermasalah. Coba lagi nanti.',
            ),
          ),
        );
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
