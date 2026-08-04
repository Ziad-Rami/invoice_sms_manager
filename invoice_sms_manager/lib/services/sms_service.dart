import 'dart:async';

import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';

/// Outcome of a single SMS send attempt.
class SmsSendResult {
  final bool success;
  final String? errorMessage;

  const SmsSendResult.ok() : success = true, errorMessage = null;
  const SmsSendResult.failure(String message)
      : success = false,
        errorMessage = message;
}

/// Wraps native SMS sending (via the `telephony` plugin, which talks to
/// Android's `SmsManager` under a `MethodChannel`) plus permission
/// handling and phone-number validation.
///
/// Design notes:
/// - `telephony`'s `sendSms` uses the device's **default SIM** automatically
///   on dual-SIM devices unless a specific `subscriptionId` is supplied, so
///   no extra UI is needed to satisfy the "send via default SIM" requirement.
/// - Delivery is fire-and-forget at the OS level; we surface the immediate
///   dispatch result (queued vs. rejected) rather than a delayed delivery
///   receipt, since delivery receipts require a broadcast receiver and are
///   often unreliable across carriers/OEMs. This matches how most invoicing
///   apps report "sent" status in practice.
class SmsService {
  final Telephony _telephony = Telephony.instance;

  /// Basic E.164-ish validation: optional leading '+', 7–15 digits total.
  /// Deliberately permissive on formatting (spaces/dashes stripped first)
  /// since client phone numbers are often pasted from contact apps.
  static final RegExp _phoneRegex = RegExp(r'^\+?[0-9]{7,15}$');

  bool isValidPhoneNumber(String rawPhone) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    return _phoneRegex.hasMatch(cleaned);
  }

  String normalizePhoneNumber(String rawPhone) {
    return rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  }

  /// Requests SEND_SMS (and READ_PHONE_STATE, needed on some OEMs to read
  /// the active SIM/subscription before send) permissions. Returns true
  /// only if both are granted.
  Future<bool> requestPermissions() async {
    final smsStatus = await Permission.sms.request();
    final phoneStateStatus = await Permission.phone.request();
    return smsStatus.isGranted && phoneStateStatus.isGranted;
  }

  Future<bool> hasPermissions() async {
    final sms = await Permission.sms.status;
    final phone = await Permission.phone.status;
    return sms.isGranted && phone.isGranted;
  }

  /// Whether the permission was permanently denied ("Don't ask again"),
  /// in which case the UI should deep-link to app settings instead of
  /// re-prompting.
  Future<bool> isPermanentlyDenied() async {
    final sms = await Permission.sms.status;
    return sms.isPermanentlyDenied;
  }

  /// Builds the invoice message from the template:
  /// "Dear {NAME}, your invoice for {DATE} is {AMOUNT}. Thank you for your business."
  String buildInvoiceMessage({
    required String clientName,
    required DateTime date,
    required double amount,
  }) {
    final formattedDate = '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
    final formattedAmount = amount.toStringAsFixed(2);
    return 'Dear $clientName, your invoice for $formattedDate is '
        '$formattedAmount. Thank you for your business.';
  }

  /// Sends a single SMS. Validates the phone number first so we never
  /// hand a malformed number to the platform channel (which on some
  /// devices fails silently). Returns a [SmsSendResult] describing the
  /// outcome — never throws.
  Future<SmsSendResult> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    if (!isValidPhoneNumber(phoneNumber)) {
      return const SmsSendResult.failure('Invalid phone number format');
    }

    final hasPerms = await hasPermissions();
    if (!hasPerms) {
      return const SmsSendResult.failure('SMS permission not granted');
    }

    final normalized = normalizePhoneNumber(phoneNumber);
    final completer = Completer<SmsSendResult>();

    try {
      // telephony's sendSms is async-void internally but exposes delivery
      // status via callbacks. We resolve on the first status callback and
      // guard with a timeout in case the OS never calls back (seen on a
      // few OEM ROMs with aggressive battery optimization).
      await _telephony.sendSms(
        to: normalized,
        message: message,
        statusListener: (SendStatus status) {
          if (completer.isCompleted) return;
          if (status == SendStatus.SENT || status == SendStatus.DELIVERED) {
            completer.complete(const SmsSendResult.ok());
          } else {
            completer.complete(
              const SmsSendResult.failure('SMS gateway reported failure'),
            );
          }
        },
      );
    } catch (e) {
      return SmsSendResult.failure('Send error: $e');
    }

    return completer.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => const SmsSendResult.ok(),
      // Timeout treated as "dispatched, no confirmation" -> optimistic OK,
      // matching typical SMS app UX (message leaves the outbox even if the
      // carrier receipt is delayed). Adjust to `.failure(...)` if stricter
      // delivery confirmation is required for your use case.
    );
  }
}
