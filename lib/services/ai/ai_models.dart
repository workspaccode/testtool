enum AiProviderType {
  gemini,
  claude,
  minimax,
  glm,
  openai,
  deepseek,
  ollama;

  String get displayName {
    switch (this) {
      case AiProviderType.gemini: return 'Gemini';
      case AiProviderType.claude: return 'Claude';
      case AiProviderType.minimax: return 'MiniMax';
      case AiProviderType.glm: return 'GLM';
      case AiProviderType.openai: return 'OpenAI';
      case AiProviderType.deepseek: return 'DeepSeek';
      case AiProviderType.ollama: return 'Ollama (local)';
    }
  }

  List<String> get defaultModels {
    switch (this) {
      case AiProviderType.gemini: return ['gemini-2.0-flash', 'gemini-2.0-pro', 'gemini-2.5-pro'];
      case AiProviderType.claude: return ['claude-sonnet-4-20250514', 'claude-3-5-haiku-latest'];
      case AiProviderType.minimax: return ['MiniMax-Text-01'];
      case AiProviderType.glm: return ['glm-4-plus', 'glm-4-flash'];
      case AiProviderType.openai: return ['gpt-4o', 'gpt-4o-mini', 'o3-mini'];
      case AiProviderType.deepseek: return ['deepseek-chat', 'deepseek-reasoner'];
      case AiProviderType.ollama:
        return [
          // Local (default endpoint 127.0.0.1:11434)
          'glm-5.2', 'glm-4.5', 'qwen3:8b',
          // Ollama Cloud (https://ollama.com/v1)
          'qwen3-coder:480b', 'gpt-oss:120b', 'deepseek-v3.1:67b',
        ];
    }
  }
}

enum ChatMessageRole { system, user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    this.timestamp,
  });
  final ChatMessageRole role;
  final String content;
  final DateTime? timestamp;

  bool get isUser => role == ChatMessageRole.user;
  bool get isAssistant => role == ChatMessageRole.assistant;
  bool get isSystem => role == ChatMessageRole.system;

  factory ChatMessage.user(String content) =>
      ChatMessage(role: ChatMessageRole.user, content: content, timestamp: DateTime.now());
  factory ChatMessage.assistant(String content) =>
      ChatMessage(role: ChatMessageRole.assistant, content: content, timestamp: DateTime.now());
  factory ChatMessage.system(String content) =>
      ChatMessage(role: ChatMessageRole.system, content: content);
}

class AiRequest {
  const AiRequest({
    required this.messages,
    this.model,
    this.temperature = 0.7,
    this.maxTokens = 4096,
    this.systemPrompt,
  });
  final List<ChatMessage> messages;
  final String? model;
  final double temperature;
  final int maxTokens;
  final String? systemPrompt;
}

class AiResponse {
  const AiResponse({
    required this.message,
    this.model,
    this.inputTokens,
    this.outputTokens,
  });
  final ChatMessage message;
  final String? model;
  final int? inputTokens;
  final int? outputTokens;
}

class AiProviderConfig {
  AiProviderConfig({
    required this.type,
    this.apiKey = '',
    this.model,
    this.baseUrl,
    this.enabled = false,
  });
  final AiProviderType type;
  String apiKey;
  String? model;
  String? baseUrl;
  bool enabled;
}
