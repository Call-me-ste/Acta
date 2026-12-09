/// Variante del colore di accento, scelto su questo dispositivo.
enum TonoTema {
  naturale('Naturale', 'Colore originale'),
  pastello('Pastello', 'Colore più chiaro e morbido'),
  vivace('Vivace', 'Colore più saturo'),
  sobrio('Sobrio', 'Colore più pieno e meno saturo');

  const TonoTema(this.etichetta, this.descrizione);

  final String etichetta;
  final String descrizione;

  /// Il nome salvato torna enum; un valore sconosciuto (versione più nuova,
  /// preferenza rotta) ricade su [naturale] invece di bloccare l'avvio.
  static TonoTema daNome(String? raw) {
    for (final tono in values) {
      if (tono.name == raw) return tono;
    }
    return naturale;
  }
}

/// Come il tema si riflette nei colori di categorie e impegni.
enum AmbitoColori {
  soloTema,
  tonoEsteso;

  static AmbitoColori daNome(String? raw) =>
      raw == tonoEsteso.name || raw == 'tintaETonoEstesi'
          ? tonoEsteso
          : soloTema;
}
