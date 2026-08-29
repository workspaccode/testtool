import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logging.dart';
import 'ai_models.dart';
import 'ai_provider.dart';
import 'providers/claude_provider.dart';
import 'providers/gemini_provider.dart';
import 'providers/glm_provider.dart';
import 'providers/minimax_provider.dart';
import 'providers/ollama_provider.dart';
import 'providers/openai_provider.dart';

class AiService {
  final Map<AiProviderType, AiProvider> providers = {};
  final Map<String, List<ChatMessage>> chatHistories = {};
  final _messageController = StreamController<ChatMessage>.broadcast();

  Stream<ChatMessage> get messageStream => _messageController.stream;

  AiProviderConfig? activeConfig;
  String? activeSessionId;
  Box<String>? _box;

  AiProvider? get activeProvider =>
      activeConfig != null ? providers[activeConfig!.type] : null;

  AiService() {
    providers[AiProviderType.gemini] = GeminiProvider();
    providers[AiProviderType.claude] = ClaudeProvider();
    providers[AiProviderType.minimax] = MiniMaxProvider();
    providers[AiProviderType.glm] = GlmProvider();
    providers[AiProviderType.openai] = OpenAIProvider();
    providers[AiProviderType.deepseek] = OpenAIProvider.deepSeek();
    providers[AiProviderType.ollama] = OllamaProvider();
  }

  static Future<Box<String>> _openBox() async {
    final dir = await getApplicationSupportDirectory();
    final hiveDir = Directory(p.join(dir.path, 'secureapps', 'hive'));
    await hiveDir.create(recursive: true);
    Hive.init(hiveDir.path);
    return Hive.openBox<String>('ai_config_v1');
  }

  static Future<AiService> init() async {
    final svc = AiService();
    svc._box = await _openBox();
    svc._loadConfigs();
    return svc;
  }

  void _loadConfigs() {
    if (_box == null) return;
    for (final type in AiProviderType.values) {
      final data = _box!.get(type.name);
      if (data == null) continue;
      try {
        final map = jsonDecode(data) as Map<String, dynamic>;
        final c = AiProviderConfig(
          type: type,
          apiKey: map['apiKey'] as String? ?? '',
          model: map['model'] as String?,
          baseUrl: map['baseUrl'] as String?,
          enabled: map['enabled'] as bool? ?? false,
        );
        providers[type]?.config = c;
        if (c.enabled) activeConfig = c;
      } catch (e) {
        log.w('Failed to load config for $type: $e');
      }
    }
  }

  void setActiveProvider(AiProviderConfig c) {
    providers[c.type]?.config = c;
    activeConfig = c;
    c.enabled = true;
    _saveConfig(c);
  }

  void saveConfig(AiProviderConfig c) {
    providers[c.type]?.config = c;
    _saveConfig(c);
  }

  void _saveConfig(AiProviderConfig c) {
    if (_box == null) return;
    _box!.put(c.type.name, jsonEncode({
      'apiKey': c.apiKey,
      'model': c.model,
      'baseUrl': c.baseUrl,
      'enabled': c.enabled,
    }));
  }

  Future<AiResponse> sendMessage(String content,
      {String? sessionId, String? systemPrompt}) async {
    final provider = activeProvider;
    if (provider == null) throw Exception('No AI provider selected');
    final sid = sessionId ?? activeSessionId ?? 'default';
    activeSessionId = sid;
    chatHistories.putIfAbsent(sid, () => []);

    final userMsg = ChatMessage.user(content);
    chatHistories[sid]!.add(userMsg);
    _messageController.add(userMsg);

    final messages = <ChatMessage>[
      if (systemPrompt != null) ChatMessage.system(systemPrompt),
      ...chatHistories[sid]!,
    ];

    final response = await provider.sendMessage(AiRequest(
      messages: messages,
      model: provider.config.model,
    ));
    chatHistories[sid]!.add(response.message);
    _messageController.add(response.message);
    return response;
  }

