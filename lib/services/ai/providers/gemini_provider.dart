import 'dart:convert';

import 'package:dio/dio.dart';

import '../ai_models.dart';
import '../ai_provider.dart';

class GeminiProvider implements AiProvider {
  GeminiProvider({AiProviderConfig? config})
      : config = config ?? AiProviderConfig(type: AiProviderType.gemini);

  @override
  final AiProviderType type = AiProviderType.gemini;

  @override
  AiProviderConfig config;

  @override
  bool get isConfigured => config.apiKey.isNotEmpty;

  String get _model => config.model ?? type.defaultModels.first;

  Dio get _dio => Dio(BaseOptions(
        baseUrl: config.baseUrl ?? 'https://generativelanguage.googleapis.com/v1beta',
        headers: {'Content-Type': 'application/json'},
      ));

  @override
  Future<AiResponse> sendMessage(AiRequest request) async {
    final body = _buildBody(request);
    final resp = await _dio.post(
      '/models/$_model:generateContent?key=${config.apiKey}',
      data: body,
    );
    return _parseResponse(resp.data as Map<String, dynamic>);
  }

  @override
  Stream<String> streamMessage(AiRequest request) async* {
    final body = _buildBody(request);
    final resp = await _dio.post(
      '/models/$_model:streamGenerateContent?alt=sse&key=${config.apiKey}',
      data: body,
      options: Options(responseType: ResponseType.stream),
    );

    final stream = resp.data.stream as Stream<List<int>>;
    await for (final chunk in stream.transform(utf8.decoder)) {
      for (final line in chunk.split('\n')) {
        if (line.startsWith('data: ')) {
          final json = line.substring(6).trim();
          if (json.isEmpty || json == '[DONE]') continue;
          try {
            final parsed = jsonDecode(json) as Map<String, dynamic>;
            final candidates = parsed['candidates'] as List? ?? [];
            if (candidates.isNotEmpty) {
              final content = candidates.first['content'] as Map?;
              final parts = content?['parts'] as List? ?? [];
              for (final part in parts) {
                yield (part as Map)['text'] as String? ?? '';
              }
            }
          } catch (_) {}
        }
      }
    }
  }

  Map<String, dynamic> _buildBody(AiRequest request) {
    final contents = <Map<String, dynamic>>[];
    for (final msg in request.messages) {
      if (msg.role == ChatMessageRole.system) continue;
      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': [{'text': msg.content}],
      });
    }
    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': {
        'temperature': request.temperature,
        'maxOutputTokens': request.maxTokens,
      },
    };
    final systemMsgs = request.messages.where((m) => m.role == ChatMessageRole.system);
    if (systemMsgs.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemMsgs.first.content}],
      };
    }
    return body;
  }

  AiResponse _parseResponse(Map<String, dynamic> data) {
    final candidates = data['candidates'] as List? ?? [];
    String text = '';
    if (candidates.isNotEmpty) {
      final content = candidates.first['content'] as Map?;
      final parts = content?['parts'] as List? ?? [];
      for (final part in parts) {
        text += (part as Map)['text'] as String? ?? '';
      }
    }
    final usage = data['usageMetadata'] as Map?;
    return AiResponse(
      message: ChatMessage.assistant(text),
      model: data['modelVersion'] as String?,
      inputTokens: usage?['promptTokenCount'] as int?,
      outputTokens: usage?['candidatesTokenCount'] as int?,
    );
  }
}
