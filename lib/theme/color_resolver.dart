import 'package:flutter/material.dart';

import '../features/palette/domain/palette.dart';
import '../features/palette/domain/tono.dart';
import 'event_palette.dart';

/// Risolve l'accento e i colori degli elementi su una base neutra.
class ColorResolver {
  const ColorResolver._();

  static final _chiaro = _base(Brightness.light);
  static final _scuro = _base(Brightness.dark);

  static ColorScheme _base(Brightness brightness) {
    final chiaro = brightness == Brightness.light;
    return ColorScheme.fromSeed(
      seedColor: const Color(0xFF666666),
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      brightness: brightness,
    ).copyWith(
      surface: Color(chiaro ? 0xFFF6F6F6 : 0xFF161616),
      surfaceContainerLowest: Color(chiaro ? 0xFFFFFFFF : 0xFF101010),
      surfaceContainerLow: Color(chiaro ? 0xFFFCFCFC : 0xFF1E1E1E),
      surfaceContainer: Color(chiaro ? 0xFFF0F0F0 : 0xFF252525),
      surfaceContainerHigh: Color(chiaro ? 0xFFE9E9E9 : 0xFF2C2C2C),
      surfaceContainerHighest: Color(chiaro ? 0xFFE3E3E3 : 0xFF353535),
      outlineVariant: Color(chiaro ? 0xFFCCCCCC : 0xFF484848),
      surfaceTint: Colors.transparent,
    );
  }

  static ColorScheme schemeFor({
    required Palette palette,
    required Brightness brightness,
  }) {
    final chiaro = brightness == Brightness.light;
    final scheme = _conColoriSemplici(chiaro ? _chiaro : _scuro, palette);
    final scelto = hexToColor(palette.seedHex) ?? _fallback;
    final campione = accentFor(scelto, palette.tono);
    // Primary si usa anche come testo o icona sulle superfici. Il campione
    // del tono resta disponibile per riempimenti, con un proprio on-color.
    final primario = indicatorOn(
      campione,
      scheme.surfaceContainerHighest,
      ratio: 4.5,
    );
    final contenitore = scheme.surfaceContainerHigh;

    return scheme.copyWith(
      primary: primario,
      onPrimary: onColor(primario),
      primaryFixed: campione,
      onPrimaryFixed: onColor(campione),
      primaryContainer: contenitore,
      onPrimaryContainer: textOn(primario, contenitore),
    );
  }

  /// Il campione dell'accento è identico in chiaro e scuro. I preset fissano il
  /// campione Naturale, le altre varianti conservano la tinta.
  static Color accentFor(Color base, TonoTema tono) {
    final opaque = base.withValues(alpha: 1);
    if (tono == TonoTema.naturale) return opaque;
    final hsl = HSLColor.fromColor(opaque);
    final s = hsl.saturation;
    final l = hsl.lightness;
    final (saturazione, luce) = switch (tono) {
      TonoTema.naturale => (s, l),
      TonoTema.pastello => (s * .82, l + (1 - l) * .38),
      TonoTema.vivace => (
          s < .03 ? s : s + (1 - s) * .55,
          l + (.54 - l) * .55,
        ),
      TonoTema.sobrio => (s * .76, l + (.43 - l) * .66),
    };
    return hsl.withSaturation(saturazione).withLightness(luce).toColor();
  }

  /// Conserva gli override espliciti dei temi personalizzati storici.
  static ColorScheme _conColoriSemplici(ColorScheme scheme, Palette palette) {
    Color? del(String ruolo) => hexToColor(palette.simpleColors[ruolo]);

    final fondo = del('surface');
    final superfici = del('surfaceContainer');
    final testo = del('onSurface');
    if (fondo == null && superfici == null && testo == null) return scheme;

    return scheme.copyWith(
      surface: fondo,
      surfaceContainerHighest: superfici,
      surfaceContainer: superfici,
      onSurface: testo,
    );
  }

