import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rule_base.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bloc_emit.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bloc_close.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bloc_builder_missing_bloc.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bloc_empty_listener.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bloc_consumer_guard.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/prefer_consumer_widget.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/prefer_context_select.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/cross_file_widget_duplication.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/prefer_listview_separated.dart';

({CompilationUnit unit, LineInfo li, String src}) _parse(String src) {
  final r = parseString(content: src, throwIfDiagnostics: false);
  return (unit: r.unit, li: LineInfo.fromSource(src), src: src);
}

void main() {
  group('BlocEmitRule', () {
    test('allows emit inside Bloc method', () {
      const src = '''
class MyBloc extends Bloc<Event, State> {
  void onEvent() {
    emit(newState);
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmitRule().check(p.unit, p.li, 'my_bloc.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('allows emit inside Cubit method', () {
      const src = '''
class MyCubit extends Cubit<State> {
  void doSomething() {
    emit(newState);
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmitRule().check(p.unit, p.li, 'my_cubit.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags emit called outside class', () {
      const src = '''
void helper() {
  emit(newState);
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmitRule().check(p.unit, p.li, 'helper.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('flags emit called on external instance', () {
      const src = '''
class MyWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    bloc.emit(newState);
    return Container();
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmitRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });
  });

  group('BlocCloseRule', () {
    test('allows close calling super.close()', () {
      const src = '''
class MyBloc extends Bloc<Event, State> {
  @override
  Future<void> close() {
    doCleanup();
    return super.close();
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocCloseRule().check(p.unit, p.li, 'my_bloc.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags close missing super.close()', () {
      const src = '''
class MyBloc extends Bloc<Event, State> {
  @override
  Future<void> close() {
    doCleanup();
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocCloseRule().check(p.unit, p.li, 'my_bloc.dart', src, sink);
      expect(sink.findings.length, 1);
    });
  });

  group('BlocBuilderMissingBlocRule', () {
    test('allows BlocBuilder with bloc argument when bloc is in scope', () {
      const src = '''
class MyWidget extends StatelessWidget {
  final MyBloc myBloc;
  MyWidget(this.myBloc);
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyBloc, MyState>(
      bloc: myBloc,
      builder: (context, state) => Container(),
    );
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocBuilderMissingBlocRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags BlocBuilder missing bloc argument when bloc is in scope', () {
      const src = '''
class MyWidget extends StatelessWidget {
  final MyBloc myBloc;
  MyWidget(this.myBloc);
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyBloc, MyState>(
      builder: (context, state) => Container(),
    );
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocBuilderMissingBlocRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('allows BlocBuilder missing bloc argument when no bloc is in scope', () {
      const src = '''
class MyWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyBloc, MyState>(
      builder: (context, state) => Container(),
    );
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocBuilderMissingBlocRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('BlocEmptyListenerRule', () {
    test('allows non-empty listener', () {
      const src = '''
final listener = BlocListener<MyBloc, MyState>(
  listener: (context, state) {
    print(state);
  },
  child: Container(),
);
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmptyListenerRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags empty block listener', () {
      const src = '''
final listener = BlocListener<MyBloc, MyState>(
  listener: (context, state) {},
  child: Container(),
);
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmptyListenerRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('flags null arrow expression listener', () {
      const src = '''
final listener = BlocConsumer<MyBloc, MyState>(
  listener: (context, state) => null,
  builder: (context, state) => Container(),
);
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocEmptyListenerRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });
  });

  group('BlocConsumerGuardRule', () {
    test('allows guarded state access', () {
      const src = '''
final consumer = BlocConsumer<MyBloc, MyState>(
  listener: (context, state) {
    if (state is SuccessState) {
      print(state.data);
    }
  },
  builder: (context, state) {
    return state.when(
      loading: () => Container(),
      success: (data) => Text(data),
    );
  },
);
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocConsumerGuardRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags unguarded state accesses', () {
      const src = '''
final consumer = BlocConsumer<MyBloc, MyState>(
  listener: (context, state) {
    print(state.data);
  },
  builder: (context, state) {
    return Text(state.data);
  },
);
''';
      final p = _parse(src);
      final sink = RuleSink();
      BlocConsumerGuardRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 2); // flags both builder and listener
    });
  });

  group('PreferConsumerWidgetRule', () {
    test('allows StatefulWidget with state fields or setState', () {
      const src = '''
class CounterWidget extends StatefulWidget {
  @override
  State<CounterWidget> createState() => _CounterWidgetState();
}
class _CounterWidgetState extends State<CounterWidget> {
  int _counter = 0;
  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () => setState(() => _counter++),
      child: Text('\$_counter'),
    );
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferConsumerWidgetRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags StatefulWidget with no mutable state or setState', () {
      const src = '''
class StaticStateful extends StatefulWidget {
  @override
  State<StaticStateful> createState() => _StaticStatefulState();
}
class _StaticStatefulState extends State<StaticStateful> {
  final String title = 'Hello';
  @override
  Widget build(BuildContext context) {
    return Text(title);
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferConsumerWidgetRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });
  });

  group('PreferContextSelectRule', () {
    test('allows simple watch', () {
      const src = '''
Widget build(BuildContext context) {
  final state = context.watch<MyBloc>();
  return Container();
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferContextSelectRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('flags context.watch followed by property chain', () {
      const src = '''
Widget build(BuildContext context) {
  final name = context.watch<MyBloc>().state.userName;
  final age = ref.watch(ageProvider).value;
  return Container();
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferContextSelectRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 2);
    });
  });

  group('CrossFileWidgetDuplicationRule', () {
    test('flags widgets duplicated across 3+ files', () {
      const w1 = '''
class DuplicateWidget extends StatelessWidget {
  final String title;
  const DuplicateWidget({required this.title});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: Text(title, style: TextStyle(fontSize: 24)),
      ),
    );
  }
}
''';
      final rule = CrossFileWidgetDuplicationRule();
      final sink = RuleSink();

      final p1 = _parse(w1);
      final p2 = _parse(w1);
      final p3 = _parse(w1);

      rule.check(p1.unit, p1.li, 'file1.dart', w1, sink);
      rule.check(p2.unit, p2.li, 'file2.dart', w1, sink);
      rule.check(p3.unit, p3.li, 'file3.dart', w1, sink);

      rule.finalize(sink);
      expect(sink.findings.length, 3);
    });

    test('does not flag widgets duplicated only in 2 files', () {
      const w1 = '''
class DuplicateWidget extends StatelessWidget {
  final String title;
  const DuplicateWidget({required this.title});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: Text(title, style: TextStyle(fontSize: 24)),
      ),
    );
  }
}
''';
      final rule = CrossFileWidgetDuplicationRule();
      final sink = RuleSink();

      final p1 = _parse(w1);
      final p2 = _parse(w1);

      rule.check(p1.unit, p1.li, 'file1.dart', w1, sink);
      rule.check(p2.unit, p2.li, 'file2.dart', w1, sink);

      rule.finalize(sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('PreferListViewSeparatedRule', () {
    test('flags manual index checks inside List.generate', () {
      const src = '''
Widget build(BuildContext context) {
  return Column(
    children: List.generate(items.length, (index) {
      return Column(
        children: [
          ItemWidget(items[index]),
          if (index < items.length - 1) const Divider(),
        ],
      );
    }),
  );
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferListViewSeparatedRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('flags manual index checks inside for loop', () {
      const src = '''
Widget build(BuildContext context) {
  final list = <Widget>[];
  for (var i = 0; i < items.length; i++) {
    list.add(ItemWidget(items[i]));
    if (i != items.length - 1) {
      list.add(const Divider());
    }
  }
  return Column(children: list);
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferListViewSeparatedRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('allows standard loops without index-based separator checks', () {
      const src = '''
Widget build(BuildContext context) {
  return Column(
    children: List.generate(items.length, (index) => Text('\$index')),
  );
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      PreferListViewSeparatedRule().check(p.unit, p.li, 'widget.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });
}
