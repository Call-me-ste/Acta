import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';

part 'bottom_bar_items.dart';

typedef VoceBarra = ({
  IconData icona,
  IconData iconaPiena,
  String etichetta,
  String semantica,
});

/// La barra di navigazione in basso: 3 slot configurabili, **Calendario** al
/// centro con semicerchio rialzato, e **Altro** a destra come hub per
/// impostazioni e moduli futuri.
class BottomBar extends StatelessWidget {
  const BottomBar({
    super.key,
    required this.index,
    required this.onSelected,
    this.slots = NavigationAndMonthSettings.defaultBarSlots,
  });

  /// La scheda che si sta guardando (0..4).
  final int index;

  final ValueChanged<int> onSelected;

  /// I 3 slot personalizzabili (posizioni 0, 1 e 3 della barra).
  final List<SchedaBarra> slots;

  static const VoceBarra _calendario = (
    icona: Icons.calendar_today_outlined,
    iconaPiena: Icons.calendar_today,
    etichetta: 'Calendario',
    semantica: 'Calendario',
  );

  static const VoceBarra _altro = (
    icona: Icons.grid_view_outlined,
    iconaPiena: Icons.grid_view_rounded,
    etichetta: 'Altro',
    semantica: 'Altro',
  );

  static VoceBarra voceDi(SchedaBarra scheda) => switch (scheda) {
        SchedaBarra.todo => (
            icona: Icons.checklist_outlined,
            iconaPiena: Icons.checklist,
            etichetta: 'To do',
            semantica: 'To do',
          ),
        SchedaBarra.agenda => (
            icona: Icons.view_agenda_outlined,
            iconaPiena: Icons.view_agenda,
            etichetta: 'Agenda',
            semantica: 'Agenda',
          ),
        SchedaBarra.note => (
            icona: Icons.note_alt_outlined,
            iconaPiena: Icons.note_alt,
            etichetta: 'Note',
            semantica: 'Note',
          ),
        SchedaBarra.impostazioni => (
            icona: Icons.settings_outlined,
            iconaPiena: Icons.settings,
            etichetta: 'Opzioni',
            semantica: 'Impostazioni',
          ),
      };

  static List<VoceBarra> vociPer(List<SchedaBarra> slots) {
    final s = slots.length >= 3
        ? slots
        : NavigationAndMonthSettings.defaultBarSlots;
    return [
      voceDi(s[0]),
      voceDi(s[1]),
      _calendario,
      voceDi(s[2]),
      _altro,
    ];
  }

  /// Le cinque voci di default (mantenute per compatibilità con i test).
  static final List<VoceBarra> voci =
      vociPer(NavigationAndMonthSettings.defaultBarSlots);

  /// La scheda con la pastiglia: il Calendario, in mezzo alle cinque.
  static const int centrale = 2;

  /// Altezza compatta della superficie barra sopra l'inset di sistema.
  static const double altezzaBarra = 58;

  /// Quanto la pastiglia esce sopra il bordo della barra.
  static const double rigonfiamento = 26;

  static const double diametroPastiglia = 54;

  static double _labelHeight(BuildContext context) {
    final stile = Theme.of(context).textTheme.labelSmall!;
    return MediaQuery.textScalerOf(context).scale(stile.fontSize ?? 11) *
        (stile.height ?? 1.2);
  }

  /// La barra cresce quanto basta per 1 riga di etichetta + pastiglia, senza
  /// lasciare fasce vuote inutili in fondo.
  static double altezzaBarraDi(BuildContext context) => math.max(
        altezzaBarra,
        diametroPastiglia -
            rigonfiamento +
            _labelHeight(context) +
            AppSpacing.s,
      );

  /// L'altezza totale della barra, pastiglia e inset di sistema compresi.
  static double altezza(BuildContext context) =>
      rigonfiamento +
      altezzaBarraDi(context) +
      MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vociCorrenti = vociPer(slots);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SizedBox(
      height: altezza(context),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: rigonfiamento,
            bottom: 0,
            child: ColoredBox(color: scheme.surfaceContainerLow),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: rigonfiamento,
            bottom: bottomInset,
            child: Row(
              children: [
                for (var indice = 0; indice < vociCorrenti.length; indice++)
                  Expanded(
                    child: indice == centrale
                        ? _EtichettaCentrale(
                            testo: vociCorrenti[indice].etichetta,
                            selezionata: indice == index,
                            onTap: () => onSelected(indice),
                          )
                        : _Voce(
                            voce: vociCorrenti[indice],
                            selezionata: indice == index,
                            onTap: () => onSelected(indice),
                          ),
                  ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _Pastiglia(
                voce: vociCorrenti[centrale],
                selezionata: index == centrale,
                onTap: () => onSelected(centrale),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
