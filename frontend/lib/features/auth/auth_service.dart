import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:smartstroy_frontend/features/auth/auth_models.dart';

class AuthService {
  AuthService({
    http.Client? client,
    FlutterSecureStorage? storage,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage(),
       _baseUrl =
           (baseUrl ??
                   const String.fromEnvironment(
                     'API_BASE_URL',
                     defaultValue: 'http://localhost:3000',
                   ))
               .replaceFirst(RegExp(r'/+$'), '');

  static const _accessTokenKey = 'smartstroy.access_token';
  static const _refreshTokenKey = 'smartstroy.refresh_token';

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final String _baseUrl;
  String? _accessToken;

  Future<AuthUser?> restoreSession() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null) return null;

    try {
      final response = await _client.post(
        _uri('/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': refreshToken}),
      );
      final payload = _decodeResponse(response);
      await _saveTokens(payload);
      return AuthUser.fromJson(payload['user'] as Map<String, dynamic>);
    } on AuthException catch (error) {
      if (error.statusCode == 401) {
        await _clearTokens();
        return null;
      }
      rethrow;
    }
  }

  Future<AuthUser> login(String email, String password) async {
    final response = await _send(
      'POST',
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    final payload = _decodeResponse(response);
    await _saveTokens(payload);
    return AuthUser.fromJson(payload['user'] as Map<String, dynamic>);
  }

  Future<void> register(RegistrationDetails details) async {
    final response = await _send(
      'POST',
      '/auth/register',
      body: details.toJson(),
    );
    _decodeResponse(response);
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    try {
      if (refreshToken != null) {
        final response = await _send(
          'POST',
          '/auth/logout',
          body: {'refreshToken': refreshToken},
        );
        _decodeResponse(response);
      }
    } finally {
      await _clearTokens();
    }
  }

  Future<List<ManagedUser>> getUsers() async {
    final response = await _authorizedRequest('GET', '/users');
    final payload = _decodeResponse(response);
    return (payload as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(ManagedUser.fromJson)
        .toList();
  }

  Future<dynamic> apiRequest(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final response = await _authorizedRequest(method, path, body: body);
    return _decodeResponse(response);
  }

  Future<dynamic> apiMultipartRequest(
    String method,
    String path, {
    Map<String, String> fields = const {},
    Uint8List? fileBytes,
    String? fileName,
    String fileField = 'image',
  }) async {
    var response = await _sendMultipart(
      method,
      path,
      fields: fields,
      fileBytes: fileBytes,
      fileName: fileName,
      fileField: fileField,
    );
    if (response.statusCode == 401) {
      await _refreshAccessToken();
      response = await _sendMultipart(
        method,
        path,
        fields: fields,
        fileBytes: fileBytes,
        fileName: fileName,
        fileField: fileField,
      );
    }
    return _decodeResponse(response);
  }

  String assetUrl(String path) {
    if (Uri.tryParse(path)?.hasAuthority ?? false) return path;
    return '$_baseUrl$path';
  }

  Future<ManagedUser> createUser({
    required String email,
    required String fullName,
    required String password,
    required String roleCode,
  }) async {
    final response = await _authorizedRequest(
      'POST',
      '/users',
      body: {
        'email': email.trim(),
        'fullName': fullName.trim(),
        'password': password,
        'roleCode': roleCode,
      },
    );
    return ManagedUser.fromJson(
      _decodeResponse(response) as Map<String, dynamic>,
    );
  }

  Future<ManagedUser> updateUser({
    required String userId,
    required String email,
    required String fullName,
    String? roleCode,
  }) async {
    final body = <String, Object?>{
      'email': email.trim(),
      'fullName': fullName.trim(),
    };
    if (roleCode != null) body['roleCode'] = roleCode;
    final response = await _authorizedRequest(
      'PATCH',
      '/users/$userId',
      body: body,
    );
    return ManagedUser.fromJson(
      _decodeResponse(response) as Map<String, dynamic>,
    );
  }

  Future<ManagedUser> setUserActive(String userId, bool isActive) async {
    final response = await _authorizedRequest(
      'PATCH',
      '/users/$userId/status',
      body: {'isActive': isActive},
    );
    return ManagedUser.fromJson(
      _decodeResponse(response) as Map<String, dynamic>,
    );
  }

  Future<http.Response> _authorizedRequest(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    var response = await _send(method, path, body: body, authorized: true);
    if (response.statusCode == 401) {
      await _refreshAccessToken();
      response = await _send(method, path, body: body, authorized: true);
    }
    return response;
  }

  Future<void> _refreshAccessToken() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null) {
      await _clearTokens();
      throw const AuthException('Сессия истекла. Войдите снова.');
    }
    try {
      final response = await _client.post(
        _uri('/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': refreshToken}),
      );
      final payload = _decodeResponse(response);
      await _saveTokens(payload);
    } on AuthException catch (error) {
      if (error.statusCode == 401) await _clearTokens();
      rethrow;
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool authorized = false,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authorized && _accessToken != null) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    final request = http.Request(method, _uri(path))..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    try {
      return await http.Response.fromStream(await _client.send(request));
    } on http.ClientException {
      throw const AuthException('Не удалось подключиться к серверу.');
    }
  }

  Future<http.Response> _sendMultipart(
    String method,
    String path, {
    required Map<String, String> fields,
    required Uint8List? fileBytes,
    required String? fileName,
    required String fileField,
  }) async {
    final request = http.MultipartRequest(method, _uri(path));
    if (_accessToken != null) {
      request.headers['Authorization'] = 'Bearer $_accessToken';
    }
    request.fields.addAll(fields);
    if (fileBytes != null) {
      if (fileName == null || fileName.isEmpty) {
        throw ArgumentError.value(fileName, 'fileName', 'Must not be empty.');
      }
      request.files.add(
        http.MultipartFile.fromBytes(fileField, fileBytes, filename: fileName),
      );
    }
    try {
      return await http.Response.fromStream(await _client.send(request));
    } on http.ClientException {
      throw const AuthException('Не удалось подключиться к серверу.');
    }
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  dynamic _decodeResponse(http.Response response) {
    dynamic payload;
    if (response.body.isNotEmpty) {
      payload = jsonDecode(response.body);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload is Map<String, dynamic>
          ? payload['message']
          : null;
      final detail = message is List
          ? message.join(', ')
          : message is String
          ? message
          : 'Ошибка запроса';
      throw AuthException(detail, statusCode: response.statusCode);
    }
    return payload;
  }

  Future<void> _saveTokens(Map<String, dynamic> payload) async {
    _accessToken = payload['accessToken'] as String;
    await _storage.write(key: _accessTokenKey, value: _accessToken);
    await _storage.write(
      key: _refreshTokenKey,
      value: payload['refreshToken'] as String,
    );
  }

  Future<void> _clearTokens() async {
    _accessToken = null;
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  void close() => _client.close();
}
