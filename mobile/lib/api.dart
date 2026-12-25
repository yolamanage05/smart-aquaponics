import 'dart:convert';
import 'dart:io';

/// Sesi habis atau token ditolak server.
class Unauthorized implements Exception {}

class ApiError implements Exception {
  ApiError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Memakai endpoint /api/* yang sama dengan dashboard web.
class Api {
  Api(this.baseUrl);
  final String baseUrl;
  String? token;
  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 6);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = await _http.openUrl(method, Uri.parse('$baseUrl$path'));
    req.headers.contentType = ContentType.json;
    if (token != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    if (body != null) req.add(utf8.encode(jsonEncode(body)));
    final res = await req.close().timeout(const Duration(seconds: 10));
    final text = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
    if (res.statusCode == 401 && path != '/api/login') throw Unauthorized();
    dynamic data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      data = null;
    }
    if (res.statusCode >= 400 || data == null) {
      throw ApiError(data is Map && data['error'] != null ? '${data['error']}' : 'Server error (${res.statusCode})');
    }
    return data;
  }

  Future<void> login(String username, String password) async {
    final j = await _send('POST', '/api/login', {'username': username, 'password': password});
    token = j['token'] as String;
  }

  Future<void> logout() async {
    try {
      await _send('POST', '/api/logout', {});
    } catch (_) {
      // Tetap keluar walau server tidak terjangkau.
    }
    token = null;
  }

  Future<Map<String, dynamic>> state() async => await _send('GET', '/api/state') as Map<String, dynamic>;

  Future<List<Map<String, dynamic>>> history(String id, int seconds) async {
    final since = DateTime.now().millisecondsSinceEpoch - seconds * 1000;
    final j = await _send('GET', '/api/history/$id?since=$since') as List;
    return j.cast<Map<String, dynamic>>();
  }

  Future<void> command(String id, String key, String value) async =>
      _send('POST', '/api/command', {'id': id, 'key': key, 'value': value});

  Future<void> config(String id, Map<String, String> cfg) async => _send('POST', '/api/config', {'id': id, 'cfg': cfg});
}
