import 'package:flutter/services.dart';

/// Shared rules for the email and phone of staff accounts (supervisors and
/// traffic managers) created inside the app.
///
/// Email: small English letters and digits only (a dot is allowed between
/// them), then `@`, then a domain such as `berwah.app`. No spaces, `+`, `-`,
/// math signs or other symbols.
/// Phone: an Egyptian mobile number, 11 digits starting with 010, 011, 012 or
/// 015.
abstract final class AccountValidators {
  static final RegExp _email =
      RegExp(r'^[a-z0-9]+(\.[a-z0-9]+)*@[a-z0-9]+(\.[a-z0-9]+)*\.[a-z]{2,}$');
  static final RegExp _phone = RegExp(r'^01[0125][0-9]{8}$');

  static bool isValidEmail(String value) => _email.hasMatch(value.trim());
  static bool isValidPhone(String value) => _phone.hasMatch(value.trim());

  static String? emailError(String? value, {required bool arabic}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return arabic ? 'أدخل الإيميل' : 'Enter the email';
    if (!isValidEmail(v)) {
      return arabic
          ? 'الإيميل حروف إنجليزي سمول وأرقام بس (مثلًا name123@berwah.app)'
          : 'Use small letters and digits only (e.g. name123@berwah.app)';
    }
    return null;
  }

  static String? phoneError(String? value, {required bool arabic}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return arabic ? 'أدخل رقم التليفون' : 'Enter the phone number';
    if (!isValidPhone(v)) {
      return arabic
          ? 'الرقم لازم يكون 11 رقم ويبدأ بـ 010 أو 011 أو 012 أو 015'
          : 'Must be 11 digits starting with 010, 011, 012 or 015';
    }
    return null;
  }

  /// Turns capitals into small letters and drops every character that is not
  /// allowed in an email while typing.
  static final List<TextInputFormatter> emailFormatters = [
    const _LowerCaseFormatter(),
    FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9@.]')),
  ];

  /// Digits only, at most 11.
  static final List<TextInputFormatter> phoneFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(11),
  ];
}

class _LowerCaseFormatter extends TextInputFormatter {
  const _LowerCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toLowerCase());
}
