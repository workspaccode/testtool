import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const apiKey = 'AKIAIOSFODNN7EXAMPLE';
const stripeKey = 'sk_live_' 'REDACTEDTESTKEY' 'AAAAAAAAAAAAAAAAAAAA';

void main() => runApp(const VulnerableApp());

class VulnerableApp extends StatelessWidget {
  const VulnerableApp({super.key});

  Future<String> fetchUser() async {
    final r = await http.get(Uri.parse('http://api.example.com/user'));
    return r.body;
  }

  String makeToken() {
    final rng = Random();
    return List.generate(32, (_) => rng.nextInt(256).toRadixString(16)).join();
  }

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: Scaffold(body: Text('vulnerable')));
  }
}

class FakeWebView {
  void setJavaScriptMode(dynamic mode) {}
}

class FakeJsMode {
  static const unrestricted = 'unrestricted';
}

void setup() {
  FakeWebView().setJavaScriptMode(FakeJsMode.unrestricted);
}
