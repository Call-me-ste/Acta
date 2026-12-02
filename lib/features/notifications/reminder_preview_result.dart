class ReminderPreviewResult {
  const ReminderPreviewResult(this.expected, this.delivered);

  final DateTime expected;
  final DateTime? delivered;

  static ReminderPreviewResult? fromPlatform(Map<String, Object?>? status) {
    final expected = status?['previewExpected'];
    if (expected is! int || expected <= 0) return null;
    final delivered = status?['previewDelivered'];
    return ReminderPreviewResult(
      DateTime.fromMillisecondsSinceEpoch(expected),
      delivered is int && delivered >= expected
          ? DateTime.fromMillisecondsSinceEpoch(delivered)
          : null,
    );
  }

  Duration? get delay => delivered?.difference(expected);
}
