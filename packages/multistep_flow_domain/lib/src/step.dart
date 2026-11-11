part of 'core.dart';

/// A step type with any payload, user input and validation result.
typedef AnyStepType = StepType<Object?, Object?, Object?>;

/// A step of any type.
typedef AnyStep = Step<Object?, Object?, Object?>;

/// Defines one kind of step and the types of the data it carries.
///
/// - [P] payload: data the screen and the actions need, usually static.
/// - [I] user input: data the user provides or edits.
/// - [V] validation result: the outcome of validating the user input.
///
/// Use `void` (or `Null`) for the parts a step does not need.
///
/// Declare step types as classes with a const constructor and group the step
/// types of one flow under a sealed base class, so that `switch` over
/// `step.type` is checked for exhaustiveness:
///
/// ```dart
/// sealed class LoginStep<P, I, V> extends StepType<P, I, V> {
///   const LoginStep();
/// }
/// final class CollectUsername extends LoginStep<void, String, void> {
///   const CollectUsername();
/// }
/// final class CollectPassword extends LoginStep<void, String, PasswordCheck?> {
///   const CollectPassword();
/// }
/// ```
///
/// Two step types are the same when they are `==`. Const instances of a class
/// without fields are identical, so always create them with `const`.
abstract class StepType<P, I, V> {
  const StepType();

  /// A readable name, used in logs and error messages.
  String get name => runtimeType.toString();

  /// Creates a step of this type.
  ///
  /// A part may be omitted only when its type accepts `null`.
  Step<P, I, V> call({
    P? payload,
    I? userInput,
    V? validationResult,
    UserInputValidator<I, V>? validator,
    String? id,
  }) =>
      Step<P, I, V>._(
        type: this,
        payload: payload as P,
        userInput: userInput as I,
        validationResult: validationResult as V,
        validator: validator,
        id: id,
      );

  /// Returns [step] typed for this step type, or `null` when it is a step of
  /// another type.
  Step<P, I, V>? of(AnyStep step) =>
      step.type == this ? step as Step<P, I, V> : null;

  @override
  String toString() => name;
}

/// An immutable instance of a [StepType] hosted by a flow.
///
/// Create steps with the step type: `const CollectUsername()(userInput: '')`.
final class Step<P, I, V> {
  const Step._({
    required this.type,
    required this.payload,
    required this.userInput,
    required this.validationResult,
    required this.validator,
    required this.id,
  });

  final StepType<P, I, V> type;
  final P payload;
  final I userInput;
  final V validationResult;

  /// Validates the user input each time it is updated. Optional.
  final UserInputValidator<I, V>? validator;

  /// An optional identity of this step instance, typically assigned by a
  /// backend that owns the flow. It lets the backend recognise from which
  /// step of its history an action was submitted.
  final String? id;

  /// Copies the step with some parts replaced.
  ///
  /// The replacement functions receive the current value, which keeps the
  /// call unambiguous for nullable parts.
  Step<P, I, V> copyWith({
    P Function(P current)? payload,
    I Function(I current)? userInput,
    V Function(V current)? validationResult,
  }) =>
      Step<P, I, V>._(
        type: type,
        payload: payload == null ? this.payload : payload(this.payload),
        userInput:
            userInput == null ? this.userInput : userInput(this.userInput),
        validationResult: validationResult == null
            ? this.validationResult
            : validationResult(this.validationResult),
        validator: validator,
        id: id,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Step &&
          type == other.type &&
          payload == other.payload &&
          userInput == other.userInput &&
          validationResult == other.validationResult &&
          validator == other.validator &&
          id == other.id;

  @override
  int get hashCode =>
      Object.hash(type, payload, userInput, validationResult, validator, id);

  @override
  String toString() => 'Step(${type.name}'
      '${id == null ? '' : ', id: $id'}'
      ', payload: ${_describe(payload)}'
      ', userInput: ${_describe(userInput)}'
      ', validationResult: ${_describe(validationResult)})';

  static String _describe(Object? value) => value == null ? '-' : '$value';

  // Engine-side helpers. They are instance methods because they must run
  // where the step's own type arguments are known.

  /// The step with the user input and validation result of [other], which
  /// must be a step of the same type.
  Step<P, I, V> _reusingInputOf(AnyStep other) => Step<P, I, V>._(
        type: type,
        payload: payload,
        userInput: other.userInput as I,
        validationResult: other.validationResult as V,
        validator: validator,
        id: id,
      );

  /// The step with [mutator] applied to the user input and the validator,
  /// if any, run for the change.
  Step<P, I, V> _withUpdatedInput(
    I Function(I current) mutator,
    FlowState<AnyStepType> flowState,
  ) {
    final newInput = mutator(userInput);
    final validator = this.validator;
    return Step<P, I, V>._(
      type: type,
      payload: payload,
      userInput: newInput,
      validationResult: validator == null
          ? validationResult
          : validator.validate(ValidationContext<I, V>(
              currentUserInput: userInput,
              newUserInput: newInput,
              currentValidationResult: validationResult,
              flowState: flowState,
              isFullValidation: false,
            )),
      validator: validator,
      id: id,
    );
  }

  /// The step with its current user input validated from scratch.
  Step<P, I, V> _fullyValidated(FlowState<AnyStepType> flowState) {
    final validator = this.validator;
    if (validator == null) return this;
    return Step<P, I, V>._(
      type: type,
      payload: payload,
      userInput: userInput,
      validationResult: validator.validate(ValidationContext<I, V>(
        currentUserInput: userInput,
        newUserInput: userInput,
        currentValidationResult: validationResult,
        flowState: flowState,
        isFullValidation: true,
      )),
      validator: validator,
      id: id,
    );
  }
}
