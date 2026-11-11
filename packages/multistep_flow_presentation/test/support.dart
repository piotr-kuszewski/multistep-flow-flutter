import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

sealed class TestStep<P, I, V> extends StepType<P, I, V> {
  const TestStep();
}

final class StepA extends TestStep<void, String, void> {
  const StepA();
}

final class StepB extends TestStep<void, String, void> {
  const StepB();
}

final class StepC extends TestStep<void, String, void> {
  const StepC();
}

final class StepD extends TestStep<void, String, void> {
  const StepD();
}

typedef AnyTestStep = TestStep<Object?, Object?, Object?>;

class TestFlow extends MultiStepFlow<AnyTestStep> {
  TestFlow({super.historyEnabled});
}

Future<void> goTo(MultiStepFlow<AnyTestStep> flow, AnyStep step) =>
    flow.run((scope) async => scope.setStep(step));

/// A simple screen: Scaffold with an AppBar (automatic back button).
Widget screenFor(BuildContext context, AnyTestStep type) => Scaffold(
      appBar: AppBar(title: Text('title ${type.name}')),
      body: Text('screen ${type.name}'),
    );

class CountingObserver extends NavigatorObserver {
  final List<String> events = [];
  int pushes = 0;
  int pops = 0;
  int removes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
    events.add('push ${route.settings.name}');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
    events.add('pop ${route.settings.name}');
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    removes++;
    events.add('remove ${route.settings.name}');
  }

  int get total => pushes + pops + removes;
}

/// Number of pages (Scaffolds) in the stack, including the offstage ones.
int pageCount() => find.byType(Scaffold, skipOffstage: false).evaluate().length;
