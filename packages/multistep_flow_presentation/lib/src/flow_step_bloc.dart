import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// The base class of the events of a step screen's bloc.
abstract class FlowStepEvent {
  const FlowStepEvent();
}

final class _StepChanged<P, I, V> extends FlowStepEvent {
  const _StepChanged(this.snapshot);

  final StepSnapshot<P, I, V> snapshot;
}

/// The base bloc of one step screen.
///
/// Its state is the [StepSnapshot] of the step: the latest version of the
/// step, whether it is current and whether the flow is busy. The flow stays
/// the single source of truth and is reached only through use cases, so the
/// presentation layer does not depend on it.
///
/// Create the bloc when the screen of the step is built, that is while the
/// step is the current one or part of the history.
///
/// ```dart
/// sealed class EnterNameEvent extends FlowStepEvent {
///   const EnterNameEvent();
/// }
/// final class NameChanged extends EnterNameEvent {
///   const NameChanged(this.value);
///   final String value;
/// }
/// final class NameSubmitted extends EnterNameEvent {
///   const NameSubmitted();
/// }
///
/// class EnterNameBloc extends FlowStepBloc<void, String, NameError?> {
///   EnterNameBloc({
///     required ObserveName observe,
///     required UpdateName update,
///     required ContinueOnboarding next,
///   }) : super(observe) {
///     on<NameChanged>((event, _) => update((_) => event.value));
///     on<NameSubmitted>((_, __) => next());
///   }
/// }
/// ```
abstract class FlowStepBloc<P, I, V>
    extends Bloc<FlowStepEvent, StepSnapshot<P, I, V>> {
  FlowStepBloc(ObserveStep<P, I, V> observe) : super(observe.current) {
    on<_StepChanged<P, I, V>>((event, emit) => emit(event.snapshot));
    _subscription = observe().listen((snapshot) {
      if (!isClosed) add(_StepChanged<P, I, V>(snapshot));
    });
  }

  late final StreamSubscription<StepSnapshot<P, I, V>> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
