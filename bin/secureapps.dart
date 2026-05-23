import 'package:secureapps/cli/cli_agent.dart';

void main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    print('''
SecureApps CLI — AI-powered security assistant

Usage:
  dart run bin/secureapps.dart          Start interactive chat
  dart run bin/secureapps.dart <query>  Ask a single question
  dart run bin/secureapps.dart --help   Show this help

Commands in interactive mode:
  /help        Show this help
  /clear       Clear chat history
  /config      Show current AI provider config
  /providers   List available providers
  /exit        Exit the CLI

Environment:
  SECUREAPPS_API_KEY    API key for the AI provider
  SECUREAPPS_PROVIDER   Provider type (gemini, claude, openai, etc.)
  SECUREAPPS_MODEL      Model name override
''');
    return;
  }

  final agent = CliAgent();
  try {
    await agent.initialize();

    if (args.isNotEmpty) {
      await agent.askOnce(args.join(' '));
    } else {
      await agent.interactive();
    }
  } finally {
    agent.dispose();
  }
}
