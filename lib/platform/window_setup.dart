import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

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

/// A macOS-style window controls widget (traffic lights) that also
/// supports a custom lock state. The parent widget must mix in
/// [WindowListener] and call listener.dispose() appropriately.
class MacosWindowControls extends StatefulWidget {
  const MacosWindowControls({
    super.key,
    this.showTitle = false,
    this.locked = false,
  });

  final bool showTitle;
  final bool locked;

  @override
  State<MacosWindowControls> createState() => _MacosWindowControlsState();
}

class _MacosWindowControlsState extends State<MacosWindowControls>
    with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _refreshMaximized();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _isMaximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _isMaximized = false);

  Future<void> _refreshMaximized() async {
    final v = await windowManager.isMaximized();
    if (mounted) setState(() => _isMaximized = v);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.locked;
    return SizedBox(
      height: 40,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 12),
          // Close
          _TrafficLight(
            color: const Color(0xFFFF5F57),
            icon: Icons.close,
            onTap: disabled ? null : () async => await windowManager.close(),
          ),
          const SizedBox(width: 8),
          // Minimize
          _TrafficLight(
            color: const Color(0xFFFFBD2E),
            icon: Icons.minimize,
            iconSize: 12,
            onTap: disabled ? null : () async => await windowManager.minimize(),
          ),
          const SizedBox(width: 8),
          // Maximize / restore
          _TrafficLight(
            color: const Color(0xFF28C840),
            icon: _isMaximized ? Icons.fullscreen_exit : Icons.fullscreen,
            iconSize: 11,
            onTap: disabled
                ? null
                : () async {
                    if (_isMaximized) {
                      await windowManager.unmaximize();
                    } else {
                      await windowManager.maximize();
                    }
                  },
          ),
          if (widget.showTitle) ...[
            const SizedBox(width: 16),
            Text(
              'Secureapps',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrafficLight extends StatefulWidget {
  const _TrafficLight({
    required this.color,
    required this.icon,
    this.iconSize = 10,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final double iconSize;
  final VoidCallback? onTap;

  @override
  State<_TrafficLight> createState() => _TrafficLightState();
}

class _TrafficLightState extends State<_TrafficLight> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final dimmed = widget.onTap == null;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Opacity(
          opacity: dimmed ? 0.4 : 1.0,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: dimmed
                  ? widget.color.withValues(alpha: 0.6)
                  : widget.color,
              shape: BoxShape.circle,
              boxShadow: _hover && !dimmed
                  ? [
                      BoxShadow(
                        color: widget.color.withValues(alpha: 0.5),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: _hover && !dimmed
                ? Icon(
                    widget.icon,
                    size: widget.iconSize,
                    color: Colors.black87,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
