/// Delivery status of a single invoice SMS attempt.
///
/// Stored in SQLite as its raw string (see [name]) so the schema stays
/// human-readable and portable across exports (JSON/CSV backups).
enum InvoiceStatus {
  pending,
  sent,
  failed;

  static InvoiceStatus fromString(String value) {
    return InvoiceStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => InvoiceStatus.failed,
    );
  }
}

/// Represents one invoice-SMS record: a specific client, a specific day's
/// amount, and the delivery outcome. One row is created per client per
/// "Send Invoices" action.
class InvoiceLog {
  final int? id;
  final int clientId;
  final String clientName;
  final String phoneNumber;
  final double amount;
  final DateTime date;
  final InvoiceStatus status;
  final DateTime? sentAt;

  /// Free-text failure reason (e.g. "No SIM", "Permission denied").
  /// Null when [status] is not [InvoiceStatus.failed].
  final String? failureReason;

  const InvoiceLog({
    this.id,
    required this.clientId,
    required this.clientName,
    required this.phoneNumber,
    required this.amount,
    required this.date,
    required this.status,
    this.sentAt,
    this.failureReason,
  });

  factory InvoiceLog.fromMap(Map<String, Object?> map) {
    return InvoiceLog(
      id: map['id'] as int?,
      clientId: map['client_id'] as int,
      clientName: map['client_name'] as String,
      phoneNumber: map['phone_number'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: DateTime.parse(map['date'] as String),
      status: InvoiceStatus.fromString(map['status'] as String),
      sentAt:
          map['sent_at'] != null ? DateTime.parse(map['sent_at'] as String) : null,
      failureReason: map['failure_reason'] as String?,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) {
    final map = <String, Object?>{
      'client_id': clientId,
      'client_name': clientName,
      'phone_number': phoneNumber,
      'amount': amount,
      'date': date.toIso8601String(),
      'status': status.name,
      'sent_at': sentAt?.toIso8601String(),
      'failure_reason': failureReason,
    };
    if (includeId && id != null) {
      map['id'] = id;
    }
    return map;
  }

  InvoiceLog copyWith({
    int? id,
    int? clientId,
    String? clientName,
    String? phoneNumber,
    double? amount,
    DateTime? date,
    InvoiceStatus? status,
    DateTime? sentAt,
    String? failureReason,
    bool clearFailureReason = false,
  }) {
    return InvoiceLog(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      status: status ?? this.status,
      sentAt: sentAt ?? this.sentAt,
      failureReason:
          clearFailureReason ? null : (failureReason ?? this.failureReason),
    );
  }
}
