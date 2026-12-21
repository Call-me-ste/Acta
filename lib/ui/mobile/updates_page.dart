import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_version.dart';
import '../../features/updates/update_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/settings_section.dart';
import 'update_banner.dart';

class UpdatesPage extends StatefulWidget {
  const UpdatesPage({super.key});

  @override
  State<UpdatesPage> createState() => _UpdatesPageState();
}

class _UpdatesPageState extends State<UpdatesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = context.read<UpdateController?>();
      if (controller?.status == UpdateCheckStatus.idle) {
        unawaited(controller?.check(manual: true));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<UpdateController?>();
    final status = controller?.status ?? UpdateCheckStatus.idle;
    final latest = controller?.latest;
    final update = controller?.available;
    final checked = controller?.lastSuccessfulCheck;
    final busy = status == UpdateCheckStatus.checking ||
        controller?.installProgress != null;
    final sections = [
      SettingsSection(
        title: 'Versione',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Acta ${AppVersion.name}',
                    style: Theme.of(context).textTheme.titleLarge),
                const Text('Build ${AppVersion.build} installata'),
                const SizedBox(height: AppSpacing.m),
                if (controller != null && update != null) ...[
                  UpdateInstallButton(controller: controller, release: update),
                  UpdateInstallFeedback(controller: controller),
                  OutlinedButton(
                    onPressed:
                        busy ? null : () => controller.check(manual: true),
                    child: const Text('Ricontrolla'),
                  ),
                ] else
                  FilledButton(
                    onPressed: controller == null || busy
                        ? null
                        : () => controller.check(manual: true),
                    child: const Text('Controlla aggiornamenti'),
                  ),
                const SizedBox(height: AppSpacing.s),
                Semantics(
                  liveRegion: true,
                  child: Text(_label(status)),
                ),
                if (checked != null)
                  Text(
                      'Ultimo controllo · ${_format(context, checked, time: true)}',
                      style: Theme.of(context).textTheme.bodySmall),
                if (latest != null && latest.build != AppVersion.build)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s),
                    child:
                        Text('Ultima versione pubblicata · ${latest.version} '
                            '(build ${latest.build})'),
                  ),
                if (latest?.publishedAt case final published?)
                  Text('Pubblicazione · ${_format(context, published)}',
                      style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
      SettingsSection(
        title: 'Novità',
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.article_outlined),
            title: const Text('Cosa c’è di nuovo'),
            subtitle: Text(latest != null && latest.build > AppVersion.build
                ? 'Build ${latest.build} disponibile · Vedi le novità'
                : 'Note della build ${AppVersion.build}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showDialog<void>(
              context: context,
              builder: (context) => _ReleaseNotes(
                latest:
                    latest?.build == AppVersion.build ? null : latest?.build,
                published: latest?.publishedAt,
                notes: latest?.notes ?? const [],
              ),
            ),
          ),
        ],
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Aggiornamenti')),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.l,
          AppSpacing.s,
          AppSpacing.l,
          AppSpacing.xl,
        ),
        itemCount: sections.length,
        itemBuilder: (context, index) => sections[index],
      ),
    );
  }

  static String _label(UpdateCheckStatus status) => switch (status) {
        UpdateCheckStatus.idle => 'Controlla se è uscita una nuova versione',
        UpdateCheckStatus.checking => 'Controllo in corso…',
        UpdateCheckStatus.available => 'Aggiornamento disponibile',
        UpdateCheckStatus.upToDate => 'Acta è aggiornata',
        UpdateCheckStatus.noCompatibleUpdate =>
          'Nessun aggiornamento compatibile trovato',
        UpdateCheckStatus.noPublicRelease => 'Nessuna versione pubblicata',
        UpdateCheckStatus.readOnly =>
          'Questa copia usa un altro canale di installazione',
        UpdateCheckStatus.failed =>
          'Controllo non riuscito. Verifica la connessione e riprova.',
      };
}

