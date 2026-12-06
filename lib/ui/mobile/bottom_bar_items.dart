part of 'bottom_bar.dart';

/// Una voce normale: icona, etichetta, e tutta la cella è toccabile.
class _Voce extends StatelessWidget {
  const _Voce({
    required this.voce,
    required this.selezionata,
    required this.onTap,
  });

  final ({IconData icona, IconData iconaPiena, String etichetta}) voce;
  final bool selezionata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selezionata,
      label: voce.etichetta,
      child: InkWell(
        key: ValueKey('barra-${voce.etichetta}'),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            SizedBox(
              height: BottomBar.diametroPastiglia - BottomBar.rigonfiamento,
              child: Center(
                child: _IconaScheda(
                  icona: selezionata ? voce.iconaPiena : voce.icona,
                  selezionata: selezionata,
                  larghezza: 46,
                  altezza:
                      BottomBar.diametroPastiglia - BottomBar.rigonfiamento,
                  dimensioneIcona: AppSpacing.icon + 2,
                ),
              ),
            ),
            ExcludeSemantics(
              child: Text(
                voce.etichetta == 'Impostazioni' ? 'Opzioni' : voce.etichetta,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selezionata
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: selezionata ? FontWeight.w600 : null,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// L'etichetta sotto la pastiglia: sta sulla barra, non sulla collina, ed è
/// **toccabile** come la pastiglia — chi mira alla parola invece che al cerchio
/// deve ottenere la stessa cosa. La semantica però sta solo sulla pastiglia: una
/// destinazione, un annuncio.
class _EtichettaCentrale extends StatelessWidget {
  const _EtichettaCentrale({
    required this.testo,
    required this.selezionata,
    required this.onTap,
  });

  final String testo;
  final bool selezionata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ExcludeSemantics(
      child: InkWell(
        key: const ValueKey('barra-etichetta-centro'),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // Lo spazio che la pastiglia occupa **dentro** la barra: sotto di lei
            // ci va l'etichetta, e senza questo salirebbe dentro la collina.
            const SizedBox(
              height: BottomBar.diametroPastiglia - BottomBar.rigonfiamento,
            ),
            Text(
              testo,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selezionata
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                    fontWeight: selezionata ? FontWeight.w600 : null,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La collina del Calendario con lo stesso indicatore delle altre schede.
class _Pastiglia extends StatelessWidget {
  const _Pastiglia({
    required this.voce,
    required this.selezionata,
    required this.onTap,
  });

  final ({IconData icona, IconData iconaPiena, String etichetta}) voce;
  final bool selezionata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selezionata,
      label: voce.etichetta,
      child: InkWell(
        key: const ValueKey('barra-pastiglia'),
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: BottomBar.diametroPastiglia,
          height: BottomBar.diametroPastiglia,
          decoration: BoxDecoration(
            // Il colore **della barra**: è quello che fa la collina.
            color: scheme.surfaceContainerLow,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: _IconaScheda(
            icona: selezionata ? voce.iconaPiena : voce.icona,
            selezionata: selezionata,
            larghezza: BottomBar.diametroPastiglia - 8,
            altezza: BottomBar.diametroPastiglia - 8,
            dimensioneIcona: AppSpacing.icon + 10,
          ),
        ),
      ),
    );
  }
}

class _IconaScheda extends StatelessWidget {
  const _IconaScheda({
    required this.icona,
    required this.selezionata,
    required this.larghezza,
    required this.altezza,
    required this.dimensioneIcona,
  });

  final IconData icona;
  final bool selezionata;
  final double larghezza;
  final double altezza;
  final double dimensioneIcona;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selezionata ? scheme.primaryFixed : Colors.transparent,
        borderRadius: BorderRadius.circular(altezza / 2),
      ),
      child: SizedBox(
        width: larghezza,
        height: altezza,
        child: Icon(
          icona,
          size: dimensioneIcona,
          color: selezionata ? scheme.onPrimaryFixed : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
