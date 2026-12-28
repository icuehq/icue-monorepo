/// Where an order stands according to the server.
enum PaymentOutcome {
  /// Money received.
  paid,

  /// Not paid yet; the same order can still be paid.
  open,

  /// The order is dead; a new one is needed.
  failed,

  /// Unknown or still processing: money may have been debited.
  pending;

  /// Paid or dead: asking the server again will not change it.
  bool get isSettled => this == paid || this == failed;

  static PaymentOutcome fromStatus(String? status) => switch (status
      ?.toUpperCase()) {
    'PAID' || 'SUCCESS' || 'COMPLETED' => paid,
    'ACTIVE' || 'INITIATED' || 'USER_DROPPED' || 'NOT_ATTEMPTED' => open,
    'FAILED' || 'EXPIRED' || 'TERMINATED' || 'CANCELLED' || 'VOID' => failed,
    _ => pending,
  };
}
