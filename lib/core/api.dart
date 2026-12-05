import 'dart:async';
import 'dart:convert';


import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Talks to the Khoj API server (server/ folder), which reads and writes PostgreSQL.
///
/// Every request carries the user's Firebase login token, so the server knows who is asking.
///
/// Server address:
///  * Android emulator → http://10.0.2.2:8080 (the emulator's name for your laptop)
///  * Chrome / iOS simulator / desktop → http://localhost:8080
///  * A real phone → run with  --dart-define=API_URL=http://<your laptop's IP>:8080
class Api {
  Api._();

  static const _override = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8080';
    return 'http://localhost:8080';
  }

  static const _timeout = Duration(seconds: 25);
  static final _client = http.Client();

  // ------------------------------------------------------------------ requests
  static Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Sends a request and returns the raw response.
  static Future<http.Response> _send(String method, String path, [Object? body]) async {
    final uri = Uri.parse('$baseUrl$path');
    final req = http.Request(method, uri)..headers.addAll(await _headers(json: body != null));
    if (body != null) req.body = jsonEncode(body);
    try {
      return await http.Response.fromStream(await _client.send(req).timeout(_timeout));
    } on TimeoutException {
      throw const ApiException(0, 'The Khoj server is taking too long to answer. Please try again.', 'unavailable');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(0, serverDownMessage, 'unavailable');
    }
  }

  static ApiException _error(http.Response r) {
    try {
      final m = jsonDecode(r.body);
      if (m is Map && m['error'] is String) return ApiException(r.statusCode, m['error'] as String, (m['code'] as String?) ?? '');
    } catch (_) {}
    return ApiException(r.statusCode, 'Something went wrong on the server (${r.statusCode}). Please try again.', 'internal');
  }

  static Object? _decode(http.Response r) => r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));

  /// GET → decoded JSON. A 404 returns null when [nullIfMissing] is true.
  static Future<dynamic> get(String path, {bool nullIfMissing = false}) async {
    final r = await _send('GET', path);
    if (r.statusCode == 404 && nullIfMissing) return null;
    if (r.statusCode >= 400) throw _error(r);
    return _decode(r);
  }

  static Future<dynamic> post(String path, [Object? body]) => _write('POST', path, body ?? const {});
  static Future<dynamic> put(String path, [Object? body]) => _write('PUT', path, body ?? const {});
  static Future<dynamic> patch(String path, [Object? body]) => _write('PATCH', path, body ?? const {});
  static Future<dynamic> delete(String path) => _write('DELETE', path, null);

  /// Changes something, then refreshes every screen that is showing server data.
  static Future<dynamic> _write(String method, String path, Object? body) async {
    final r = await _send(method, path, body);
    if (r.statusCode >= 400) throw _error(r);
    refreshAll();
    return _decode(r);
  }

  /// Downloads an image (or other file). Returns null when there is none.
  static Future<Uint8List?> bytes(String path) async {
    final r = await _send('GET', path);
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 400) throw _error(r);
    return r.bodyBytes;
  }

  // ------------------------------------------------------------------ live data
  static final _feeds = <String, _Feed>{};

  /// Live data for a screen, like Firestore's snapshots(): the first result arrives
  /// straight away, then it is checked again every [every] (and right after any change
  /// made from this phone). Only real changes are sent on, so screens don't flicker.
  /// A 404 gives null. Screens that show the same data share one request.
  static Stream<dynamic> watch(String path, {Duration every = const Duration(seconds: 10)}) {
    late StreamController<dynamic> c;
    c = StreamController<dynamic>(
      onListen: () => (_feeds[path] ??= _Feed(path, every)).add(c),
      onCancel: () {
        final f = _feeds[path];
        if (f != null && f.remove(c)) _feeds.remove(path);
      },
    );
    return c.stream;
  }

  /// Fetch every live feed again now (called after each change, and on pull-to-refresh).
  static void refreshAll() {
    for (final f in _feeds.values.toList()) {
      f.fetch();
    }
  }

  /// Forget cached results (on log-out, so the next user never sees old data).
  static void reset() {
    for (final f in _feeds.values) {
      f.lastRaw = null;
    }
  }

  static const serverDownMessage =
      'Can’t reach the Khoj server. Make sure it is running (in the server folder: npm start) and try again.';
}

class _Feed {
  _Feed(this.path, this.every);
  final String path;
  final Duration every;
  final _listeners = <StreamController<dynamic>>{};
  Timer? _timer;
  bool _busy = false;
  bool _again = false;
  String? lastRaw;
  dynamic _lastJson;

  void add(StreamController<dynamic> c) {
    _listeners.add(c);
    if (lastRaw != null) {
      // Show what we already have immediately, then check for something newer.
      final json = _lastJson;
      scheduleMicrotask(() {
        if (!c.isClosed) c.add(json);
      });
    }
    if (_timer == null) {
      _timer = Timer.periodic(every, (_) => fetch());
      fetch();
    } else if (lastRaw == null) {
      fetch();
    }
  }

  /// Returns true when nobody is listening any more.
  bool remove(StreamController<dynamic> c) {
    _listeners.remove(c);
    if (_listeners.isNotEmpty) return false;
    _timer?.cancel();
    _timer = null;
    return true;
  }

  Future<void> fetch() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final r = await Api._send('GET', path);
      if (r.statusCode >= 400 && r.statusCode != 404) throw Api._error(r);
      final raw = r.statusCode == 404 ? 'null' : utf8.decode(r.bodyBytes);
      if (raw != lastRaw) {
        lastRaw = raw;
        _lastJson = raw.isEmpty ? null : jsonDecode(raw);
        for (final c in _listeners.toList()) {
          if (!c.isClosed) c.add(_lastJson);
        }
      }
    } catch (e) {
      // Only show an error when there is nothing to show yet; a short network blip
      // shouldn't replace data that is already on screen.
      if (lastRaw == null) {
        for (final c in _listeners.toList()) {
          if (!c.isClosed) c.addError(e);
        }
      }
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        fetch();
      }
    }
  }
}

/// An error from the Khoj server, with a message that can be shown to the user.
class ApiException implements Exception {
  const ApiException(this.status, this.message, [this.code = '']);
  final int status;
  final String message;
  final String code;

  @override
  String toString() => message;
}

// ------------------------------------------------------------------ JSON helpers
DateTime? jsonDate(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
double? jsonNum(Object? v) => v is num ? v.toDouble() : null;
String jsonStr(Object? v, [String fallback = '']) => v is String ? v : fallback;
Map<String, dynamic> jsonMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<T> jsonList<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    v is List ? v.whereType<Map>().map((e) => f(Map<String, dynamic>.from(e))).toList() : <T>[];
