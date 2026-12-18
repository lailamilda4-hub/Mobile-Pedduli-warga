import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../models/complaint.dart';
import '../models/user.dart';

class ComplaintApiException implements Exception {
  const ComplaintApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final User user;
}

class ComplaintApi {
  ComplaintApi({
    http.Client? client,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _baseUrl =
            (baseUrl ?? _defaultBaseUrl()).replaceFirst(RegExp(r'/$'), '');

  static String _defaultBaseUrl() {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) return configuredUrl;

    if (kIsWeb) return '${Uri.base.origin}/api';

    return 'https://fleshed-shortcut-going.ngrok-free.dev/api';
  }

  final http.Client _client;
  final String _baseUrl;
  String? _token;

  void setToken(String? token) => _token = token;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final result = await _request('POST', '/auth/login', body: {
      'email': email.trim(),
      'password': password,
    }) as Map<String, dynamic>;

    return _sessionFromJson(result);
  }

  Future<AuthSession> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final result = await _request('POST', '/auth/register', body: {
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'password': password,
    }) as Map<String, dynamic>;

    return _sessionFromJson(result);
  }

  AuthSession _sessionFromJson(Map<String, dynamic> json) {
    final token = json['token'];
    final user = json['user'];

    if (token is! String || user is! Map<String, dynamic>) {
      throw const ComplaintApiException(
        'Format sesi dari API tidak valid.',
      );
    }

    _token = token;

    return AuthSession(
      token: token,
      user: User.fromJson(user),
    );
  }

  Future<User> currentUser() async {
    final result = await _request('GET', '/auth/me') as Map<String, dynamic>;

    final user = result['user'];

    if (user is! Map<String, dynamic>) {
      throw const ComplaintApiException(
        'Format profil dari API tidak valid.',
      );
    }

    return User.fromJson(user);
  }

  Future<void> logout() async {
    if (_token == null) return;

    await _request('POST', '/auth/logout', body: {});
    _token = null;
  }

  Future<List<Complaint>> listComplaints() async {
    final response = await _request('GET', '/complaints') as List<dynamic>;

    return response
        .map((item) => Complaint.fromJson(
              item as Map<String, dynamic>,
            ))
        .toList();
  }

  Future<Complaint> createComplaint({
    required String title,
    required String category,
    required String location,
    required String description,
    XFile? photo,
  }) async {
    final uri = Uri.parse('$_baseUrl/complaints');

    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_authorizationHeaders())
      ..fields.addAll({
        'title': title,
        'category': category,
        'location': location,
        'description': description,
      });

    if (photo != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'photo',
          await photo.readAsBytes(),
          filename: photo.name,
        ),
      );
    }

    late final http.Response response;

    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 30)),
      );
    } on Exception catch (error) {
      throw ComplaintApiException(
        'Tidak dapat mengunggah pengaduan. '
        'Pastikan API PHP dan MySQL berjalan. ($error)',
      );
    }

    final result = _decodeResponse(response);

    return Complaint.fromJson(
      result as Map<String, dynamic>,
    );
  }

  Future<Uint8List> complaintPhoto(int id) async {
    return _loadComplaintPhoto(id, 'photo');
  }

  Future<Uint8List> completionPhoto(int id) async {
    return _loadComplaintPhoto(id, 'completion-photo');
  }

  Future<Uint8List> _loadComplaintPhoto(int id, String photoType) async {
    final uri = Uri.parse('$_baseUrl/complaints/$id/$photoType');

    late final http.Response response;

    try {
      response = await _client
          .get(uri, headers: _authorizationHeaders())
          .timeout(const Duration(seconds: 15));
    } on Exception catch (error) {
      throw ComplaintApiException(
        'Foto bukti tidak dapat dimuat. ($error)',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decodeResponse(response);
    }

    return response.bodyBytes;
  }

  Future<Complaint> updateStatus({
    required int id,
    required String status,
    required String response,
    XFile? completionPhoto,
  }) async {
    final uri = Uri.parse('$_baseUrl/complaints/$id/status');
    final dynamic result;

    if (completionPhoto == null) {
      result = await _request(
        'PATCH',
        '/complaints/$id/status',
        body: {
          'status': status,
          'response': response,
        },
      );
    } else {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(_authorizationHeaders())
        ..fields.addAll({
          'status': status,
          'response': response,
        });

      late final http.Response httpResponse;
      try {
        request.files.add(
          http.MultipartFile.fromBytes(
            'completion_photo',
            await completionPhoto.readAsBytes(),
            filename: completionPhoto.name,
          ),
        );
        httpResponse = await http.Response.fromStream(
          await _client.send(request).timeout(const Duration(seconds: 30)),
        );
      } on Exception catch (error) {
        throw ComplaintApiException(
          'Foto bukti penyelesaian tidak dapat diunggah. '
          'Pastikan API PHP dan MySQL berjalan. ($error)',
        );
      }

      result = _decodeResponse(httpResponse);
    }

    return Complaint.fromJson(
      result as Map<String, dynamic>,
    );
  }

  Future<List<ManagedUser>> listUsers() async {
    final response = await _request('GET', '/admin/users') as List<dynamic>;

    return response
        .map((item) => ManagedUser.fromJson(
              item as Map<String, dynamic>,
            ))
        .toList();
  }

  Future<ManagedUser> createManagedUser({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    final result = await _request(
      'POST',
      '/admin/users',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'role': role,
      },
    );

    return ManagedUser.fromJson(
      result as Map<String, dynamic>,
    );
  }

  Future<ManagedUser> updateManagedUser({
    required int id,
    required String role,
    required bool isActive,
  }) async {
    final result = await _request(
      'PATCH',
      '/admin/users/$id',
      body: {
        'role': role,
        'is_active': isActive,
      },
    );

    return ManagedUser.fromJson(
      result as Map<String, dynamic>,
    );
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = _authorizationHeaders();

    late final http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15));
          break;

        case 'POST':
          response = await _client
              .post(
                uri,
                headers: {
                  ...headers,
                  'Content-Type': 'application/json',
                },
                body: jsonEncode(body),
              )
              .timeout(const Duration(seconds: 15));
          break;

        case 'PATCH':
          response = await _client
              .patch(
                uri,
                headers: {
                  ...headers,
                  'Content-Type': 'application/json',
                },
                body: jsonEncode(body),
              )
              .timeout(const Duration(seconds: 15));
          break;

        default:
          throw const ComplaintApiException(
            'Metode API tidak didukung.',
          );
      }
    } on ComplaintApiException {
      rethrow;
    } on Exception catch (error) {
      throw ComplaintApiException(
        'Tidak dapat terhubung ke server pengaduan. '
        'Pastikan API PHP dan MySQL berjalan. ($error)',
      );
    }

    return _decodeResponse(response);
  }

  Map<String, String> _authorizationHeaders() => {
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  dynamic _decodeResponse(http.Response response) {
    dynamic payload;

    try {
      payload = jsonDecode(
        utf8.decode(response.bodyBytes),
      );
    } on FormatException {
      throw ComplaintApiException(
        'Server mengirim respons yang tidak dapat dibaca '
        '(HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload is Map<String, dynamic>
          ? payload['error'] as String? ?? 'Permintaan gagal.'
          : 'Permintaan gagal.';

      throw ComplaintApiException(
        '$message (HTTP ${response.statusCode})',
      );
    }

    if (payload is! Map<String, dynamic> || payload['data'] == null) {
      throw const ComplaintApiException(
        'Format respons API tidak valid.',
      );
    }

    return payload['data'];
  }
}
