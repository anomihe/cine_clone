import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Centralized logger for screen transitions and HTTP network activity.
class AppLogger {
  AppLogger._();

  static const bool _enabled = kDebugMode;

  static const _sensitiveKeys = {
    'password',
    'secret',
    'token',
    'authorization',
    'seedphrase',
    'privatekey',
    'pin',
  };

  /// Log when a user enters a screen or tab.
  static void screenEnter(String screenName, [Map<String, dynamic>? params]) {
    if (!_enabled) return;
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final buffer = StringBuffer();
    buffer.writeln('╔════════════════════════════════════════════════════════════════');
    buffer.writeln('║ 📱 [SCREEN ENTER] ➜ $screenName ($timestamp)');
    if (params != null && params.isNotEmpty) {
      buffer.writeln('║    Params: ${_formatJson(params)}');
    }
    buffer.write('╚════════════════════════════════════════════════════════════════');
    debugPrint(buffer.toString());
  }

  /// Log when a user leaves a screen.
  static void screenLeave(String screenName) {
    if (!_enabled) return;
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    debugPrint('📱 [SCREEN LEAVE] ⬅ $screenName ($timestamp)');
  }

  /// Log an outgoing HTTP request with endpoint, headers, and payload.
  static void httpRequest({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Object? body,
  }) {
    if (!_enabled) return;
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final buffer = StringBuffer();
    buffer.writeln('┌── 🌐 [HTTP REQUEST] ──────────────────────────────────────────');
    buffer.writeln('│ Time:     $timestamp');
    buffer.writeln('│ Method:   $method');
    buffer.writeln('│ Endpoint: $uri');
    if (headers != null && headers.isNotEmpty) {
      final safeHeaders = _sanitizeMap(headers);
      buffer.writeln('│ Headers:  ${jsonEncode(safeHeaders)}');
    }
    if (body != null) {
      buffer.writeln('│ Payload:');
      final formatted = _formatPayload(body);
      for (final line in formatted.split('\n')) {
        buffer.writeln('│   $line');
      }
    } else {
      buffer.writeln('│ Payload:  (empty)');
    }
    buffer.write('└───────────────────────────────────────────────────────────────');
    debugPrint(buffer.toString());
  }

  /// Log an incoming HTTP response.
  static void httpResponse({
    required String method,
    required Uri uri,
    required int statusCode,
    required Duration duration,
    dynamic body,
  }) {
    if (!_enabled) return;
    final isSuccess = statusCode >= 200 && statusCode < 300;
    final icon = isSuccess ? '✅' : '⚠️';
    final buffer = StringBuffer();
    buffer.writeln('┌── $icon [HTTP RESPONSE: $statusCode] ──────────────────────────────');
    buffer.writeln('│ Method:   $method');
    buffer.writeln('│ Endpoint: $uri');
    buffer.writeln('│ Latency:  ${duration.inMilliseconds}ms');
    if (body != null) {
      buffer.writeln('│ Response Body:');
      final formatted = _formatPayload(body);
      for (final line in formatted.split('\n')) {
        buffer.writeln('│   $line');
      }
    } else {
      buffer.writeln('│ Response: (empty)');
    }
    buffer.write('└───────────────────────────────────────────────────────────────');
    debugPrint(buffer.toString());
  }

  /// Log a failed HTTP request (network failure, timeout, or socket exception).
  static void httpError({
    required String method,
    required Uri uri,
    required Duration duration,
    required Object error,
    int? statusCode,
  }) {
    if (!_enabled) return;
    final buffer = StringBuffer();
    buffer.writeln('┌── ❌ [HTTP ERROR${statusCode != null ? ': $statusCode' : ''}] ──────────────────────────────');
    buffer.writeln('│ Method:   $method');
    buffer.writeln('│ Endpoint: $uri');
    buffer.writeln('│ Latency:  ${duration.inMilliseconds}ms');
    buffer.writeln('│ Error:    $error');
    buffer.write('└───────────────────────────────────────────────────────────────');
    debugPrint(buffer.toString());
  }

  static String _formatPayload(dynamic body) {
    if (body == null) return '(empty)';
    try {
      if (body is String) {
        final decoded = jsonDecode(body);
        return _formatJson(decoded);
      }
      return _formatJson(body);
    } catch (_) {
      final str = body.toString();
      return str.length > 500 ? '${str.substring(0, 500)}... [truncated]' : str;
    }
  }

  static String _formatJson(dynamic obj) {
    try {
      final sanitized = _sanitize(obj);
      return const JsonEncoder.withIndent('  ').convert(sanitized);
    } catch (_) {
      return obj.toString();
    }
  }

  static dynamic _sanitize(dynamic obj) {
    if (obj is Map) {
      final map = <String, dynamic>{};
      obj.forEach((k, v) {
        final keyStr = k.toString();
        if (_sensitiveKeys.contains(keyStr.toLowerCase())) {
          map[keyStr] = '••••••••';
        } else {
          map[keyStr] = _sanitize(v);
        }
      });
      return map;
    }
    if (obj is List) {
      return obj.map(_sanitize).toList();
    }
    return obj;
  }

  static Map<String, String> _sanitizeMap(Map<String, String> map) {
    final result = <String, String>{};
    map.forEach((k, v) {
      if (k.toLowerCase() == 'authorization') {
        if (v.startsWith('Bearer ') && v.length > 15) {
          result[k] = '${v.substring(0, 11)}...***';
        } else {
          result[k] = '••••••••';
        }
      } else if (_sensitiveKeys.contains(k.toLowerCase())) {
        result[k] = '••••••••';
      } else {
        result[k] = v;
      }
    });
    return result;
  }
}

/// Global NavigatorObserver that captures all push, pop, replace, and remove events.
class AppNavigatorObserver extends NavigatorObserver {
  String _routeName(Route<dynamic>? route) {
    if (route == null) return 'None';
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    // Fallback if RouteSettings has no explicit name
    final desc = route.toString();
    final match = RegExp(r'Route\(([^\)]+)\)').firstMatch(desc);
    return match != null ? match.group(1)! : desc;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    final entering = _routeName(route);
    if (previousRoute != null) {
      final leaving = _routeName(previousRoute);
      AppLogger.screenLeave(leaving);
    }
    AppLogger.screenEnter(entering);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    final leaving = _routeName(route);
    AppLogger.screenLeave(leaving);
    if (previousRoute != null) {
      final returningTo = _routeName(previousRoute);
      AppLogger.screenEnter(returningTo);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) {
      AppLogger.screenLeave(_routeName(oldRoute));
    }
    if (newRoute != null) {
      AppLogger.screenEnter(_routeName(newRoute));
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    AppLogger.screenLeave(_routeName(route));
  }
}

