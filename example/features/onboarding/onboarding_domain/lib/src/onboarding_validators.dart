import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'onboarding_steps.dart';

enum NameError { tooShort }

enum PasscodeError { notFourDigits }

/// A name needs at least two characters that are not whitespace.
class NameValidator extends UserInputValidator<String, NameError?> {
  const NameValidator();

  @override
  NameError? validate(ValidationContext<String, NameError?> context) =>
      context.newUserInput.replaceAll(RegExp(r'\s'), '').length >= 2
      ? null
      : NameError.tooShort;
}

/// A passcode is exactly four digits.
class PasscodeValidator extends UserInputValidator<String, PasscodeError?> {
  const PasscodeValidator();

  static final RegExp _fourDigits = RegExp(r'^\d{4}$');

  @override
  PasscodeError? validate(ValidationContext<String, PasscodeError?> context) =>
      _fourDigits.hasMatch(context.newUserInput)
      ? null
      : PasscodeError.notFourDigits;
}

/// The confirmation must equal the passcode entered on [ChoosePasscode],
/// which is looked up in the history of the flow.
class ConfirmPasscodeValidator extends UserInputValidator<String, bool> {
  const ConfirmPasscodeValidator();

  @override
  bool validate(ValidationContext<String, bool> context) {
    for (final step in context.flowState.history.reversed) {
      final choose = const ChoosePasscode().of(step);
      if (choose != null) return choose.userInput == context.newUserInput;
    }
    return false;
  }
}
