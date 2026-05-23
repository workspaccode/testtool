class TrafficRecord {
  TrafficRecord({
    required this.id,
    required this.timestamp,
    required this.method,
    required this.url,
    required this.statusCode,
    required this.requestHeaders,
    required this.responseHeaders,
    this.requestBody,
    this.responseBody,
    required this.durationMs,
    required this.requestSize,
    required this.responseSize,
  });

  final String id;
  final DateTime timestamp;
  final String method;
  final String url;
  final int statusCode;
  final Map<String, String> requestHeaders;
  final Map<String, String> responseHeaders;
  final String? requestBody;
  final String? responseBody;
  final int durationMs;
  final int requestSize;
  final int responseSize;

  String get host {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (_) {
      return url;
    }
  }

  String get path {
    try {
      final uri = Uri.parse(url);
      return '${uri.host}${uri.path}';
    } catch (_) {
      return url;
    }
  }

  String get contentType =>
      responseHeaders['content-type']?.split(';').first ?? '';

  bool get isHtml => contentType.contains('text/html');
  bool get isJson => contentType.contains('application/json');
  bool get isImage => contentType.startsWith('image/');

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'method': method,
    'url': url,
    'statusCode': statusCode,
    'requestHeaders': requestHeaders,
    'responseHeaders': responseHeaders,
    'requestBody': requestBody,
    'responseBody': responseBody,
    'durationMs': durationMs,
    'requestSize': requestSize,
    'responseSize': responseSize,
  };

  static TrafficRecord fromJson(Map<String, dynamic> json) => TrafficRecord(
    id: json['id'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    method: json['method'] as String,
    url: json['url'] as String,
    statusCode: json['statusCode'] as int,
    requestHeaders: Map<String, String>.from(json['requestHeaders'] as Map),
    responseHeaders: Map<String, String>.from(json['responseHeaders'] as Map),
    requestBody: json['requestBody'] as String?,
    responseBody: json['responseBody'] as String?,
    durationMs: json['durationMs'] as int,
    requestSize: json['requestSize'] as int,
    responseSize: json['responseSize'] as int,
  );

  static String _truncate(String? body, int max) {
    if (body == null) return '';
    return body.length > max ? '${body.substring(0, max)}...' : body;
  }

  @override
  String toString() =>
      '$method $path → $statusCode (${durationMs}ms) req:${_truncate(requestBody, 80)}';
}
