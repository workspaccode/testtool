import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/di.dart';
import 'core/logging.dart';
import 'platform/window_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initLogging();
  await setupWindow();
  await configureDependencies();
  runApp(const ProviderScope(child: SecureappsApp()));
}

