import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/notifications/reminder_preview_result.dart';

void main() {
  const expected = 1796209777000;

  test('misura il tempo di pubblicazione osservato sul telefono', () {
    final result = ReminderPreviewResult.fromPlatform({
      'previewExpected': expected,
      'previewDelivered': expected + 23,
    });
    expect(result?.expected.millisecondsSinceEpoch, expected);
    expect(result?.delay, const Duration(milliseconds: 23));
  });

  test('un avviso precedente non certifica la consegna della prova nuova', () {
    for (final delivered in [null, 0, expected - 1]) {
      final result = ReminderPreviewResult.fromPlatform({
        'previewExpected': expected,
        'previewDelivered': delivered,
      });
      expect(result?.delivered, isNull);
    }
    expect(ReminderPreviewResult.fromPlatform(const {}), isNull);
  });
}
