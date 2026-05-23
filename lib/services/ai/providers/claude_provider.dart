import 'dart:convert';

import 'package:dio/dio.dart';

import '../ai_models.dart';
import '../ai_provider.dart';

class ClaudeProvider implements AiProvider {
  ClaudeProvider({AiProviderConfig? config})
      : config = config ?? AiProviderConfig(type: AiProviderType.claude);

  @override
  final AiProviderType type = AiProviderType.claude;

  @override
  AiProviderConfig config;

  @override
  bool get isConfigured => config.apiKey.isNotEmpty;

  String get _model => config.model ?? type.defaultModels.first;

  Dio get _dio => Dio(BaseOptions(
        baseUrl: config.baseUrl ?? 'https://api.anthropic.com/v1',
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': config.apiKey,
          'anthropic-version': '2023-06-01',
        },
      ));

  @override
  Future<AiResponse> sendMessage(AiRequest request) async {
    final body = _buildBody(request);
    final resp = await _dio.post('/messages', data: body);
    return _parseResponse(resp.data as Map<String, dynamic>);
  }

  @override
  Stream<String> streamMessage(AiRequest request) async* {
    final body = _buildBody(request);
    body['stream'] = true;

    final resp = await _dio.post(
      '/messages',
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
            if (parsed['type'] == 'content_block_delta') {
              final delta = parsed['delta'] as Map?;
              yield delta?['text'] as String? ?? '';
            }
          } catch (_) {}
        }
      }
    }
  }

  Map<String, dynamic> _buildBody(AiRequest request) {
    final msgs = <Map<String, dynamic>>[];
    final systemMsgs = <String>[];

    for (final msg in request.messages) {
      switch (msg.role) {
        case ChatMessageRole.system:
          systemMsgs.add(msg.content);
          break;
        case ChatMessageRole.user:
          msgs.add({'role': 'user', 'content': msg.content});
          break;
        case ChatMessageRole.assistant:
          msgs.add({'role': 'assistant', 'content': msg.content});
          break;
      }
    }

    return {
      'model': _model,
      'max_tokens': request.maxTokens,
      'temperature': request.temperature,
      if (systemMsgs.isNotEmpty) 'system': systemMsgs.join('\n'),
      'messages': msgs,
    };
  }

  AiResponse _parseResponse(Map<String, dynamic> data) {
    final content = data['content'] as List? ?? [];
    String text = '';
    for (final block in content) {
      if (block is Map && block['type'] == 'text') {
        text += block['text'] as String? ?? '';
      }
    }
    final usage = data['usage'] as Map?;
    return AiResponse(
      message: ChatMessage.assistant(text),
      model: data['model'] as String?,
      inputTokens: usage?['input_tokens'] as int?,
      outputTokens: usage?['output_tokens'] as int?,
    );
  }
}
