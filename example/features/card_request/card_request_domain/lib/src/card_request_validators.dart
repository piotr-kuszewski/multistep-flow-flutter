import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'card_request_models.dart';

/// Local rules for the personal data form. They are deliberately looser than
/// the backend's: an income of zero passes here and is rejected by the
/// backend, which shows how server side errors reach the same screen.
abstract final class PersonalDataRules {
  static String? fullNameError(String fullName) =>
      fullName.trim().length >= 2 ? null : 'Enter your full name';

  static String? monthlyIncomeError(int monthlyIncome) =>
      monthlyIncome >= 0 ? null : 'Income cannot be negative';

  static PersonalDataErrors check(PersonalDataInput input) =>
      PersonalDataErrors(
        fullName: fullNameError(input.fullName),
        monthlyIncome: monthlyIncomeError(input.monthlyIncome),
      );
}

/// Validates only the fields that changed and keeps messages the backend
/// reported for the others.
class PersonalDataValidator
    extends CompositeUserInputValidator<PersonalDataInput, PersonalDataErrors> {
  PersonalDataValidator() {
    addField<String, String?>(
      value: (input) => input.fullName,
      validate: PersonalDataRules.fullNameError,
      merge: (result, message) => result.withFullName(message),
    );
    addField<int, String?>(
      value: (input) => input.monthlyIncome,
      validate: PersonalDataRules.monthlyIncomeError,
      merge: (result, message) => result.withMonthlyIncome(message),
    );
  }
}

abstract final class EmploymentRules {
  static String? employerError(EmploymentInput input) =>
      input.employer.trim().isEmpty ? 'Enter your employer' : null;
}

class EmploymentValidator extends UserInputValidator<EmploymentInput, String?> {
  const EmploymentValidator();

  @override
  String? validate(ValidationContext<EmploymentInput, String?> context) =>
      EmploymentRules.employerError(context.newUserInput);
}
