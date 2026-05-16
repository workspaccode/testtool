import 'dart:async';

import '../domain/ports/scanner.dart';

class ScannerProgressEvent {
  const ScannerProgressEvent({
    required this.scannerName,
    required this.event,
  });
  final String scannerName;
  final ScanEvent event;
}

class ProgressBus {
  final _controller = StreamController<ScannerProgressEvent>.broadcast();

  Stream<ScannerProgressEvent> get stream => _controller.stream;

  void emit(String scannerName, ScanEvent event) =>
      _controller.add(ScannerProgressEvent(scannerName: scannerName, event: event));

  Future<void> close() => _controller.close();
}
