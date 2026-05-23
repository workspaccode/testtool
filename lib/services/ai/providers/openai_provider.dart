import 'dart:convert';

import 'package:dio/dio.dart';

import '../ai_models.dart';
import '../ai_provider.dart';

class OpenAIProvider implements AiProvider {
  OpenAIProvider({AiProviderConfig? config})
      : config = config ?? AiProviderConfig(type: AiProviderType.openai),
        type = AiProviderType.openai;

  OpenAIProvider.deepSeek({AiProviderConfig? config})
      : config = config ?? AiProviderConfig(type: AiProviderType.deepseek),
        type = AiProviderType.deepseek;

  @override
  final AiProviderType type;

  @override
  AiProviderConfig config;

  @override
  bool get isConfigured => config.apiKey.isNotEmpty;

  String get _model => config.model ?? type.defaultModels.first;

  Dio get _dio => Dio(BaseOptions(
        baseUrl: config.baseUrl ?? _defaultBaseUrl,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${config.apiKey}',
        },
      ));

  String get _defaultBaseUrl {
    switch (type) {
      case AiProviderType.openai: return 'https://api.openai.com/v1';
      case AiProviderType.deepseek: return 'https://api.deepseek.com/v1';
      default: return 'https://api.openai.com/v1';
    }
  }

  @override
  Future<AiResponse> sendMessage(AiRequest request) async {
    final body = _buildBody(request);
    final resp = await _dio.post('/chat/completions', data: body);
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
