import 'package:equatable/equatable.dart';

/// A card the user can choose from.
final class CardOffer extends Equatable {
  const CardOffer({
    required this.id,
    required this.name,
    required this.description,
    required this.creditLimit,
    required this.monthlyFee,
  });

  final String id;
  final String name;
  final String description;
  final int creditLimit;
  final int monthlyFee;

  @override
  List<Object?> get props => [id, name, description, creditLimit, monthlyFee];
}

/// What the user types on the personal data step.
final class PersonalDataInput extends Equatable {
  const PersonalDataInput({this.fullName = '', this.monthlyIncome = 0});

  static const PersonalDataInput empty = PersonalDataInput();

  final String fullName;
  final int monthlyIncome;

  PersonalDataInput copyWith({String? fullName, int? monthlyIncome}) =>
      PersonalDataInput(
        fullName: fullName ?? this.fullName,
        monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      );

  @override
  List<Object?> get props => [fullName, monthlyIncome];
}

/// Per field messages for [PersonalDataInput]. A `null` field is valid.
///
/// They come from the local validator (instant feedback) or from the backend.
final class PersonalDataErrors extends Equatable {
  const PersonalDataErrors({this.fullName, this.monthlyIncome});

  static const PersonalDataErrors none = PersonalDataErrors();

  final String? fullName;
  final String? monthlyIncome;

  bool get isEmpty => fullName == null && monthlyIncome == null;

  PersonalDataErrors withFullName(String? message) =>
      PersonalDataErrors(fullName: message, monthlyIncome: monthlyIncome);

  PersonalDataErrors withMonthlyIncome(String? message) =>
      PersonalDataErrors(fullName: fullName, monthlyIncome: message);

  @override
  List<Object?> get props => [fullName, monthlyIncome];
}

/// What the user types on the employment step (premium card only).
final class EmploymentInput extends Equatable {
  const EmploymentInput({this.employer = '', this.yearsEmployed = 0});

  static const EmploymentInput empty = EmploymentInput();

  final String employer;
  final int yearsEmployed;

  EmploymentInput copyWith({String? employer, int? yearsEmployed}) =>
      EmploymentInput(
        employer: employer ?? this.employer,
        yearsEmployed: yearsEmployed ?? this.yearsEmployed,
      );

  @override
  List<Object?> get props => [employer, yearsEmployed];
}

/// The conditions the user is asked to accept.
final class TermsSummary extends Equatable {
  const TermsSummary({
    required this.cardName,
    required this.creditLimit,
    required this.monthlyFee,
  });

  final String cardName;
  final int creditLimit;
  final int monthlyFee;

  @override
  List<Object?> get props => [cardName, creditLimit, monthlyFee];
}

/// The final answer of the bank.
final class CardDecision extends Equatable {
  const CardDecision({required this.approved, this.creditLimit, this.reason});

  final bool approved;
  final int? creditLimit;
  final String? reason;

  @override
  List<Object?> get props => [approved, creditLimit, reason];
}
