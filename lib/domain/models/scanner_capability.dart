import 'scan_target.dart';
import 'vulnerability.dart';

class ScannerCapability {
  const ScannerCapability({
    required this.name,
    required this.displayName,
    required this.category,
    required this.supportedTargets,
    this.requiredBinaries = const [],
    this.requiredDockerImage,
    this.networkRequired = false,
    this.estimatedDuration = const Duration(minutes: 5),
  });

  final String name;
  final String displayName;
  final ScanCategory category;
  final Set<TargetKind> supportedTargets;
  final List<String> requiredBinaries;
  final String? requiredDockerImage;
  final bool networkRequired;
  final Duration estimatedDuration;
}

class AvailabilityCheck {
  const AvailabilityCheck({
    required this.available,
    this.missingBinaries = const [],
    this.message,
    this.installInstructions,
  });
  final bool available;
  final List<String> missingBinaries;
  final String? message;
  final InstallInstructions? installInstructions;
}

class InstallInstructions {
  const InstallInstructions({
    required this.toolName,
    required this.description,
    required this.installCommands,
    this.docsUrl,
  });
  final String toolName;
  final String description;
  final List<String> installCommands;
  final String? docsUrl;
}
