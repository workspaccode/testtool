import 'dart:convert';
import 'dart:io';

import 'package:secureapps/services/ai/ai_models.dart';
import 'package:secureapps/services/ai/ai_provider.dart';
import 'package:secureapps/services/ai/providers/claude_provider.dart';
import 'package:secureapps/services/ai/providers/gemini_provider.dart';
import 'package:secureapps/services/ai/providers/glm_provider.dart';
import 'package:secureapps/services/ai/providers/minimax_provider.dart';
import 'package:secureapps/services/ai/providers/openai_provider.dart';

import 'cli_context.dart';

const _cyan = '\x1B[36m';
const _green = '\x1B[32m';
const _yellow = '\x1B[33m';
const _red = '\x1B[31m';
const _dim = '\x1B[2m';
const _reset = '\x1B[0m';
const _bold = '\x1B[1m';

class CliAgent {
  final Map<AiProviderType, AiProvider> providers = {};
  final List<ChatMessage> history = [];

  AiProviderConfig? _activeConfig;
  String _configPath = '';

  Future<void> initialize() async {
    _configPath = '${Directory.current.path}/.secureapps_config.json';

    providers[AiProviderType.gemini] = GeminiProvider();
    providers[AiProviderType.claude] = ClaudeProvider();
    providers[AiProviderType.minimax] = MiniMaxProvider();
    providers[AiProviderType.glm] = GlmProvider();
    providers[AiProviderType.openai] = OpenAIProvider();
    providers[AiProviderType.deepseek] = OpenAIProvider.deepSeek();

    final envKey = Platform.environment['SECUREAPPS_API_KEY'];
    final envProvider = Platform.environment['SECUREAPPS_PROVIDER'];
    final envModel = Platform.environment['SECUREAPPS_MODEL'];

    final config = _loadConfig();
    if (config != null) {
      _activeConfig = config;
    } else if (envKey != null) {
      final type = _parseProviderType(envProvider ?? 'gemini');
      _activeConfig = AiProviderConfig(
        type: type,
        apiKey: envKey,
        model: envModel ?? type.defaultModels.first,
        enabled: true,
      );
    }

    if (_activeConfig != null) {
      providers[_activeConfig!.type]?.config = _activeConfig!;
    }

    print('$_cyan${_bold}SecureApps CLI${_reset} $_dim(secureapps)${_reset}');
  }

  AiProviderType _parseProviderType(String s) {
    for (final t in AiProviderType.values) {
      if (t.name == s.toLowerCase()) return t;
    }
    return AiProviderType.gemini;
  }

  AiProviderConfig? _loadConfig() {
    final f = File(_configPath);
    if (!f.existsSync()) return null;
    try {
      final map = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return AiProviderConfig(
        type: _parseProviderType(map['type'] as String? ?? 'gemini'),
        apiKey: map['apiKey'] as String? ?? '',
        model: map['model'] as String?,
        baseUrl: map['baseUrl'] as String?,
        enabled: true,
      );
    } catch (_) {
      return null;
    }
  }

  void dispose() {}

  // ── Interactive chat loop ──

  Future<void> interactive() async {
    if (_activeConfig == null) {
      _showConfigPrompt();
      return;
    }

    print('Type your question or a command. Type $_dim/exit$_reset to quit.\n');

    while (true) {
      stdout.write('$_green${_bold}secureapps>$_reset ');
      final input = await _readMultiline();
      if (input == null) break;

      final trimmed = input.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed == '/exit') break;
      if (trimmed == '/quit') break;

      if (trimmed.startsWith('/')) {
        _handleCommand(trimmed);
        continue;
      }

      await _ask(trimmed, systemPrompt: _buildSystemPrompt());
    }
  }

  // ── Single-shot query ──

  Future<void> askOnce(String query) async {
    if (_activeConfig == null) {
      print('${_red}No AI provider configured.${_reset}');
      print('Set SECUREAPPS_API_KEY and SECUREAPPS_PROVIDER env vars.');
      return;
    }

    await _ask(query, systemPrompt: _buildSystemPrompt());
  }

  // ── Core ask method ──

  Future<void> _ask(String message, {String? systemPrompt}) async {
    final provider = providers[_activeConfig!.type];
    if (provider == null) {
      print('${_red}Provider ${_activeConfig!.type.name} not available.${_reset}');
      return;
    }

    history.add(ChatMessage.user(message));

    final messages = <ChatMessage>[
      if (systemPrompt != null) ChatMessage.system(systemPrompt),
      ...history,
    ];

    stdout.write('$_cyan${_bold}AI>$_reset ');

    final full = StringBuffer();
    try {
      await for (final chunk in provider.streamMessage(AiRequest(
        messages: messages,
        model: provider.config.model,
      ))) {
        full.write(chunk);
        stdout.write(chunk);
      }
      print('');
    } catch (e) {
      print('\n${_red}Error: $e${_reset}');
      return;
    }

    history.add(ChatMessage.assistant(full.toString()));
  }

  // ── Helpers ──

  Future<String?> _readMultiline() async {
    final line = stdin.readLineSync();
    if (line == null) return null;
    final trimmed = line.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  void _handleCommand(String cmd) {
    switch (cmd) {
      case '/help':
        print('$_cyan/help$_reset   Show this help');
        print('$_cyan/clear$_reset  Clear chat history');
        print('$_cyan/config$_reset Show current AI provider config');
        print('$_cyan/providers$_reset List available providers');
        print('$_cyan/context$_reset Show project context');
        print('$_cyan/exit$_reset   Exit');
      case '/clear':
        history.clear();
        print('History cleared.');
      case '/config':
        if (_activeConfig == null) {
          print('${_yellow}No AI provider configured.${_reset}');
        } else {
          print('${_bold}Active Provider:${_reset} ${_activeConfig!.type.name}');
          print('  Model:  ${_activeConfig!.model ?? 'default'}');
          print('  API Key: ${_activeConfig!.apiKey.isNotEmpty ? '****${_activeConfig!.apiKey.substring(_activeConfig!.apiKey.length > 4 ? _activeConfig!.apiKey.length - 4 : 0)}' : '<empty>'}');
          if (_activeConfig!.baseUrl != null) {
            print('  Base URL: ${_activeConfig!.baseUrl}');
          }
        }
      case '/providers':
        for (final entry in providers.entries) {
          final ok = entry.value.isConfigured;
          print('  ${ok ? _green : _dim}${entry.key.name}${ok ? '' : ' (not configured)'}$_reset');
        }
      case '/context':
        final ctx = CliContext.gather();
        print(ctx);
      default:
        print('Unknown command: $cmd. Type $_cyan/help$_reset');
    }
  }

  void _showConfigPrompt() {
    print('${_yellow}No AI provider configured.${_reset}');
    print('Set environment variables or create ${_dim}.secureapps_config.json$_reset:');
    print('');
    print('  \$env:SECUREAPPS_API_KEY = "your-key"');
    print('  \$env:SECUREAPPS_PROVIDER = "gemini"  # ${AiProviderType.values.map((t) => t.name).join(', ')}');
    print('');
    print('Or create ${_dim}.secureapps_config.json$_reset in the project root:');
    print('  {"type": "gemini", "apiKey": "your-key", "model": "gemini-2.0-flash"}');
  }

  String _buildSystemPrompt() {
    final context = CliContext.gather();
    return '''You are a security and development assistant integrated into SecureApps, an AI-powered security scanner. You help developers understand vulnerabilities, fix code issues, and improve app security.

Current project context:
$context

Answer concisely and directly. When suggesting code fixes, provide complete code snippets. Reference specific file paths and line numbers when relevant.''';
  }
}
