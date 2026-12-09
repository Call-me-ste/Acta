part of 'month_previews.dart';

class RigaAnteprimaMese {
  const RigaAnteprimaMese(this.titolo, this.emoji, this.todo, this.colore);

  final TextPainter titolo;
  final TextPainter? emoji;
  final bool todo;
  final Color colore;

  double get altezza => titolo.height + 4;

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
    final spazioTitolo = larghezza - 6;
    final stileEmoji = testo.copyWith(fontSize: (testo.fontSize ?? 11) * .85);
    var icona =
        simbolo.isNotEmpty && spazioTitolo >= em * (righe == 2 ? 2.7 : 3.2)
            ? _paragrafo(simbolo, stileEmoji, scala, em * 1.3, 1)
            : null;
    if (icona != null) {
      final primaParola = titolo.trim().split(RegExp(r'\s+')).first;
      final verifica = _paragrafo(
          primaParola, testo, scala, spazioTitolo - icona.width - 2, 1);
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
        spazioTitolo - (icona == null ? 0 : icona.width + 2),
        righe,
      ),
      icona,
      todo,
      colore,
    );
  }

  void dipingi(Canvas canvas, Offset inizio, double larghezza, Paint paint) {
    final centro = Offset(inizio.dx + 2.5, inizio.dy + titolo.height / 2);
    paint.color = colore;
    if (todo) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(centro, 2.2, paint);
      paint.style = PaintingStyle.fill;
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: centro, width: 2.5, height: 9),
          const Radius.circular(2),
        ),
        paint,
      );
    }
    titolo.paint(canvas, inizio.translate(6, 0));
    if (emoji case final TextPainter simbolo) {
      simbolo.paint(canvas, inizio.translate(larghezza - simbolo.width, 0));
    }
  }
}

const double bordoAnteprima = 2;

TextPainter _paragrafo(
  String testo,
  TextStyle stile,
  TextScaler scala,
  double larghezza,
  int righe,
) =>
    TextPainter(
      text: TextSpan(text: testo, style: stile),
      textDirection: TextDirection.ltr,
      textScaler: scala,
      maxLines: righe,
      ellipsis: '…',
    )..layout(maxWidth: larghezza.clamp(0, double.infinity));
