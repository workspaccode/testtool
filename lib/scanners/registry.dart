import '../domain/ports/scanner.dart';

class ScannerRegistry {
  final List<Scanner Function()> _factories = [];

  void register(Scanner Function() factory) => _factories.add(factory);

  List<Scanner> instantiate() => _factories.map((f) => f()).toList(growable: false);
}