  /// Il colore di un elemento: l'hex libero vince sull'indice **standard**.
  ///
  static Color elementColor({
    Palette? palette,
    required Brightness brightness,
    int index = 0,
    String? customHex,
  }) {
    final base = hexToColor(customHex) ??
        hexToColor(EventPalette.at(index)) ??
        _fallback;
    final colore = styledElement(base, palette);
    return brightness == Brightness.dark ? darkVariant(colore) : colore;
  }

  /// Applica il tono alla tinta salvata quando l'utente estende il tono.
  static Color styledElement(Color base, Palette? palette) {
    if (palette == null ||
        palette.ambito == AmbitoColori.soloTema ||
        palette.tono == TonoTema.naturale) {
      return base;
    }
    return accentFor(base, palette.tono).withValues(alpha: base.a);
  }

  /// La variante scura di una tinta: stessa tonalità e saturazione, luminosità
  /// portata ad almeno 0.70. È la soglia sotto la quale un colore "sparisce"
  /// sulle superfici scure di Material 3.
  static Color darkVariant(Color base) {
    final hsl = HSLColor.fromColor(base);
    if (hsl.lightness >= 0.70) return base;
    return hsl.withLightness(0.70).toColor();
  }

  /// Testo e icone sopra [background]: fra bianco e nero si sceglie quello che
  /// contrasta di più — con questa regola il rapporto peggiore possibile è
  /// 4.58:1, sopra la soglia AA di 4.5:1.
  static Color onColor(Color background) {
    return contrastRatio(background, Colors.white) >=
            contrastRatio(background, Colors.black)
        ? Colors.white
        : Colors.black;
  }

  /// Colore di un indicatore sulla superficie effettiva. Mantiene il
  /// campione se è leggibile, altrimenti lo avvicina al polo di contrasto.
  static Color indicatorOn(Color color, Color surface, {double ratio = 3}) {
    final visible = Color.alphaBlend(color, surface);
    if (contrastRatio(visible, surface) >= ratio) return visible;

    final target = onColor(surface);
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 10; i++) {
      final middle = (low + high) / 2;
      if (contrastRatio(Color.lerp(visible, target, middle)!, surface) >=
          ratio) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return Color.lerp(visible, target, high)!;
  }

  /// Colore di testo del tema, con un ripiego se una superficie personalizzata
  /// rende insufficiente il contrasto.
  static Color textOn(Color text, Color surface) =>
      contrastRatio(text, surface) >= 4.5 ? text : onColor(surface);

  /// Rapporto di contrasto WCAG 2.1 (1:1 … 21:1).
  static double contrastRatio(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    final lighter = first > second ? first : second;
    final darker = first > second ? second : first;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// `#rgb`, `#rrggbb` o `#aarrggbb`, con o senza cancelletto. `null` se non è
  /// un colore valido: il campo hex è libero, quindi l'input non è fidato.
  static Color? hexToColor(String? value) {
    if (value == null) return null;
    var text = value.trim();
    if (text.startsWith('#')) text = text.substring(1);
    if (text.isEmpty || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(text)) return null;

    // Tre forme in ingresso, **una** in uscita: aarrggbb. Il caso a 3 cifre
    // raddoppia le cifre e aggiunge l'alpha; senza questo passaggio `#f0a`
    // veniva letto come 0x00ff00aa, cioè quasi trasparente (bug trovato dal
    // test, non a occhio).
    final argb = switch (text.length) {
      3 => 'ff${text[0]}${text[0]}${text[1]}${text[1]}${text[2]}${text[2]}',
      6 => 'ff$text',
      8 => text,
      _ => null,
    };
    if (argb == null) return null;

    final parsed = int.tryParse(argb, radix: 16);
    return parsed == null ? null : Color(parsed);
  }

  /// Il contrario di [hexToColor], per mostrare il colore scelto nel campo.
  static String colorToHex(Color color) {
    final value = color.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0')}';
  }

  static const Color _fallback = Color(0xFF3F51B5);
}
