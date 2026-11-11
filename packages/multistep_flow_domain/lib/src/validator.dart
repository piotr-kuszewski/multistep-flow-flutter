part of 'core.dart';

/// Validates the user input of a step.
///
/// The validator of a step runs automatically each time the user input is
/// updated with `MultiStepFlow.updateUserInput`. It does not run when a step
/// arrives from elsewhere (for example from a backend) unless validation is
/// requested explicitly with `validateUserInput: true`.
abstract class UserInputValidator<I, V> {
  const UserInputValidator();

  V validate(ValidationContext<I, V> context);
}

/// Everything a validator may look at.
final class ValidationContext<I, V> {
  const ValidationContext({
    required this.currentUserInput,
    required this.newUserInput,
    required this.currentValidationResult,
    required this.flowState,
    required this.isFullValidation,
  });

  /// The input before the change. Equal to [newUserInput] on a full
  /// validation.
  final I currentUserInput;
  final I newUserInput;
  final V currentValidationResult;

  /// The state of the flow the step belongs to, including the history, so a
  /// validator can compare against earlier steps (for example "repeat the
  /// passcode"). When a new step is validated while being set, this is the
  /// state as it will be once the step is set.
  final FlowState<AnyStepType> flowState;

  /// `true` when the whole input must be validated regardless of what
  /// changed: the step was just set or the flow was started with
  /// `validateUserInput: true`.
  final bool isFullValidation;
}

/// A validator composed of independent field validators.
///
/// On an input update only the fields whose value changed are validated
/// again; on a full validation all of them are.
///
/// ```dart
/// class AddressValidator extends CompositeUserInputValidator<Address, AddressErrors> {
///   AddressValidator() {
///     addField<String, String?>(
///       value: (input) => input.zip,
///       validate: (zip) => zip.length == 5 ? null : 'Invalid ZIP',
///       merge: (result, zipError) => result.copyWith(zip: zipError),
///     );
///   }
/// }
/// ```
abstract class CompositeUserInputValidator<I, V>
    extends UserInputValidator<I, V> {
  final List<V Function(ValidationContext<I, V> context, V result)> _fields =
      [];

  /// Registers a field validator.
  ///
  /// [value] extracts the field from the input, [validate] validates it and
  /// [merge] writes the field's result into the overall validation result.
  void addField<F, R>({
    required F Function(I input) value,
    required R Function(F value) validate,
    required V Function(V result, R fieldResult) merge,
  }) {
    _fields.add((context, result) {
      final newValue = value(context.newUserInput);
      if (!context.isFullValidation &&
          value(context.currentUserInput) == newValue) {
        return result;
      }
      return merge(result, validate(newValue));
    });
  }

  @override
  V validate(ValidationContext<I, V> context) => _fields.fold(
        context.currentValidationResult,
        (result, field) => field(context, result),
      );
}
