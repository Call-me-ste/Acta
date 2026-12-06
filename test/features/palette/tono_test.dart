import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/palette/domain/armonia.dart';
import 'package:planner/features/palette/domain/palette.dart';
import 'package:planner/features/palette/domain/presets.dart';
import 'package:planner/features/palette/domain/tono.dart';
import 'package:planner/features/palette/palette_controller.dart';
import 'package:planner/theme/app_theme.dart';
import 'package:planner/theme/color_resolver.dart';

void main() {
  test('daHsl riporta i primari al loro hex', () {
    expect(Armonia.daHsl(0, 1, 0.5), '#ff0000');
    expect(Armonia.daHsl(120, 1, 0.5), '#00ff00');
    expect(Armonia.daHsl(240, 1, 0.5), '#0000ff');
  });

  test('i quattro toni modificano solo i ruoli di accento', () {
    const mio = Palette(id: 'mio', name: 'Mio', seedHex: '#FF8AD7', colors: []);
    final palette = [mio, ...presetColori];
    for (final brightness in Brightness.values) {
      final base = AppTheme.schemeFor(mio, brightness);
      expect(base.primaryFixed, const Color(0xFFFF8AD7));
      for (final p in palette) {
        final accenti = <Color>{};
        for (final tono in TonoTema.values) {
          final presentazione = p.copyWith(tono: tono);
          final scheme = AppTheme.schemeFor(presentazione, brightness);
          expect(presentazione.toParams(), p.toParams());
          expect([
            scheme.surface,
            scheme.surfaceContainerLowest,
            scheme.surfaceContainerLow,
            scheme.surfaceContainer,
            scheme.surfaceContainerHigh,
            scheme.surfaceContainerHighest,
            scheme.onSurface,
            scheme.onSurfaceVariant,
            scheme.secondary,
            scheme.tertiary,
            scheme.error,
            scheme.outlineVariant,
            scheme.outline,
            scheme.primaryContainer,
          ], [
            base.surface,
            base.surfaceContainerLowest,
            base.surfaceContainerLow,
            base.surfaceContainer,
            base.surfaceContainerHigh,
            base.surfaceContainerHighest,
            base.onSurface,
            base.onSurfaceVariant,
            base.secondary,
            base.tertiary,
            base.error,
            base.outlineVariant,
            base.outline,
            base.primaryContainer,
          ]);
          accenti.add(scheme.primaryFixed);
        }
        expect(accenti, hasLength(TonoTema.values.length), reason: p.name);
      }
    }
  });

  test(
      'il turchese pastello si schiarisce, il vivace satura e il sobrio scurisce',
      () {
    const base = Color(0xFF66C5CC);
    final naturale = HSLColor.fromColor(base);
    HSLColor tono(TonoTema stile) =>
        HSLColor.fromColor(ColorResolver.accentFor(base, stile));

    expect(tono(TonoTema.pastello).lightness,
        greaterThan(naturale.lightness + .08));
    expect(tono(TonoTema.vivace).saturation,
        greaterThan(naturale.saturation + .15));
    expect(tono(TonoTema.sobrio).lightness, lessThan(naturale.lightness - .10));
    for (final stile in TonoTema.values) {
      expect(tono(stile).hue, closeTo(naturale.hue, 2));
    }
  });

  test('il tono è per-device: si salva e resolve lo applica', () async {
    final db = DatabaseService();
    await db.init(dbPath: ':memory:');
    addTearDown(db.close);

    final palettes = PaletteController(db)
      ..load()
      ..allineaPresets();
    final base = palettes.byId(defaultPaletteId)!;

    palettes.setTono(TonoTema.pastello);
    expect(palettes.tono, TonoTema.pastello);
    final risolta = palettes.resolve(defaultPaletteId);
    expect(risolta.tono, TonoTema.pastello);
    expect(risolta.seedHex, base.seedHex);
    expect(risolta.colors, base.colors);
    // La palette salvata resta quella di partenza: il tono è una lente.
    expect(palettes.byId(defaultPaletteId)!.seedHex, base.seedHex);

    final riletto = PaletteController(db)..load();
    expect(riletto.tono, TonoTema.pastello);
  });
}
