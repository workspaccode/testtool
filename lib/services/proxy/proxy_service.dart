import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'traffic_record.dart';

enum ProxyState { stopped, starting, running, stopping }

class ProxyService {
  ServerSocket? _server;
  StreamController<TrafficRecord>? _trafficController;
  int _port = 8888;
  Timer? _cleanupTimer;

  StreamSubscription? _serverSubscription;

  ProxyState _state = ProxyState.stopped;
  ProxyState get state => _state;

  int get port => _port;

  final _stateController = StreamController<ProxyState>.broadcast();
  Stream<ProxyState> get stateStream => _stateController.stream;

  final _records = <TrafficRecord>[];
  List<TrafficRecord> get records => List.unmodifiable(_records);

  Stream<TrafficRecord> get trafficStream =>
      _trafficController?.stream ?? const Stream.empty();

  void Function(TrafficRecord record)? onRecord;

  static const _excludedHosts = {'127.0.0.1', 'localhost', '::1', '0.0.0.0'};

  Future<void> start({int port = 8888}) async {
    if (_state == ProxyState.running) return;
    _setState(ProxyState.starting);
    _port = port;

    _trafficController = StreamController<TrafficRecord>.broadcast();

    _cleanupTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (_records.length > 1000) {
        _records.removeRange(0, _records.length - 500);
      }
    });

    _server = await ServerSocket.bind('127.0.0.1', port);
    _setState(ProxyState.running);
    _serverSubscription = _server!.listen(_onConnection,
        onError: (_) => _setState(ProxyState.stopped));
  }

  Future<void> stop() async {
    if (_state != ProxyState.running) return;
    _setState(ProxyState.stopping);
    _cleanupTimer?.cancel();
    _serverSubscription?.cancel();
    await _server?.close();
    _server = null;
    await _trafficController?.close();
    _trafficController = null;
    _setState(ProxyState.stopped);
  }

  void clear() => _records.clear();

  void _setState(ProxyState s) {
    _state = s;
    _stateController.add(s);
  }

  void _onConnection(Socket client) {
    StreamSubscription? sub;
    sub = client.listen(
      (data) {
        final asStr = utf8.decode(data, allowMalformed: true);
        final firstLine = asStr.split('\r\n').first.trim();
        final method = firstLine.split(' ').first;

        if (method == 'CONNECT') {
          sub?.cancel();
          _handleConnect(client, asStr);
        } else if (method == 'GET' || method == 'POST' || method == 'PUT' ||
            method == 'DELETE' || method == 'PATCH' || method == 'HEAD' ||
            method == 'OPTIONS') {
          sub?.cancel();
          _handleHttp(client, data);
        }
      },
      onError: (_) => client.destroy(),
    );
  }

  void _handleHttp(Socket client, Uint8List rawRequest) async {
    final stopwatch = Stopwatch()..start();
    final ts = DateTime.now();
    HttpClient? httpClient;

    try {
      final reqStr = utf8.decode(rawRequest, allowMalformed: true);
      final lines = reqStr.split('\r\n');
      if (lines.isEmpty) {
        client.close();
        return;
      }

      final requestLine = lines.first.trim();
      final parts = requestLine.split(' ');
      if (parts.length < 3) {
        client.close();
        return;
      }

      final method = parts[0];
      final uri = Uri.tryParse(parts[1]);
      if (uri == null || !uri.hasScheme || uri.scheme == 'data') {
        _sendHttpError(client, 400, 'Bad Request');
        return;
      }

      if (_excludedHosts.contains(uri.host) || uri.host == '127.0.0.1') {
        _forwardHttpRaw(client, uri, rawRequest);
        return;
      }

      // Parse headers
      final headers = <String, String>{};
      var i = 1;
      for (; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) break;
        final colon = line.indexOf(':');
        if (colon > 0) {
          headers[line.substring(0, colon).trim().toLowerCase()] =
              line.substring(colon + 1).trim();
        }
      }

      // Body is after the empty line
      final bodyStart = reqStr.indexOf('\r\n\r\n');
      final bodyBytes = bodyStart >= 0
          ? rawRequest.sublist(bodyStart + 4)
          : <int>[];

      httpClient = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10)
        ..autoUncompress = false;

      final req = await httpClient.openUrl(method, uri);

      for (final e in headers.entries) {
        if (e.key == 'proxy-connection' || e.key == 'connection') continue;
        req.headers.set(e.key, e.value);
      }
      req.headers.set('connection', 'close');

      if (bodyBytes.isNotEmpty) {
        req.contentLength = bodyBytes.length;
        req.add(bodyBytes);
      }

      final res = await req.close();
      final resBody = <int>[];
      await res.forEach((chunk) => resBody.addAll(chunk));

      stopwatch.stop();

      final resHeaders = <String, String>{};
      res.headers.forEach((name, values) {
        resHeaders[name] = values.join(', ');
      });

      final record = TrafficRecord(
        id: '${ts.millisecondsSinceEpoch}-${_records.length}',
        timestamp: ts,
        method: method,
        url: uri.toString(),
        statusCode: res.statusCode,
        requestHeaders: headers,
        responseHeaders: resHeaders,
        requestBody: bodyBytes.isNotEmpty
            ? utf8.decode(bodyBytes, allowMalformed: true)
            : null,
        responseBody: resBody.isNotEmpty
            ? utf8.decode(resBody, allowMalformed: true)
            : null,
        durationMs: stopwatch.elapsedMilliseconds,
        requestSize: bodyBytes.length,
        responseSize: resBody.length,
      );

      _records.add(record);
      _trafficController?.add(record);
      onRecord?.call(record);

      // Send response back
      final sb = StringBuffer();
      sb.writeln('HTTP/1.1 ${res.statusCode} ${_reasonPhrase(res.statusCode)}');
      res.headers.forEach((name, values) {
        sb.writeln('$name: ${values.join(', ')}');
      });
      sb.writeln();

      client.write(sb.toString());
      if (resBody.isNotEmpty) {
        client.add(resBody);
      }
      await client.flush();
      client.close();
    } catch (e) {
      stopwatch.stop();
      _sendHttpError(client, 502, 'Proxy Error: $e');
    } finally {
      httpClient?.close(force: true);
    }
  }

  void _handleConnect(Socket client, String reqStr) {
    final stopwatch = Stopwatch()..start();
    final ts = DateTime.now();

    try {
      final firstLine = reqStr.split('\r\n').first.trim();
      final parts = firstLine.split(' ');
      if (parts.length < 2) {
        client.close();
        return;
      }

      final target = parts[1];
      final targetParts = target.split(':');
      final host = targetParts[0];
      final port = targetParts.length > 1 ? int.parse(targetParts[1]) : 443;

      if (_excludedHosts.contains(host)) {
        client.write('HTTP/1.1 200 OK\r\n\r\n');
        return;
      }

      // Send 200 to client
      client.write('HTTP/1.1 200 OK\r\n\r\n');

      Socket.connect(host, port,
              timeout: const Duration(seconds: 10))
          .then((targetSocket) {
        stopwatch.stop();

        _records.add(TrafficRecord(
          id: '${ts.millisecondsSinceEpoch}-${_records.length}',
          timestamp: ts,
          method: 'CONNECT',
          url: 'https://$host:$port',
          statusCode: 200,
          requestHeaders: {'host': '$host:$port'},
          responseHeaders: {},
          durationMs: stopwatch.elapsedMilliseconds,
          requestSize: 0,
          responseSize: 0,
        ));

        // Bidirectional pipe
        var clientClosed = false, targetClosed = false;
        client.listen((data) {
          if (targetClosed) return;
          targetSocket.add(data);
        }, onDone: () {
          targetClosed = true;
          targetSocket.close();
        }, onError: (_) {
          targetClosed = true;
          targetSocket.close();
        });
        targetSocket.listen((data) {
          if (clientClosed) return;
          client.add(data);
        }, onDone: () {
          clientClosed = true;
          client.close();
        }, onError: (_) {
          clientClosed = true;
          client.close();
        });
      }).catchError((_) {
        client.close();
      });
    } catch (e) {
      stopwatch.stop();
      client.write('HTTP/1.1 502 Bad Gateway\r\n\r\n');
      client.close();
    }
  }

  void _forwardHttpRaw(Socket client, Uri uri, Uint8List rawRequest) async {
    try {
      final httpClient = HttpClient();
      final reqStr = utf8.decode(rawRequest, allowMalformed: true);
      final lines = reqStr.split('\r\n');
      final requestLine = lines.first.trim();
      final parts = requestLine.split(' ');
      if (parts.length < 2) {
        client.close();
        return;
      }

      final method = parts[0];
      final remoteUri = Uri.parse('http://${uri.host}:${uri.port}${uri.path}${uri.query.isNotEmpty ? '?${uri.query}' : ''}');
      final req = await httpClient.openUrl(method, remoteUri);

      final headers = <String, String>{};
      for (var i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) break;
        final colon = line.indexOf(':');
        if (colon > 0) {
          headers[line.substring(0, colon).trim().toLowerCase()] =
              line.substring(colon + 1).trim();
        }
      }

      for (final e in headers.entries) {
        if (e.key == 'connection') continue;
        req.headers.set(e.key, e.value);
      }

      final bodyStart = reqStr.indexOf('\r\n\r\n');
      if (bodyStart >= 0) {
        final bodyBytes = rawRequest.sublist(bodyStart + 4);
        if (bodyBytes.isNotEmpty) {
          req.contentLength = bodyBytes.length;
          req.add(bodyBytes);
        }
      }

      final res = await req.close();
      final resBody = <int>[];
      await res.forEach((chunk) => resBody.addAll(chunk));

      final sb = StringBuffer();
      sb.writeln('HTTP/1.1 ${res.statusCode} ${_reasonPhrase(res.statusCode)}');
      res.headers.forEach((name, values) {
        sb.writeln('$name: ${values.join(', ')}');
      });
      sb.writeln();
      client.write(sb.toString());
      if (resBody.isNotEmpty) client.add(resBody);
      await client.flush();
      client.close();
      httpClient.close(force: true);
    } catch (e) {
      _sendHttpError(client, 502, 'Proxy Error: $e');
    }
  }

  void _sendHttpError(Socket client, int code, String msg) {
    try {
      client.write('HTTP/1.1 $code $_reasonPhrase(code)\r\n');
      client.write('content-type: text/plain\r\n');
      client.write('connection: close\r\n');
      client.write('\r\n');
      client.write(msg);
      client.flush();
    } catch (_) {}
    client.destroy();
  }

  static String _reasonPhrase(int code) {
    switch (code) {
      case 200: return 'OK';
      case 400: return 'Bad Request';
      case 502: return 'Bad Gateway';
      default: return 'Unknown';
    }
  }

  void dispose() {
    _cleanupTimer?.cancel();
    _stateController.close();
    _trafficController?.close();
  }
}