  Stream<String> streamMessage(String content,
      {String? sessionId, String? systemPrompt}) async* {
    final provider = activeProvider;
    if (provider == null) throw Exception('No AI provider selected');
    final sid = sessionId ?? activeSessionId ?? 'default';
    activeSessionId = sid;
    chatHistories.putIfAbsent(sid, () => []);

    final userMsg = ChatMessage.user(content);
    chatHistories[sid]!.add(userMsg);
    _messageController.add(userMsg);

    final messages = <ChatMessage>[
      if (systemPrompt != null) ChatMessage.system(systemPrompt),
      ...chatHistories[sid]!,
    ];

    final full = StringBuffer();
    await for (final chunk in provider.streamMessage(AiRequest(
      messages: messages,
      model: provider.config.model,
    ))) {
      full.write(chunk);
      yield chunk;
    }
    final assistantMsg = ChatMessage.assistant(full.toString());
    chatHistories[sid]!.add(assistantMsg);
    _messageController.add(assistantMsg);
  }

  // ── Local skills and instructions auto-loader ──
  Future<String> readLocalSkillsAndInstructions(String? projectPath) async {
    final buf = StringBuffer();
    final dirsToCheck = <String>[];
    
    if (projectPath != null && projectPath.isNotEmpty) {
      dirsToCheck.add(projectPath);
    }
    dirsToCheck.add(Directory.current.path);
    
    final uniqueDirs = dirsToCheck.toSet().toList();
    
    for (final dirPath in uniqueDirs) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;
      
      // 1. Check for .claude/skills/ directory
      final skillsDir = Directory(p.join(dir.path, '.claude', 'skills'));
      if (await skillsDir.exists()) {
        try {
          final files = skillsDir.listSync();
          for (final entity in files) {
            if (entity is File && entity.path.endsWith('.md')) {
              final content = await entity.readAsString();
              buf.writeln('=== Skill / Rule: ${p.basename(entity.path)} ===');
              buf.writeln(content);
              buf.writeln();
            }
          }
        } catch (e) {
          log.w('Failed to read skills from ${skillsDir.path}: $e');
        }
      }
      
      // 2. Check for .claudecode instruction/rule file in root
      final claudecodeFile = File(p.join(dir.path, '.claudecode'));
      if (await claudecodeFile.exists()) {
        try {
          final content = await claudecodeFile.readAsString();
          buf.writeln('=== System Rule: .claudecode ===');
          buf.writeln(content);
          buf.writeln();
        } catch (e) {
          log.w('Failed to read .claudecode from ${dir.path}: $e');
        }
      }
      
      // 3. Check for .opencode / opencode instruction/rule files
      final opencodeFile = File(p.join(dir.path, '.opencode'));
      if (await opencodeFile.exists()) {
        try {
          final content = await opencodeFile.readAsString();
          buf.writeln('=== System Rule: .opencode ===');
          buf.writeln(content);
          buf.writeln();
        } catch (e) {
          log.w('Failed to read .opencode from ${dir.path}: $e');
        }
      }

      // 4. Check for gemini custom instruction files
      final geminiFile = File(p.join(dir.path, '.gemini_instructions'));
      if (await geminiFile.exists()) {
        try {
          final content = await geminiFile.readAsString();
          buf.writeln('=== System Rule: .gemini_instructions ===');
          buf.writeln(content);
          buf.writeln();
        } catch (e) {
          log.w('Failed to read .gemini_instructions from ${dir.path}: $e');
        }
      }
    }
    
    return buf.toString();
  }

  // ── File context: read current project files ──
  Future<String> readFileContext(String filePath) async {
    try {
      final f = File(filePath);
      if (!await f.exists()) return 'File not found: $filePath';
      return '=== $filePath ===\n${await f.readAsString()}';
    } catch (e) {
      return 'Error reading $filePath: $e';
    }
  }

  // ── Error context: capture latest error ──
  String? _lastError;

  void captureError(String error) => _lastError = error;
  String? get lastError => _lastError;

  List<ChatMessage> getHistory(String? sessionId) =>
      chatHistories[sessionId ?? activeSessionId ?? 'default'] ?? [];

  void clearHistory(String? sessionId) {
    chatHistories[sessionId ?? activeSessionId ?? 'default']?.clear();
  }

  void dispose() {
    _messageController.close();
    _box?.close();
  }
}
