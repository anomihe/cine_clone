import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../utils/app_logger.dart';
import '../brand.dart';

/// A failed API call, with a message that is safe to show to people.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details]);

  final int status;
  final String code;
  final String message;
  final Map<String, dynamic>? details;

  bool get isNetwork => status == 0;
  bool get isUnauthorized => status == 401;
  bool get isLimitReached => code == 'LIMIT_REACHED';

  factory ApiException.fromResponse(int status, dynamic body) {
    final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
    final error = map['error'];
    final raw = map['message'] ?? (error is Map ? error['message'] : null);
    final message = raw is List
        ? raw.join('. ')
        : (raw is String && raw.isNotEmpty ? raw : _defaultMessage(status));
    final details = map['details'] is Map<String, dynamic>
        ? map['details'] as Map<String, dynamic>
        : null;
    var code = _codeFromStatus(status);
    if ((status == 403 || status == 429) &&
        RegExp('quota|limit', caseSensitive: false).hasMatch(message)) {
      code = 'LIMIT_REACHED';
    }
    return ApiException(status, code, message, details);
  }

  static String _codeFromStatus(int status) {
    switch (status) {
      case 400:
      case 422:
        return 'VALIDATION_FAILED';
      case 401:
        return 'UNAUTHORIZED';
      case 403:
        return 'FORBIDDEN';
      case 404:
        return 'NOT_FOUND';
      case 409:
        return 'DUPLICATE_REQUEST';
      case 429:
        return 'LIMIT_REACHED';
      case 502:
      case 503:
        return 'PROVIDER_UNAVAILABLE';
      default:
        return 'UNKNOWN';
    }
  }

  static String _defaultMessage(int status) {
    if (status >= 500)
      return 'Something went wrong on our side. Please try again in a moment.';
    if (status == 401) return 'Your session has ended. Please log in again.';
    if (status == 403) return 'You do not have access to this.';
    if (status == 404) return 'We could not find what you were looking for.';
    return 'The request could not be completed.';
  }

  @override
  String toString() => message;
}

/// Plain-language text for any error, for snack bars and inline messages.
String errorMessage(Object error) {
  if (error is ApiException) return error.message;
  return 'Something went wrong. Please try again.';
}

/// Thin JSON-over-HTTP client for the backend API.
///
/// The live API wraps successful replies as `{ success: true, data: ... }`; [send] unwraps them.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
    : _http = client ?? http.Client(),
      _baseUrl = baseUrl;

  final http.Client _http;
  final String? _baseUrl;

  String get baseUrl => _baseUrl ?? AppConfig.apiBaseUrl;

  String? token;

  /// Called when the server says the session is no longer valid.
  void Function()? onUnauthorized;

  Uri uri(String path, [Map<String, Object?>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    final base = Uri.parse('$baseUrl${AppConfig.apiPrefix}$path');
    return q.isEmpty ? base : base.replace(queryParameters: q);
  }

  Map<String, String> authHeaders() => {
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<dynamic> get(String path, {Map<String, Object?>? query}) =>
      send('GET', path, query: query);
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool anonymous = false,
  }) => send('POST', path, body: body, headers: headers, anonymous: anonymous);
  Future<dynamic> put(String path, {Object? body}) =>
      send('PUT', path, body: body);
  Future<dynamic> patch(String path, {Object? body}) =>
      send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => send('DELETE', path);

  Future<dynamic> send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
    Map<String, String>? headers,
    bool anonymous = false,
  }) async {
    final request = http.Request(method, uri(path, query));
    request.headers['Accept'] = 'application/json';
    if (!anonymous) request.headers.addAll(authHeaders());
    if (headers != null) request.headers.addAll(headers);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    AppLogger.httpRequest(
      method: method,
      uri: request.url,
      headers: request.headers,
      body: body,
    );
    final stopwatch = Stopwatch()..start();

    final http.Response res;
    try {
      res = await http.Response.fromStream(
        await _http.send(request).timeout(AppConfig.requestTimeout),
      );
    } on TimeoutException catch (e) {
      stopwatch.stop();
      AppLogger.httpError(
        method: method,
        uri: request.url,
        duration: stopwatch.elapsed,
        error: 'TimeoutException: The request took too long.',
      );
      throw ApiException(
        0,
        'NETWORK_ERROR',
        'The request took too long. Please try again.',
      );
    } on SocketException catch (e) {
      stopwatch.stop();
      AppLogger.httpError(
        method: method,
        uri: request.url,
        duration: stopwatch.elapsed,
        error: 'SocketException: $e',
      );
      throw ApiException(
        0,
        'NETWORK_ERROR',
        'We could not reach ${AppBrand.name}. Check your connection and try again.',
      );
    } on http.ClientException catch (e) {
      stopwatch.stop();
      AppLogger.httpError(
        method: method,
        uri: request.url,
        duration: stopwatch.elapsed,
        error: 'ClientException: $e',
      );
      throw ApiException(
        0,
        'NETWORK_ERROR',
        'We could not reach ${AppBrand.name}. Check your connection and try again.',
      );
    }

    stopwatch.stop();
    final decoded = _decode(res.bodyBytes);

    AppLogger.httpResponse(
      method: method,
      uri: request.url,
      statusCode: res.statusCode,
      duration: stopwatch.elapsed,
      body: decoded,
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final error = ApiException.fromResponse(res.statusCode, decoded);
      if (error.isUnauthorized && !anonymous) onUnauthorized?.call();
      throw error;
    }
    return unwrap(decoded);
  }

  /// Downloads raw bytes, such as a finished video.
  Future<Uint8List> bytes(String path) async {
    final targetUri = uri(path);
    AppLogger.httpRequest(
      method: 'GET',
      uri: targetUri,
      headers: authHeaders(),
    );
    final stopwatch = Stopwatch()..start();

    final http.Response res;
    try {
      res = await _http
          .get(targetUri, headers: authHeaders())
          .timeout(const Duration(minutes: 5));
    } on Exception catch (e) {
      stopwatch.stop();
      AppLogger.httpError(
        method: 'GET',
        uri: targetUri,
        duration: stopwatch.elapsed,
        error: e,
      );
      throw ApiException(
        0,
        'NETWORK_ERROR',
        'The download did not finish. Check your connection and try again.',
      );
    }

    stopwatch.stop();
    AppLogger.httpResponse(
      method: 'GET',
      uri: targetUri,
      statusCode: res.statusCode,
      duration: stopwatch.elapsed,
      body: '${res.bodyBytes.lengthInBytes} bytes downloaded',
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException.fromResponse(res.statusCode, _decode(res.bodyBytes));
    }
    return res.bodyBytes;
  }

  static dynamic _decode(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      return null;
    }
  }

  static const _envelopeKeys = {
    'success',
    'data',
    'message',
    'statusCode',
    'timestamp',
    'path',
    'code',
  };

  /// Unwraps `{ success, statusCode, data, timestamp }`, but keeps replies that carry
  /// anything else (such as `meta`) whole, as the web app does.
  static dynamic unwrap(dynamic body) {
    if (body is Map<String, dynamic> &&
        body.containsKey('data') &&
        body['success'] != false &&
        body.keys.every(_envelopeKeys.contains)) {
      return body['data'];
    }
    return body;
  }
}
