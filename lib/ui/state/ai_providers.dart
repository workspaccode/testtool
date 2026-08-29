import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di.dart';
import '../../services/ai/ai_models.dart';
import '../../services/ai/ai_service.dart';
import '../../services/ai/ai_provider.dart';

final aiServiceProvider = Provider<AiService>((ref) => getIt<AiService>());

final aiProvidersConfigProvider =
    StateNotifierProvider<AiConfigNotifier, List<AiProviderConfig>>((ref) {
      return AiConfigNotifier(ref);
    });

class AiConfigNotifier extends StateNotifier<List<AiProviderConfig>> {
  AiConfigNotifier(this.ref) : super([]) {
    _load();
  }

  final Ref ref;

  void _load() {
    final svc = ref.read(aiServiceProvider);
    state = AiProviderType.values.map((t) {
      final p = svc.providers[t];
      return p?.config ?? AiProviderConfig(type: t);
    }).toList();
  }

  void update(AiProviderConfig c) {
    final svc = ref.read(aiServiceProvider);
    svc.saveConfig(c);
    final idx = state.indexWhere((e) => e.type == c.type);
    if (idx >= 0) {
      state = [...state]..[idx] = c;
    }
  }

  void setActive(AiProviderConfig c) {
    final svc = ref.read(aiServiceProvider);
    for (final config in state) {
      config.enabled = config.type == c.type;
    }
    svc.setActiveProvider(c);
    state = [...state];
  }
}

final activeAiProviderConfigProvider = Provider<AiProviderConfig?>((ref) {
  final svc = ref.watch(aiServiceProvider);
  return svc.activeConfig;
});

final activeAiProviderProvider = Provider<AiProvider?>((ref) {
  final svc = ref.watch(aiServiceProvider);
  return svc.activeProvider;
});

final aiChatHistoryProvider = Provider.family<List<ChatMessage>, String?>((
  ref,
  sessionId,
) {
  final svc = ref.watch(aiServiceProvider);
  return svc.getHistory(sessionId);
});

// ── Error context ──
final errorContextProvider = StateProvider<String?>((ref) => null);

// ── Project context ──
final projectContextProvider = StateProvider<String?>((ref) => null);
