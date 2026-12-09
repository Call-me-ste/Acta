import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planner/features/palette/domain/presets.dart';
import 'package:planner/features/palette/domain/tono.dart';
import 'package:planner/theme/color_resolver.dart';
import 'package:planner/theme/event_palette.dart';

/// I colori degli elementi sono **standard**: non cambiano col tema e restano
/// leggibili. Questa prova blocca le due cose insieme.
void main() {
  test('la palette standard ha 16 tinte distinte e valide', () {
    expect(EventPalette.length, 16);
    final visti = <int>{};
    for (final hex in EventPalette.colors) {
      final colore = ColorResolver.hexToColor(hex);
      expect(colore, isNotNull, reason: 'hex non valido: $hex');
      expect(visti.add(colore!.toARGB32()), isTrue,
          reason: 'tinta duplicata: $hex');
    }
  });

  test('il colore dell\'elemento non dipende dalla palette del tema', () {
    final a = presetColori.first;
    final b = presetColori.last;
    for (var i = 0; i < EventPalette.length; i++) {
      final daA = ColorResolver.elementColor(
        palette: a,
        brightness: Brightness.light,
        index: i,
      );
      final daB = ColorResolver.elementColor(
        palette: b,
        brightness: Brightness.light,
        index: i,
      );
      expect(daA, daB, reason: 'la palette ha cambiato il colore $i');
    }
  });

  test('le vecchie tinte delle categorie mantengono il proprio indice', () {
    expect(EventPalette.indexOf('#1e88e5'), 6);
    expect(EventPalette.indexOf('#5688bd'), 6);
    expect(EventPalette.indexOf(EventPalette.at(6)), 6);
    expect(EventPalette.indexOf('#000000'), -1);
  });

  test('il tono conserva la tinta salvata e gli ambiti mantengono il contrasto',
      () {
    const base = Color(0xFF3B82CD);
    final tema = presetColori.first.copyWith(
      tono: TonoTema.pastello,
      ambito: AmbitoColori.tonoEsteso,
    );
    final pastello = ColorResolver.styledElement(base, tema);
    expect(pastello, isNot(base));
    expect(HSLColor.fromColor(pastello).hue,
        closeTo(HSLColor.fromColor(base).hue, .5));
    expect(
      ColorResolver.styledElement(
          base, tema.copyWith(ambito: AmbitoColori.soloTema)),
      base,
    );
    for (final ambito in AmbitoColori.values) {
      for (final brightness in Brightness.values) {
        final colore = ColorResolver.elementColor(
          palette: tema.copyWith(ambito: ambito),
          brightness: brightness,
          customHex: '#3b82cd',
        );
        expect(
            ColorResolver.contrastRatio(colore, ColorResolver.onColor(colore)),
            greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('ogni tinta standard regge il testo scelto per contrasto', () {
    for (var i = 0; i < EventPalette.length; i++) {
      for (final brightness in Brightness.values) {
        final colore = ColorResolver.elementColor(
          brightness: brightness,
          index: i,
        );
        final rapporto = ColorResolver.contrastRatio(
          colore,
          ColorResolver.onColor(colore),
        );
        expect(
          rapporto,
          greaterThanOrEqualTo(4.5),
          reason: '${EventPalette.at(i)} ${brightness.name} -> $rapporto',
        );
      }
    }
  });
}
