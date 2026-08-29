import 'dart:convert';

import 'package:dio/dio.dart';

import '../ai_models.dart';
import '../ai_provider.dart';

/// Local Ollama provider. Ollama exposes an OpenAI-compatible
/// `/v1/chat/completions` endpoint (SSE when `stream: true`), so the wire
/// protocol mirrors GlmProvider — only auth differs (local, key optional).
class OllamaProvider implements AiProvider {
  OllamaProvider({AiProviderConfig? config})
      : config = config ?? AiProviderConfig(type: AiProviderType.ollama);

  @override
  final AiProviderType type = AiProviderType.ollama;

  @override
  AiProviderConfig config;

  @override
  bool get isConfigured {
    final url = config.baseUrl ?? 'http://127.0.0.1:11434/v1';
    // Local Ollama needs no key; a remote (Ollama Cloud) endpoint does.
    final isLocal = url.contains('127.0.0.1') || url.contains('localhost');
    return isLocal || config.apiKey.isNotEmpty;
  }

  String get _model => config.model ?? type.defaultModels.first;

  Dio get _dio => Dio(BaseOptions(
        baseUrl: config.baseUrl ?? 'http://127.0.0.1:11434/v1',
        connectTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          if (config.apiKey.isNotEmpty)
            'Authorization': 'Bearer ${config.apiKey}',
        },
      ));

  @override
  Future<AiResponse> sendMessage(AiRequest request) async {
    final resp = await _dio.post('/chat/completions',
        data: _buildBody(request));
    return _parseResponse(resp.data as Map<String, dynamic>);
  }

  @override
  Stream<String> streamMessage(AiRequest request) async* {
    final body = _buildBody(request);
    body['stream'] = true;

    final resp = await _dio.post(
      '/chat/completions',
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
            final choices = parsed['choices'] as List? ?? [];
            if (choices.isNotEmpty) {
              final delta = choices.first['delta'] as Map?;
              yield delta?['content'] as String? ?? '';
            }
          } catch (_) {}
        }
      }
    }
  }

  Map<String, dynamic> _buildBody(AiRequest request) {
    return {
      'model': _model,
      'max_tokens': request.maxTokens,
      'temperature': request.temperature,
      'messages': request.messages.map((m) {
        final role = m.isUser ? 'user' : m.isAssistant ? 'assistant' : 'system';
        return {'role': role, 'content': m.content};
      }).toList(),
    };
  }

  AiResponse _parseResponse(Map<String, dynamic> data) {
    final choices = data['choices'] as List? ?? [];
    String text = '';
    if (choices.isNotEmpty) {
      final msg = choices.first['message'] as Map?;
      text = msg?['content'] as String? ?? '';
    }
    final usage = data['usage'] as Map?;
    return AiResponse(
      message: ChatMessage.assistant(text),
      model: data['model'] as String?,
      inputTokens: usage?['prompt_tokens'] as int?,
      outputTokens: usage?['completion_tokens'] as int?,
    );
  }
}