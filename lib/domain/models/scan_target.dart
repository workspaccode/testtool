enum TargetKind { sourceDir, gitUrl, apkFile, liveDevice, singleFile }

sealed class ScanTarget {
  const ScanTarget({required this.id, required this.created});
  final String id;
  final DateTime created;
  TargetKind get kind;
}

class SourceDirTarget extends ScanTarget {
  const SourceDirTarget({
    required super.id,
    required super.created,
    required this.absolutePath,
  });
  final String absolutePath;
  @override
  TargetKind get kind => TargetKind.sourceDir;
}

class GitUrlTarget extends ScanTarget {
  const GitUrlTarget({
    required super.id,
    required super.created,
    required this.url,
    this.ref,
  });
  final Uri url;
  final String? ref;
  @override
  TargetKind get kind => TargetKind.gitUrl;
}

class ApkFileTarget extends ScanTarget {
  const ApkFileTarget({
    required super.id,
    required super.created,
    required this.absolutePath,
    required this.sha256,
  });
  final String absolutePath;
  final String sha256;
  @override
  TargetKind get kind => TargetKind.apkFile;
}

class LiveDeviceTarget extends ScanTarget {
  const LiveDeviceTarget({
    required super.id,
    required super.created,
    required this.adbSerial,
    required this.packageName,
  });
  final String adbSerial;
  final String packageName;
  @override
  TargetKind get kind => TargetKind.liveDevice;
}

class FileTarget extends ScanTarget {
  const FileTarget({
    required super.id,
    required super.created,
    required this.absolutePath,
  });
  final String absolutePath;
  @override
  TargetKind get kind => TargetKind.singleFile;
}
