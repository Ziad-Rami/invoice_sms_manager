/// Shared form-field validators for `TextFormField.validator` callbacks.
/// Kept separate from [SmsService]'s phone regex so UI validation (which
/// needs a friendly error string) and send-time validation (which needs a
/// bool) can evolve independently, even though the underlying rule is the
/// same today.
class Validators {
  Validators._();

  static String? clientName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    if (value.trim().length < 2) {
      return 'Name is too short';
    }
    return null;
  }

  static String? phoneNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final cleaned = value.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    final regex = RegExp(r'^\+?[0-9]{7,15}$');
    if (!regex.hasMatch(cleaned)) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  /// Used inline on the Home screen's per-client amount field. Empty is
  /// allowed here (it just means "not ready to send yet") — the button's
  /// enabled state handles that, not a red error.
  static String? amountOptional(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return 'Invalid number';
    if (parsed <= 0) return 'Must be > 0';
    return null;
  }
}
