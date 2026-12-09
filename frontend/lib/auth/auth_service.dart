import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api',
);

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class SessionTokenStore {
  Future<String?> read();

  Future<void> write(String token);

  Future<void> delete();
}

class SecureSessionTokenStore implements SessionTokenStore {
  SecureSessionTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'sanctum_bearer_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> delete() => _storage.delete(key: _tokenKey);
}

class StudentRegistration {
  const StudentRegistration({
    required this.name,
    required this.email,
    required this.password,
    required this.passwordConfirmation,
    required this.nim,
    required this.universityName,
    required this.studyProgram,
    required this.whatsappNumber,
  });

  final String name;
  final String email;
  final String password;
  final String passwordConfirmation;
  final String nim;
  final String universityName;
  final String studyProgram;
  final String whatsappNumber;

  Map<String, String> toRequestBody() => {
    'name': name,
    'email': email,
    'password': password,
    'password_confirmation': passwordConfirmation,
    'nim': nim,
    'university_name': universityName,
    'study_program': studyProgram,
    'whatsapp_number': whatsappNumber,
  };
}

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.name,
    required this.email,
    required this.studentProfile,
  });

  final String id;
  final String name;
  final String email;
  final Map<String, dynamic>? studentProfile;

  factory AuthenticatedUser.fromApiJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final profile = json['student_profile'];

    if ((id is! int && id is! String) ||
        name is! String ||
        email is! String ||
        !json.containsKey('student_profile') ||
        (profile != null && profile is! Map<String, dynamic>)) {
      throw const AuthFailure('Respons profil dari server tidak valid.');
    }

    return AuthenticatedUser(
      id: id.toString(),
      name: name,
      email: email,
      studentProfile: profile == null
          ? null
          : Map<String, dynamic>.from(profile),
    );
  }

  factory AuthenticatedUser.fromRegistrationResponse(
    Map<String, dynamic> json,
  ) {
    final user = json['user'];
    final profile = json['student_profile'];

    if (user is! Map<String, dynamic> || profile is! Map<String, dynamic>) {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    final userId = profile['user_id'];
    final photoPath = profile['profile_photo_path'];
    if (!profile.containsKey('nim') ||
        !profile.containsKey('university_name') ||
        !profile.containsKey('study_program') ||
        !profile.containsKey('whatsapp_number') ||
        !profile.containsKey('profile_photo_path') ||
        (userId is! int && userId is! String) ||
        profile['nim'] is! String ||
        profile['university_name'] is! String ||
        profile['study_program'] is! String ||
        profile['whatsapp_number'] is! String ||
        (photoPath != null && photoPath is! String)) {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    return AuthenticatedUser.fromApiJson({...user, 'student_profile': profile});
  }
}

class AuthService {
  AuthService({
    http.Client? client,
    SessionTokenStore? tokenStore,
    String baseUrl = apiBaseUrl,
  }) : _client = client ?? http.Client(),
       _tokenStore = tokenStore ?? SecureSessionTokenStore(),
       _baseUrl = _normalizeBaseUrl(baseUrl);

  final http.Client _client;
  final SessionTokenStore _tokenStore;
  final String _baseUrl;
  String? _activeToken;

  static String _normalizeBaseUrl(String baseUrl) {
    final normalized = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(baseUrl, 'baseUrl', 'Must be an absolute URL.');
    }
    return normalized;
  }

  Future<AuthenticatedUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode, loginRequest: true);
    }

    final payload = _decodeObject(response.body);
    final token = payload['token'];
    if (token is! String ||
        token.isEmpty ||
        payload['token_type'] != 'Bearer') {
      throw const AuthFailure('Respons login dari server tidak valid.');
    }

    final user = await _loadUser(token);
    await _tokenStore.write(token);
    _activeToken = token;

    return user;
  }

  Future<AuthenticatedUser> register({
    required StudentRegistration registration,
  }) async {
    final response = await _send(
      'POST',
      '/auth/register',
      body: registration.toRequestBody(),
    );
    if (response.statusCode != 201) {
      throw _failureForStatus(response.statusCode, registrationRequest: true);
    }

    final payload = _decodeObject(response.body);
    final token = payload['token'];
    if (token is! String ||
        token.isEmpty ||
        payload['token_type'] != 'Bearer') {
      throw const AuthFailure('Respons pendaftaran dari server tidak valid.');
    }

    final user = AuthenticatedUser.fromRegistrationResponse(payload);
    await _tokenStore.write(token);
    _activeToken = token;

    return user;
  }

  Future<AuthenticatedUser> _loadUser(String token) async {
    final response = await _send('GET', '/user', token: token);
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    return AuthenticatedUser.fromApiJson(_decodeObject(response.body));
  }

  Future<AuthenticatedUser?> restoreSession() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) {
      return null;
    }

    final response = await _send('GET', '/user', token: token);
    if (response.statusCode == 401 || response.statusCode == 403) {
      await _tokenStore.delete();
      _activeToken = null;
      return null;
    }
    if (response.statusCode != 200) {
      throw _failureForStatus(response.statusCode);
    }

    final user = AuthenticatedUser.fromApiJson(_decodeObject(response.body));
    _activeToken = token;
    return user;
  }

  Future<void> logout() async {
    final token = _activeToken ?? await _tokenStore.read();
    try {
      if (token != null && token.isNotEmpty) {
        final response = await _send('POST', '/auth/logout', token: token);
        if (response.statusCode != 200 && response.statusCode != 401) {
          throw _failureForStatus(response.statusCode);
        }
      }
    } finally {
      _activeToken = null;
      await _tokenStore.delete();
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    String? token,
    Map<String, String>? body,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = Uri.parse('$_baseUrl$path');
    try {
      final request = switch (method) {
        'POST' => _client.post(
          uri,
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'GET' => _client.get(uri, headers: headers),
        _ => throw ArgumentError.value(method, 'method'),
      };
      return await request.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthFailure('Koneksi ke server terlalu lama. Coba lagi.');
    } on http.ClientException {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa jaringan dan alamat API.',
      );
    }
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      throw const AuthFailure('Respons server tidak valid. Coba lagi.');
    }
    throw const AuthFailure('Respons server tidak valid. Coba lagi.');
  }

  AuthFailure _failureForStatus(
    int statusCode, {
    bool loginRequest = false,
    bool registrationRequest = false,
  }) {
    return switch (statusCode) {
      401 => AuthFailure(
        loginRequest
            ? 'Email atau kata sandi salah.'
            : 'Sesi tidak valid. Silakan masuk kembali.',
      ),
      403 => const AuthFailure('Akun tidak aktif atau tidak dapat digunakan.'),
      422 => AuthFailure(
        registrationRequest
            ? 'Periksa kembali data pendaftaran.'
            : 'Periksa kembali format email dan kata sandi.',
      ),
      429 => const AuthFailure(
        'Terlalu banyak percobaan. Coba lagi sebentar lagi.',
      ),
      >= 500 => const AuthFailure('Server sedang bermasalah. Coba lagi nanti.'),
      _ => const AuthFailure('Permintaan tidak dapat diproses. Coba lagi.'),
    };
  }

  void close() {
    _client.close();
  }
}
