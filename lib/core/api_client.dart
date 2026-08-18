import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);

  @override
  String toString() => message;
}

/// Thin JSON REST client for the self-hosted Node backend. Mirrors the shape
/// of the old `Supabase.instance.client` static accessor so every repository
/// only had to swap its fetch mechanism, not its call sites.
class ApiClient {
  ApiClient._();

  static const _tokenKey = 'auth_token';
  static String? _token;

  static String? get token => _token;

  /// Loads any previously-persisted session token — call once at app startup.
  static Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
  }

  static Future<void> setToken(String token) async {
    _token = token;
    // Persisting the token is a nice-to-have (keeps the session across app
    // restarts) — the in-memory token above is what auth actually relies on
    // for the current session, so a flaky platform channel here shouldn't
    // fail the login that already succeeded against the backend.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (_) {}
  }

  static Future<void> clearToken() async {
    _token = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  static Uri _uri(String path, [Map<String, dynamic>? query]) {
    final withoutQuery = Uri.parse('${ApiConfig.baseUrl}$path');
    if (query == null || query.isEmpty) return withoutQuery;
    return withoutQuery.replace(
      queryParameters: {
        ...withoutQuery.queryParameters,
        for (final e in query.entries)
          if (e.value != null) e.key: e.value.toString(),
      },
    );
  }

  static dynamic _decode(http.Response res) {
    if (res.statusCode == 204 || res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  static dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return _decode(res);
    String message = 'request failed (${res.statusCode})';
    try {
      final decoded = _decode(res);
      if (decoded is Map && decoded['error'] != null) message = decoded['error'].toString();
    } catch (_) {
      // ignore body parse failure, use the generic message
    }
    throw ApiException(res.statusCode, message);
  }

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final res = await http.get(_uri(path, query), headers: _headers);
    return _handle(res);
  }

  /// Like [get], but for a binary (e.g. PDF) response instead of JSON — a
  /// non-2xx response is still assumed to carry a JSON `{error}` body (the
  /// shape every route's error handler returns) and surfaced the same way
  /// [_handle] does for the JSON endpoints.
  static Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    final res = await http.get(_uri(path, query), headers: _headers);
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    String message = 'request failed (${res.statusCode})';
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map && decoded['error'] != null) message = decoded['error'].toString();
    } catch (_) {
      // ignore body parse failure, use the generic message
    }
    throw ApiException(res.statusCode, message);
  }

  static Future<dynamic> post(String path, {Object? body}) async {
    final res = await http.post(_uri(path), headers: _headers, body: body != null ? jsonEncode(body) : null);
    return _handle(res);
  }

  static Future<dynamic> patch(String path, {Object? body}) async {
    final res = await http.patch(_uri(path), headers: _headers, body: body != null ? jsonEncode(body) : null);
    return _handle(res);
  }

  static Future<dynamic> put(String path, {Object? body}) async {
    final res = await http.put(_uri(path), headers: _headers, body: body != null ? jsonEncode(body) : null);
    return _handle(res);
  }

  static Future<dynamic> delete(String path) async {
    final res = await http.delete(_uri(path), headers: _headers);
    return _handle(res);
  }
}
