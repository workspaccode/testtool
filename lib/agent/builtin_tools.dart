/// Built-in CLI tools the agent may invoke. Single source shared by the
/// agent tool inventory and the Settings "Scanner Tool Detection" section.
class BuiltinToolDef {
  const BuiltinToolDef({
    required this.binary,
    required this.label,
    required this.description,
    this.defaultArgs = const [],
    this.category = 'general',
    this.docs,
  });

  final String binary;
  final String label;
  final String description;

  /// Suggested args when the agent invokes this tool with no args.
  /// `{target}` is substituted with the target path at dispatch time.
  final List<String> defaultArgs;
  final String category;
  final String? docs;
}

const builtinTools = <BuiltinToolDef>[
  BuiltinToolDef(
    binary: 'semgrep',
    label: 'semgrep (SAST extra rules)',
    description: 'Static analysis with community/custom rule sets.',
    defaultArgs: ['--config', 'auto', '--json', '{target}'],
    category: 'sast',
    docs: 'https://semgrep.dev/docs/getting-started/',
  ),
  BuiltinToolDef(
    binary: 'adb',
    label: 'adb (live device scan)',
    description: 'Android device inspection: packages, permissions, logs.',
    category: 'dynamic',
    docs: 'https://developer.android.com/tools/adb',
  ),
  BuiltinToolDef(
    binary: 'aapt2',
    label: 'aapt2 (manifest decode)',
    description: 'Decode APK manifests and resources.',
    category: 'static',
    docs: 'https://developer.android.com/tools/aapt2',
  ),
  BuiltinToolDef(
    binary: 'apktool',
    label: 'apktool (deep APK decode)',
    description: 'Full APK decode: manifest, resources, smali.',
    defaultArgs: [
      'decode',
      '--force',
      '{target}',
      '-o',
      '{workDir}/apktool_out',
    ],
    category: 'static',
    docs: 'https://apktool.org/docs/install/',
  ),
  BuiltinToolDef(
    binary: 'docker',
    label: 'docker (MobSF host)',
    description: 'Run containerized analyzers such as MobSF.',
    category: 'dynamic',
    docs: 'https://docs.docker.com/desktop/install/windows-install/',
  ),
  BuiltinToolDef(
    binary: 'git',
    label: 'git (Git URL scan)',
    description: 'Repository inspection: history, branches, config.',
    defaultArgs: ['log', '--oneline', '-20'],
    category: 'general',
    docs: 'https://git-scm.com/downloads',
  ),
  BuiltinToolDef(
    binary: 'dart',
    label: 'dart (analyzer/analyze)',
    description: 'Dart static analysis and pub tooling.',
    defaultArgs: ['analyze', '{target}'],
    category: 'sast',
  ),
  BuiltinToolDef(
    binary: 'flutter',
    label: 'flutter (project tooling)',
    description: 'Flutter project inspection and dependency listing.',
    defaultArgs: ['pub', 'deps', '--style=compact'],
    category: 'sca',
  ),
  BuiltinToolDef(
    binary: 'opencode',
    label: 'opencode (sub-agent runner)',
    description:
        'Delegate a focused sub-task to the opencode coding agent. '
        'Args are treated as a single prompt string.',
    category: 'general',
  ),
];
