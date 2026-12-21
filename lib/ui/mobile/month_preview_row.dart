part of 'month_previews.dart';

class RigaAnteprimaMese {
  const RigaAnteprimaMese(this.titolo, this.emoji, this.todo, this.colore);

  final TextPainter titolo;
  final TextPainter? emoji;
  final bool todo;
  final Color colore;

  double get altezzaPillola => titolo.height + 3;
  double get altezza => altezzaPillola + 2;

  void dispose() {
    titolo.dispose();
    emoji?.dispose();
  }

  static RigaAnteprimaMese prepara(
    String titolo, {
    required String? emoji,
    required bool todo,
    required Color colore,
    required double larghezza,
    required TextStyle testo,
    required TextScaler scala,
    required int righe,
  }) {
    final em = scala.scale(testo.fontSize ?? 11);
    final simbolo = emoji?.trim() ?? '';
    final spazioTitolo = (larghezza - 10).clamp(0.0, double.infinity);
    final stileEmoji = testo.copyWith(fontSize: (testo.fontSize ?? 11) * .85);
    var icona = simbolo.isNotEmpty && spazioTitolo >= em * 3.4
        ? _paragrafo(simbolo, stileEmoji, scala, em * 1.3, 1, conEllissi: false)
        : null;
    if (icona != null) {
      final primaParola = titolo.trim().split(RegExp(r'\s+')).first;
      final verifica = _paragrafo(
        primaParola,
        testo,
        scala,
        spazioTitolo - icona.width - 2,
        1,
      );
      if (verifica.didExceedMaxLines) {
        icona.dispose();
        icona = null;
      }
      verifica.dispose();
    }
    return RigaAnteprimaMese(
      _paragrafo(
        titolo,
        testo,
        scala,
        double.infinity,
        1,
        conEllissi: false,
      ),
      icona,
      todo,
      colore,
    );
  }

  void dipingi(Canvas canvas, Offset inizio, double larghezza, Paint paint) {
    final pillRect = Rect.fromLTWH(
      inizio.dx,
      inizio.dy,
      larghezza,
      altezzaPillola,
    );
    final pillRRect = RRect.fromRectAndRadius(
      pillRect,
      const Radius.circular(4),
    );
    paint
      ..style = PaintingStyle.fill
      ..color = colore.withValues(alpha: 0.14);
    canvas.drawRRect(pillRRect, paint);

    canvas.save();
    canvas.clipRRect(pillRRect);

    final centro = Offset(inizio.dx + 2.8, inizio.dy + altezzaPillola / 2);
    paint.color = colore;
    if (todo) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15;
      canvas.drawCircle(centro, 1.9, paint);
      paint.style = PaintingStyle.fill;
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: centro, width: 2.2, height: 8.5),
          const Radius.circular(1.2),
        ),
        paint,
      );
    }

    final testoTop = inizio.dy + (altezzaPillola - titolo.height) / 2;
    titolo.paint(canvas, Offset(inizio.dx + 5.6, testoTop));
    if (emoji case final TextPainter simbolo) {
      simbolo.paint(
        canvas,
        Offset(
          inizio.dx + larghezza - simbolo.width - 1.5,
          inizio.dy + (altezzaPillola - simbolo.height) / 2,
        ),
      );
    }
    canvas.restore();
  }
}

const double bordoAnteprima = 1.5;

TextPainter _paragrafo(
  String testo,
  TextStyle stile,
  TextScaler scala,
  double larghezza,
  int righe, {
  bool conEllissi = true,
}) =>
    TextPainter(
      text: TextSpan(text: testo, style: stile),
      textDirection: TextDirection.ltr,
      textScaler: scala,
      maxLines: righe,
      ellipsis: conEllissi ? '…' : null,
    )..layout(maxWidth: larghezza.clamp(0, double.infinity));
