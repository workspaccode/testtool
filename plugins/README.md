# Vibeyard Plugins

Drop a `.yaml` manifest file here to register custom scanners and inspector tabs.

## Manifest Format

```yaml
name: my-custom-scanner
version: 1.0.0
description: Scans for custom vulnerability patterns

# Custom scanner definitions
scanners:
  - name: my_scanner
    category: sast          # sca | sast | mast | uiux | custom
    entry_point: lib/my_scanner.dart

# Custom inspector tabs
inspector_tabs:
  - label: "My Analysis"
    icon: bug_report        # Material icon name
    entry_point: lib/my_tab.dart

# System dependencies
required_binaries:
  - my-tool
```

## How It Works

1. Place a `.yaml` file in this directory
2. Restart Vibeyard — the plugin registry discovers manifests at startup
3. Registered scanners appear in the scan plan automatically
4. Inspector tabs appear in the Inspector shell

## Notes

- Phase 6 supports manifest discovery only. Dart code loading requires build-time integration.
- For full plugin support, add your scanner to `lib/scanners/` and register in `lib/core/di.dart`.
- The manifest system is a foundation for runtime plugin loading in future releases.
