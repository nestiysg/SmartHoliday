import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../app/config.dart';
import '../widgets/limit_notice.dart';

/// An error answer from the Nestiy API (or no answer at all).
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.code = '', this.data, this.offline = false, this.limit});

  final String message;
  final int status;

  /// Machine-readable reason, e.g. `plan_limit` or `terms_required`.
  final String code;
  final Map<String, dynamic>? data;

  /// No answer from the server (no internet, or the server is down).
  final bool offline;

  /// Which account limit was reached (`plan_limit`). [message] then only says which one.
  final AccountLimit? limit;

  bool get isPlanLimit => code == 'plan_limit';
  bool get isUnauthorized => status == 401;
  bool get isNotFound => status == 404 && data?['error'] != 'Unknown action.';

  /// The website doesn't have this action yet (an older release than the app expects).
  bool get isOutdatedServer => status == 404 && data?['error'] == 'Unknown action.';

  @override
  String toString() => message;
}

/// One Server-Sent Event from a streamed step (`event: stage` / `done` / `error`).
class StreamEvent {
  const StreamEvent(this.event, this.data);
  final String event;
  final Map<String, dynamic> data;
}

/// Thin client for the PHP API in the website's `/api` folder (the same one the website's
/// pages use). The account is identified by a sign-in token (`X-Nestiy-Token`).
class ApiClient {
  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  /// Set by [AuthService] once signed in.
  String? token;

  /// Called when the server no longer accepts [token] (signed out elsewhere, password changed).
  void Function()? onUnauthorized;

  static const _offlineMessage = 'You’re offline. Check your internet connection.';

  Map<String, String> get headers => {
    'Accept': 'application/json',
    // The API's CSRF guard: every POST must carry this header.
    'X-Requested-With': 'NestiyApp',
    'X-Nestiy-Client': AppConfig.clientName,
    'X-Nestiy-Device': AppConfig.deviceLabel,
    'X-Nestiy-Token': ?token,
  };

  Uri uri(String endpoint, String action, [Map<String, String>? query]) {
    return Uri.parse('${AppConfig.apiBase}/$endpoint.php').replace(queryParameters: {'action': action, ...?query});
  }

  Future<Map<String, dynamic>> get(String endpoint, String action, {Map<String, String>? query}) {
    return _send(endpoint, () => _http.get(uri(endpoint, action, query), headers: headers));
  }

  Future<Map<String, dynamic>> post(String endpoint, String action, [Map<String, dynamic>? body, Duration timeout = const Duration(seconds: 60)]) {
    return _send(
      endpoint,
      () => _http.post(uri(endpoint, action), headers: {...headers, 'Content-Type': 'application/json'}, body: jsonEncode(body ?? const {})),
      timeout: timeout,
    );
  }

  /// A multipart POST (Travel Bag files). [fields] are the form fields.
  Future<Map<String, dynamic>> upload(String endpoint, String action, Map<String, String> fields, {String? fileField, Uint8List? bytes, String? fileName}) {
    return _send(endpoint, () async {
      final req = http.MultipartRequest('POST', uri(endpoint, action))
        ..headers.addAll(headers)
        ..fields.addAll(fields);
      if (fileField != null && bytes != null) req.files.add(http.MultipartFile.fromBytes(fileField, bytes, filename: fileName ?? 'document'));
      return http.Response.fromStream(await _http.send(req));
    }, timeout: const Duration(minutes: 3));
  }

  /// Downloads a file (e.g. a Travel Bag document). Errors come back as JSON.
  Future<Uint8List> bytes(String endpoint, String action, {Map<String, String>? query}) async {
    http.Response res;
    try {
      res = await _http.get(uri(endpoint, action, query), headers: headers).timeout(const Duration(minutes: 3));
    } catch (_) {
      throw ApiException(_offlineMessage, offline: true);
    }
    final type = res.headers['content-type'] ?? '';
    if (res.statusCode == 200 && !type.contains('application/json')) return res.bodyBytes;
    _check(endpoint, res, _decode(res));
    throw ApiException('The file could not be downloaded (error ${res.statusCode}).', status: res.statusCode);
  }

  /// A POST whose answer is streamed as Server-Sent Events (Smart Holiday's plan steps).
  /// A plain JSON answer (e.g. "busy" or "skip") comes back as a single `json` event.
  Stream<StreamEvent> postStream(String endpoint, String action, Map<String, dynamic> body) async* {
    final req = http.Request('POST', uri(endpoint, action))
      ..headers.addAll({...headers, 'Content-Type': 'application/json', 'Accept': 'text/event-stream, application/json'})
      ..body = jsonEncode(body);
    http.StreamedResponse res;
    try {
      res = await _http.send(req).timeout(const Duration(seconds: 60));
    } catch (_) {
      throw ApiException(_offlineMessage, offline: true);
    }
    final type = res.headers['content-type'] ?? '';
    if (!type.contains('text/event-stream')) {
      final full = await http.Response.fromStream(res);
      final data = _decode(full);
      _check(endpoint, full, data);
      yield StreamEvent('json', data!);
      return;
    }
    var event = 'message';
    final data = StringBuffer();
    try {
      // The server pings every few seconds, so a long silence means the connection is gone.
      final lines = res.stream.transform(utf8.decoder).transform(const LineSplitter()).timeout(const Duration(seconds: 90));
      await for (final line in lines) {
        if (line.isEmpty) {
          if (data.isNotEmpty) {
            final decoded = jsonDecode(data.toString());
            if (decoded is Map<String, dynamic>) yield StreamEvent(event, decoded);
          }
          event = 'message';
          data.clear();
        } else if (line.startsWith('event:')) {
          event = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          data.write(line.substring(5).trim());
        }
      }
    } on TimeoutException {
      throw ApiException('The connection was lost while Nestiy was planning.', offline: true);
    } on FormatException {
      throw ApiException('The Nestiy server sent an answer the app could not read. Please try again.');
    } on http.ClientException {
      throw ApiException('The connection was lost while Nestiy was planning.', offline: true);
    }
  }

  Map<String, dynamic>? _decode(http.Response res) {
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _send(String endpoint, Future<http.Response> Function() request, {Duration timeout = const Duration(seconds: 60)}) async {
    http.Response res;
    try {
      res = await request().timeout(timeout);
    } catch (_) {
      throw ApiException(_offlineMessage, offline: true);
    }
    final data = _decode(res);
    _check(endpoint, res, data);
    return data!;
  }

  void _check(String endpoint, http.Response res, Map<String, dynamic>? data) {
    if (data == null) {
      throw ApiException(
        'The Nestiy server is not available right now${res.statusCode != 200 ? ' (error ${res.statusCode})' : ''}. Please try again later.',
        status: res.statusCode,
        offline: true,
      );
    }
    if (res.statusCode >= 400 || data['ok'] == false) {
      final outdated = res.statusCode == 404 && data['error'] == 'Unknown action.';
      final code = (data['code'] as String?) ?? '';
      // A reached account limit: never the server's message, which names plans (see limit_notice.dart).
      final limit = code == 'plan_limit' ? accountLimitOf(data, endpoint: endpoint) : null;
      final e = ApiException(
        outdated
            ? 'This needs the latest update of the Nestiy website. Please try again after the website is updated.'
            : limit != null
            ? '${limitNoticeText(limit).$2}\n$limitNoticeAccountLine'
            : (data['error'] as String?) ?? 'Request failed (${res.statusCode}).',
        status: res.statusCode,
        code: code,
        data: data,
        limit: limit,
      );
      if (e.isUnauthorized && token != null) onUnauthorized?.call();
      throw e;
    }
  }
}
