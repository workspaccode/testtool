import 'ai_models.dart';

abstract class AiProvider {
  AiProviderType get type;
  AiProviderConfig get config;
  set config(AiProviderConfig c);

  bool get isConfigured => config.apiKey.isNotEmpty;

  Future<AiResponse> sendMessage(AiRequest request);
  Stream<String> streamMessage(AiRequest request);
}
