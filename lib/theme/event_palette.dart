/// I colori **standard** degli elementi: eventi, todo, categorie.
///
/// Non derivano dalla palette del tema. La palette governa superfici, testo e
/// accento; il colore di un evento è un'identità e deve restare lo stesso quando
/// si cambia tema. Sono tinte Material/One UI riadattate, non asset Samsung.
class EventPalette {
  const EventPalette._();

  static const List<String> colors = [
    '#F5788E', // rosso
    '#F89C74', // arancio
    '#F6CF71', // giallo
    '#87C55F', // verde
    '#8BE0A4', // verde acqua
    '#66C5CC', // ciano
    '#9EB9F3', // blu
    '#888CE2', // indaco
    '#DCB0F2', // viola
    '#E582C7', // magenta
    '#FE88B1', // rosa
    '#D3B484', // marrone
    '#B3B3B3', // grigio
    '#70CCC0', // teal
    '#F7AB91', // corallo
    '#B497E7', // pervinca
  ];

  // Le categorie esistenti conservano l'hex; i To do conservano l'indice.
  static const _legacy = [
    '#E53935',
    '#FB8C00',
    '#FDD835',
    '#7CB342',
    '#00897B',
    '#00ACC1',
    '#1E88E5',
    '#3949AB',
    '#8E24AA',
    '#D81B60',
    '#EC407A',
    '#6D4C41',
    '#546E7A',
    '#26A69A',
    '#FF7043',
    '#5C6BC0',
  ];

  static const _previous = [
    '#C45A58', // rosso
    '#C68143', // arancio
    '#D0B354', // giallo
    '#829F59', // verde
    '#488878', // verde acqua
    '#589DAA', // ciano
    '#5688BD', // blu
    '#505E96', // indaco
    '#8E5C9E', // viola
    '#AB5076', // magenta
    '#C9748D', // rosa
    '#795C51', // marrone
    '#647681', // grigio
    '#62A498', // teal
    '#CB7962', // corallo
    '#747FB2', // pervinca
  ];

  static int get length => colors.length;

  /// Il colore per indice, in modo ciclico: un indice vecchio non sparisce.
  static String at(int index) {
    final safe = ((index % colors.length) + colors.length) % colors.length;
    return colors[safe];
  }

  static int indexOf(String hex) {
    final normalized = hex.toUpperCase();
    final index = colors.indexOf(normalized);
    if (index >= 0) return index;
    final previous = _previous.indexOf(normalized);
    return previous >= 0 ? previous : _legacy.indexOf(normalized);
  }
}