String _format(BuildContext context, DateTime timestamp, {bool time = false}) {
  final local = timestamp.toLocal();
  final format = MaterialLocalizations.of(context);
  final date = format.formatCompactDate(local);
  if (!time) return date;
  return '$date, ${format.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

class _ReleaseNotes extends StatelessWidget {
  const _ReleaseNotes({
    required this.latest,
    required this.published,
    required this.notes,
  });

  final int? latest;
  final DateTime? published;
  final List<String> notes;

  static const installed = [
    'Sincronizzazione Google Drive: se l’archivio locale era legato a un altro account Google, ora vedi chiaramente quale account era associato e puoi cambiare account in 1 click oppure associare tutti i dati locali al nuovo account (con copia di sicurezza automatica).',
    'Restyling completo e proporzionato di tutti gli 8 widget Android: gerarchia Inter unificata su riga singola (niente date o eventi giganti nel 4×2 Mese e agenda), più impegni visibili con meno spazio sprecato, cerchio di selezione centrato con più aria attorno alle cifre e nomi coerenti «Acta · ...».',
    'Widget omogenei (4×4, 4×3, 4×2 e 2×2): in modalità Compatta la barra dei To do del giorno sta fissa in alto con pull-down e contatore (anche 0), e chiusa mostra solo gli eventi.',
    'Nuova impostazione dedicata «To do nei widget» in Impostazioni → Organizzazione (Compatta, Pieni o Nascosta) che aggiorna tutti i widget insieme.',
    'Trasferisci tutto su un nuovo telefono con un codice monouso a 9 cifre (Quick Share, Bluetooth o cavo) e proteggi copie esportate e archivio Google Drive con una password di backup.',
    'Nuova scheda di stato in Dati e backup, promemoria Google Drive a pop-up dopo 3 giorni (Collega, Più tardi o Mai) e dati locali esclusi dal backup non cifrato di Android.',
    'Barra inferiore personalizzabile con Note, To do, Calendario centrale, Agenda e il nuovo hub Altro.',
    'Vista Mese migliorata: settimana da lunedì (modificabile), numeri centrati, badge numerico discreto per i To do aperti e anteprime più leggibili nella vista estesa e in Settimana.',
    'Nuovo pulsante compatto per tornare a oggi nell’intestazione del calendario (e doppio tocco sulla scheda Calendario) senza coprire gli eventi.',
    'Widget del calendario più puntuali nel rimuovere gli eventi terminati e miglioramenti di fluidità su schermi e dimensioni testo diversi.',
    'Nelle impostazioni vedi la data dell’ultima copia locale verificata e puoi crearne una nuova quando serve.',
    'Quando sposti un evento o una To do ricorrente, scegli se cambiare solo quella data, anche le successive o tutta la serie.',
    'La ripetizione personalizzata mostra le prossime date prima di applicare la regola.',
    'Puoi cercare un indirizzo sulla mappa o scegliere un punto per un evento o una To do.',
    'Puoi creare una nota completa dal modulo di un evento o di una To do e ritrovarla tra le note collegate.',
    'I widget usano meglio lo spazio verticale e l’agenda lascia spazio agli impegni successivi.',
    'Spostare un evento in corso aggiorna i promemoria. La copia prima dell’aggiornamento riprova se il database è momentaneamente occupato.',
    'Anche le To do supportano i colori personalizzati. Apri Colore e scegli Personalizzato per creare o modificare la tinta.',
    'In Ripetizione, Personalizzato permette di scegliere i giorni e ogni quante settimane ripeterli.',
    'Nessun promemoria è visibile e ha una spunta esclusiva. Gli anticipi già salvati restano disponibili.',
    'Nel nuovo evento, Salva rimane sotto la barra di stato anche con la tastiera aperta.',
    'In Tema e colori puoi estendere il tono a categorie, eventi e To do. Il campione Lavoro mostra subito l’effetto.',
    'La conferma degli impegni passati riguarda di default le To do. Puoi attivarla anche per gli eventi nelle impostazioni.',
    'Eventi e To do avvisano all’ora prevista. Una To do con la sola scadenza usa quell’ora e puoi aggiungere anticipi mantenendo l’ora esatta.',
    'Il Mese apre più rapidamente dopo un aggiornamento dei dati e scorre meglio nei giorni con molti impegni.',
    'Nella vista Mese le anteprime restano visibili quando selezioni un altro giorno.',
    'Cambi di scheda più leggeri. Le celle del mese seguono il dito anche durante gli swipe ravvicinati.',
    'Puoi ridimensionare i widget grandi in verticale. Le Impostazioni usano icone a colori e Drive ha un promemoria facoltativo.',
    'Il Calendario gestisce i gesti interrotti o ravvicinati e mantiene leggibili le intestazioni su schermi stretti.',
    'Nella vista Mese estesa leggi le anteprime di eventi e To do, con le emoji delle categorie quando c’è spazio.',
    'Il ridimensionamento del Mese alleggerisce il lavoro della griglia e degli impegni durante il gesto.',
    'Nella vista Mese le celle seguono il dito e le settimane si distinguono con fondi stondati nella vista estesa.',
    'L’interfaccia rispetta i margini dello schermo e mantiene il testo tra l’85% e il 200%.',
    'Nel widget Mese e agenda lo spazio sotto la data si adatta agli impegni del giorno.',
    'I widget tornano a oggi dopo dieci minuti di inattività e al cambio di giorno.',
    'Puoi togliere la spunta a una singola occorrenza di un To do ricorrente dal Calendario o dal dettaglio.',
    'Il modulo di creazione scorre anche quando la tastiera lascia poco spazio.',
  ];

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('Cosa c’è di nuovo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (latest != null && notes.isNotEmpty) ...[
              _heading(context, 'Ultima pubblicata · Build $latest'),
              if (published case final date?) Text(_format(context, date)),
              ..._bullets(notes),
              const SizedBox(height: AppSpacing.m),
            ],
            _heading(context, 'Installata · Build ${AppVersion.build}'),
            if (latest == null && published != null)
              Text(_format(context, published!)),
            ..._bullets(installed),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Chiudi'),
          ),
        ],
      );

  Widget _heading(BuildContext context, String title) =>
      Text(title, style: Theme.of(context).textTheme.titleSmall);

  Iterable<Widget> _bullets(List<String> entries) => entries.map(
        (entry) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s),
          child: Text('• $entry'),
        ),
      );
}
