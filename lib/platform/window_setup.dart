import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

// Window controls widget moved to lib/ui/widgets/window_controls.dart.
// Re-exported here so existing imports keep working during the redesign
// migration; migrate callers to the new path.
export '../ui/widgets/window_controls.dart';

Future<void> setupWindow() async {
  if (!_isDesktop()) return;
  await windowManager.ensureInitialized();
  const opts = WindowOptions(
    size: Size(1280, 800),
    minimumSize: Size(960, 640),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
    title: 'Secureapps',
  );
  await windowManager.waitUntilReadyToShow(opts, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

bool _isDesktop() => Platform.isWindows || Platform.isMacOS || Platform.isLinux;

/// Lock state for the app. When locked, the window controls are
/// disabled and a lock overlay is shown.
final windowLockedProvider = StateProvider<bool>((ref) => false);