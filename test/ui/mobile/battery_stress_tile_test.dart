import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/ui/mobile/battery_stress_tile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('acta/qa-battery-stress');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  testWidgets('rifiuta la partenza in ricarica, poi avvia e conserva la prova',
      (tester) async {
    var plugged = true;
    var state = 'ready';
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'start':
          if (plugged) throw PlatformException(code: 'unplug');
          state = 'running';
        case 'stop':
          state = 'stopped';
      }
      return {'state': state, 'completed': 0, 'total': 12};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BatteryStressTile())),
    );
    await tester.pumpAndSettle();
    final title = find.text('Stress test batteria');
    final start = find.text('Avvia su batteria');

    await tester.tap(title);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Scollega il cavo USB e riprova.'), findsOneWidget);

    plugged = false;
    await tester.tap(title);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('In corso · 0 su 12 misure'), findsOneWidget);

    await tester.tap(find.byTooltip('Interrompi test'));
    await tester.pumpAndSettle();
    expect(find.text('Prova interrotta. Misure parziali salvate.'),
        findsOneWidget);
  });
}
