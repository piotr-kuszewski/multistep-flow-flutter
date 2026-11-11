import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

/// The family of step types hosted by [TestFlow].
typedef Family = TestStep<Object?, Object?, Object?>;

/// The scope type of actions performed on a [TestFlow].
typedef Scope = ActionScope<Family>;

sealed class TestStep<P, I, V> extends StepType<P, I, V> {
  const TestStep();
}

final class First extends TestStep<void, void, void> {
  const First();
}

final class Second extends TestStep<void, void, void> {
  const Second();
}

final class Third extends TestStep<String, int, void> {
  const Third();
}

final class Fourth extends TestStep<void, void, void> {
  const Fourth();
}

final class Fifth extends TestStep<String, TextInput, void> {
  const Fifth();
}

final class Sixth extends TestStep<String, TextInput, void> {
  const Sixth();
}

final class Seventh extends TestStep<void, double, bool> {
  const Seventh();
}

final class Eighth extends TestStep<void, int, bool> {
  const Eighth();
}

/// A step whose user input is validated by [EqualsValid].
final class ToValidate extends TestStep<void, String, bool> {
  const ToValidate();
}

/// A step with a structured user input.
final class Profile extends TestStep<void, TextInput, bool> {
  const Profile();
}

/// A step with a structured input validated field by field.
final class FormStep extends TestStep<void, FormData, FormErrors> {
  const FormStep();
}

/// A step type of a different family than [TestStep].
sealed class ForeignStep<P, I, V> extends StepType<P, I, V> {
  const ForeignStep();
}

final class Foreign extends ForeignStep<void, void, void> {
  const Foreign();
}

final class TextInput {
  const TextInput(this.text);

  final String text;

  TextInput copyWith({String? text}) => TextInput(text ?? this.text);

  @override
  bool operator ==(Object other) => other is TextInput && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'TextInput($text)';
}

final class FormData {
  const FormData({this.zip = '', this.city = ''});

  final String zip;
  final String city;

  FormData copyWith({String? zip, String? city}) =>
      FormData(zip: zip ?? this.zip, city: city ?? this.city);

  @override
  bool operator ==(Object other) =>
      other is FormData && other.zip == zip && other.city == city;

  @override
  int get hashCode => Object.hash(zip, city);

  @override
  String toString() => 'FormData($zip, $city)';
}

final class FormErrors {
  const FormErrors({this.zip, this.city});

  final String? zip;
  final String? city;

  @override
  bool operator ==(Object other) =>
      other is FormErrors && other.zip == zip && other.city == city;

  @override
  int get hashCode => Object.hash(zip, city);

  @override
  String toString() => 'FormErrors($zip, $city)';
}

/// Validates the zip code (five characters) and the city (not empty) and
/// records which values were validated.
class FormValidator extends CompositeUserInputValidator<FormData, FormErrors> {
  FormValidator() {
    addField<String, String?>(
      value: (input) => input.zip,
      validate: (zip) {
        zipCalls.add(zip);
        return zip.length == 5 ? null : 'Invalid ZIP';
      },
      merge: (result, error) => FormErrors(zip: error, city: result.city),
    );
    addField<String, String?>(
      value: (input) => input.city,
      validate: (city) {
        cityCalls.add(city);
        return city.isEmpty ? 'City required' : null;
      },
      merge: (result, error) => FormErrors(zip: result.zip, city: error),
    );
  }

  final List<String> zipCalls = [];
  final List<String> cityCalls = [];
}

class TestFlow extends MultiStepFlow<Family> {
  TestFlow({super.historyEnabled = true});
}

class ForeignFlow
    extends MultiStepFlow<ForeignStep<Object?, Object?, Object?>> {
  ForeignFlow() : super(historyEnabled: false);
}

const validInput = 'some correct input';
const invalidInput = 'some incorrect input';

/// Valid when the user input equals [validInput].
class EqualsValid extends UserInputValidator<String, bool> {
  const EqualsValid();

  @override
  bool validate(ValidationContext<String, bool> context) =>
      context.newUserInput == validInput;
}

/// A [ToValidate] step with the [EqualsValid] validator.
Step<void, String, bool> toValidate(String input, {bool result = false}) =>
    const ToValidate()(
      userInput: input,
      validationResult: result,
      validator: const EqualsValid(),
    );

/// Matches an [ActionCompleted] carrying [step].
Matcher completedWith(Object? step) =>
    isA<ActionCompleted>().having((r) => r.step, 'step', step);

/// Matches an [ActionRejected] with [reason].
Matcher rejectedWith(RejectionReason reason) =>
    isA<ActionRejected>().having((r) => r.reason, 'reason', reason);

/// Performs [body] as an action, expects that the action ran to its end and
/// returns what [body] threw, if anything. Lets a test assert on exceptions
/// thrown by `ActionScope` operations, which `perform` would otherwise wrap.
Future<Object?> thrownInAction<T extends AnyStepType>(
  MultiStepFlow<T> flow,
  FutureOr<void> Function(ActionScope<T> scope) body,
) async {
  Object? thrown;
  final result = await flow.run((scope) async {
    try {
      await body(scope);
    } catch (error) {
      thrown = error;
    }
  });
  expect(result, isA<ActionCompleted>());
  return thrown;
}

/// Performs [body] as an action and expects that it completed.
Future<void> inAction(
  TestFlow flow,
  FutureOr<void> Function(Scope scope) body,
) async {
  final result = await flow.run((scope) async => body(scope));
  expect(result, isA<ActionCompleted>());
}
