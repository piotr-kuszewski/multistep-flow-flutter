import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

final class TextChanged extends FlowStepEvent {
  const TextChanged(this.value);

  final String value;
}

final class NextPressed extends FlowStepEvent {
  const NextPressed();
}

class StepABloc extends FlowStepBloc<void, String, void> {
  StepABloc({
    required ObserveStep<void, String, void> observe,
    required UpdateStepInput<void, String, void> update,
    required void Function() next,
  }) : super(observe) {
    on<TextChanged>((event, _) => update((_) => event.value));
    on<NextPressed>((_, __) => next());
  }
}

Step<void, String, void> stepA([String input = '']) =>
    const StepA()(userInput: input);

void main() {
  late TestFlow flow;
  late int nextCalls;

  StepABloc makeBloc() => StepABloc(
        observe: ObserveStep(flow, const StepA()),
        update: UpdateStepInput(flow, const StepA()),
        next: () => nextCalls++,
      );

  setUp(() {
    flow = TestFlow();
    nextCalls = 0;
  });

  test('initial state is the current snapshot of the step', () async {
    await flow.start(stepA('hello'));
    final bloc = makeBloc();
    addTearDown(bloc.close);

    expect(bloc.state, ObserveStep(flow, const StepA()).current);
    expect(bloc.state.userInput, 'hello');
    expect(bloc.state.isCurrent, isTrue);
    expect(bloc.state.isBusy, isFalse);
  });

  test('state follows the flow', () async {
    await flow.start(stepA());
    final bloc = makeBloc();
    addTearDown(bloc.close);

    flow.updateUserInput(const StepA(), (_) => 'changed');
    await pumpEventQueue();

    expect(bloc.state.userInput, 'changed');
  });

  test('an input event updates the flow and the state', () async {
    await flow.start(stepA());
    final bloc = makeBloc();
    addTearDown(bloc.close);

    bloc.add(const TextChanged('typed'));
    await pumpEventQueue();

    expect(flow.state.currentStep.userInput, 'typed');
    expect(bloc.state.userInput, 'typed');
  });

  test('the next event calls the next callback', () async {
    await flow.start(stepA());
    final bloc = makeBloc();
    addTearDown(bloc.close);

    bloc.add(const NextPressed());
    await pumpEventQueue();

    expect(nextCalls, 1);
  });

  test('state reports the busy flag during an action', () async {
    await flow.start(stepA());
    final bloc = makeBloc();
    addTearDown(bloc.close);
    final gate = Completer<void>();

    final result = flow.run((scope) => gate.future);
    await pumpEventQueue();
    expect(bloc.state.isBusy, isTrue);
    expect(bloc.state.isEnabled, isFalse);

    // Input is ignored while busy.
    bloc.add(const TextChanged('late'));
    await pumpEventQueue();
    expect(flow.state.currentStep.userInput, '');

    gate.complete();
    await result;
    await pumpEventQueue();
    expect(bloc.state.isBusy, isFalse);
    expect(bloc.state.isEnabled, isTrue);
  });

  test('state is not current after the flow moved on, and input is ignored',
      () async {
    await flow.start(stepA('kept'));
    final bloc = makeBloc();
    addTearDown(bloc.close);

    await goTo(flow, const StepB()(userInput: ''));
    await pumpEventQueue();

    expect(bloc.state.isCurrent, isFalse);
    expect(bloc.state.userInput, 'kept');

    bloc.add(const TextChanged('nope'));
    await pumpEventQueue();
    expect(bloc.state.userInput, 'kept');
    expect(flow.state.history.first.userInput, 'kept');
  });

  test('becomes current again when the flow goes back', () async {
    await flow.start(stepA('kept'));
    final bloc = makeBloc();
    addTearDown(bloc.close);
    await goTo(flow, const StepB()(userInput: ''));
    await pumpEventQueue();

    await GoBackInFlow<AnyTestStep>(flow)();
    await pumpEventQueue();

    expect(bloc.state.isCurrent, isTrue);
  });

  test('a bloc created for a step in the history is not current', () async {
    await flow.start(stepA('old'));
    await goTo(flow, const StepB()(userInput: ''));
    final bloc = makeBloc();
    addTearDown(bloc.close);

    expect(bloc.state.isCurrent, isFalse);
    expect(bloc.state.userInput, 'old');
  });

  test('no states are emitted and nothing throws after close', () async {
    await flow.start(stepA());
    final bloc = makeBloc();
    final states = <Object>[];
    final subscription = bloc.stream.listen(states.add);

    await bloc.close();
    flow.updateUserInput(const StepA(), (_) => 'after close');
    await goTo(flow, const StepB()(userInput: ''));
    await pumpEventQueue();

    expect(bloc.isClosed, isTrue);
    expect(states, isEmpty);
    expect(bloc.state.userInput, '');
    await subscription.cancel();
  });

  test('constructing it before the step exists throws StateError', () async {
    expect(makeBloc, throwsStateError);

    await flow.start(const StepB()(userInput: ''));
    expect(makeBloc, throwsStateError);
  });
}
