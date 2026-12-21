import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/settings_icon.dart';
import '../shared/settings_section.dart';
import 'agenda_page.dart';
import 'notes_page.dart';
import 'settings_extras.dart';
import 'settings_page.dart';
import 'todo_page.dart';

/// Hub «Altro»: raccoglie le sezioni non fissate nella barra inferiore,
/// le impostazioni e lo spazio per i moduli futuri (Turni, Condivisione).
class AltroPage extends StatelessWidget {
  const AltroPage({super.key});

  @override
  Widget build(BuildContext context) {
    final slots = context.select<AppSettingsController, List<SchedaBarra>>(
      (s) => s.barSlots,
    );
    final nascoste = [
      for (final scheda in SchedaBarra.values)
        if (!slots.contains(scheda)) scheda,
    ];
    final mostraImpostazioni = !nascoste.contains(SchedaBarra.impostazioni);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Altro'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.l,
          AppSpacing.s,
          AppSpacing.l,
          AppSpacing.xl,
        ),
        children: [
          SettingsSection(
            title: 'Sezioni',
            children: [
              for (final scheda in nascoste) _VoceModulo(scheda: scheda),
              if (mostraImpostazioni)
                const _VoceModulo(scheda: SchedaBarra.impostazioni),
            ],
          ),
          const SettingsSection(
            title: 'Espansioni in arrivo',
            children: [
              _VoceInArrivo(
                icona: Icons.schedule_outlined,
                titolo: 'Turni',
                sottotitolo: 'Gestione cicli e turni nel calendario',
              ),
              _VoceInArrivo(
                icona: Icons.group_outlined,
                titolo: 'Calendari condivisi',
                sottotitolo: 'Condivisione con altri dispositivi Acta',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoceModulo extends StatelessWidget {
  const _VoceModulo({required this.scheda});

  final SchedaBarra scheda;

  @override
  Widget build(BuildContext context) {
    final info = _infoDi(scheda);
    return ListTile(
      key: ValueKey('altro-${scheda.name}'),
      contentPadding: EdgeInsets.zero,
      leading: SettingsIcon(info.icona, info.tono),
      title: Text(info.titolo),
      subtitle: Text(info.sottotitolo),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => apriPagina(context, _paginaDi(scheda)),
    );
  }

  static ({
    IconData icona,
    SettingsIconTone tono,
    String titolo,
    String sottotitolo,
  }) _infoDi(SchedaBarra scheda) => switch (scheda) {
        SchedaBarra.todo => (
            icona: Icons.checklist_outlined,
            tono: SettingsIconTone.organizzazione,
            titolo: 'To do',
            sottotitolo: 'Attività, scadenze e priorità',
          ),
        SchedaBarra.agenda => (
            icona: Icons.view_agenda_outlined,
            tono: SettingsIconTone.aspetto,
            titolo: 'Agenda',
            sottotitolo: 'Elenco cronologico e ricerca',
          ),
        SchedaBarra.note => (
            icona: Icons.note_alt_outlined,
            tono: SettingsIconTone.dati,
            titolo: 'Note e documenti',
            sottotitolo: 'Appunti, allegati e scansioni PDF',
          ),
        SchedaBarra.impostazioni => (
            icona: Icons.settings_outlined,
            tono: SettingsIconTone.app,
            titolo: 'Impostazioni',
            sottotitolo: 'Tema, barra, notifiche e backup',
          ),
      };

  static Widget _paginaDi(SchedaBarra scheda) => switch (scheda) {
        SchedaBarra.todo => const _PaginaConIndietro(
            titolo: 'To do',
            child: TodoPage(),
          ),
        SchedaBarra.agenda => const _PaginaConIndietro(
            titolo: 'Agenda',
            child: AgendaPage(),
          ),
        SchedaBarra.note => const _PaginaConIndietro(
            titolo: 'Note',
            child: NotesPage(),
          ),
        SchedaBarra.impostazioni => const SettingsPage(conIndietro: true),
      };
}

class _PaginaConIndietro extends StatelessWidget {
  const _PaginaConIndietro({required this.titolo, required this.child});

  final String titolo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(titolo), elevation: 0),
      body: child,
    );
  }
}

class _VoceInArrivo extends StatelessWidget {
  const _VoceInArrivo({
    required this.icona,
    required this.titolo,
    required this.sottotitolo,
  });

  final IconData icona;
  final String titolo;
  final String sottotitolo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: false,
      leading: SettingsIcon(icona, SettingsIconTone.avvisi),
      title: Text(titolo, style: TextStyle(color: scheme.onSurfaceVariant)),
      subtitle: Text(sottotitolo),
      trailing: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s,
          vertical: AppSpacing.xs / 2,
        ),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Text(
          'Presto',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
