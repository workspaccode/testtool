import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:process_run/process_run.dart';

class SubprocessResult {
  const SubprocessResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
    required this.duration,
  });
  final int exitCode;
  final String stdout;
  final String stderr;
  final Duration duration;
  bool get ok => exitCode == 0;
}

class SubprocessRunner {
  Future<bool> isAvailable(String binary) async {
    try {
      final path = await which(binary);
      return path != null;
    } catch (_) {
      return false;
    }
  }

  Future<SubprocessResult> run(
    String executable,
    List<String> args, {
    String? workingDirectory,
    Map<String, String>? environment,
    Duration timeout = const Duration(minutes: 5),
    void Function(String line)? onStdout,
    void Function(String line)? onStderr,
  }) async {
    final started = DateTime.now();
    final proc = await Process.start(
      executable,
      args,
      workingDirectory: workingDirectory,
      environment: environment,
      runInShell: Platform.isWindows,
    );

    final stdoutBuf = StringBuffer();
    final stderrBuf = StringBuffer();

    final stdoutSub = proc.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      stdoutBuf.writeln(line);
      onStdout?.call(line);
    });
    final stderrSub = proc.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      stderrBuf.writeln(line);
      onStderr?.call(line);
    });

    Timer? killTimer;
    var timedOut = false;
    killTimer = Timer(timeout, () {
      timedOut = true;
      proc.kill(ProcessSignal.sigkill);
    });

    final exit = await proc.exitCode;
    killTimer.cancel();
    await Future.wait([stdoutSub.cancel(), stderrSub.cancel()]);

    return SubprocessResult(
      exitCode: timedOut ? -1 : exit,
      stdout: stdoutBuf.toString(),
      stderr: stderrBuf.toString(),
      duration: DateTime.now().difference(started),
    );
  }
}
