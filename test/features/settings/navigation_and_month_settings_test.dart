import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/settings/app_settings_controller.dart';

void main() {
  late DatabaseService db;
  late AppSettingsController settings;

  setUp(() async {
    db = DatabaseService();
    await db.init(dbPath: ':memory:');
    settings = AppSettingsController(db.settings)..load();
  });

  tearDown(() => db.close());

  test('default della barra inferiore e dello stile mese compatto', () {
    expect(
      settings.barSlots,
      [SchedaBarra.note, SchedaBarra.todo, SchedaBarra.agenda],
    );
    expect(settings.stileMeseCompatto, StileMeseCompatto.minimal);
  });

  test('setBarSlot scambia gli slot evitando duplicati e persiste', () async {
    settings.setBarSlot(0, SchedaBarra.impostazioni);
    expect(
      settings.barSlots,
      [SchedaBarra.impostazioni, SchedaBarra.todo, SchedaBarra.agenda],
    );

    // Assegnare una scheda già presente in un altro slot li scambia.
    settings.setBarSlot(0, SchedaBarra.agenda);
    expect(
      settings.barSlots,
      [SchedaBarra.agenda, SchedaBarra.todo, SchedaBarra.impostazioni],
    );

    await Future<void>.delayed(Duration.zero);
    final ricaricato = AppSettingsController(db.settings)..load();
    expect(
      ricaricato.barSlots,
      [SchedaBarra.agenda, SchedaBarra.todo, SchedaBarra.impostazioni],
    );

    settings.resetBarSlots();
    expect(
      settings.barSlots,
      [SchedaBarra.note, SchedaBarra.todo, SchedaBarra.agenda],
    );
  });

  test('setStileMeseCompatto cambia modalità e persiste', () async {
    settings.setStileMeseCompatto(StileMeseCompatto.anteprime);
    expect(settings.stileMeseCompatto, StileMeseCompatto.anteprime);

    await Future<void>.delayed(Duration.zero);
    final ricaricato = AppSettingsController(db.settings)..load();
    expect(ricaricato.stileMeseCompatto, StileMeseCompatto.anteprime);
  });

  test('inizioSettimana parte da Lunedì e può cambiare a Domenica', () async {
    expect(settings.inizioSettimana, InizioSettimana.lunedi);
    expect(settings.primoGiornoSettimana, DateTime.monday);

    settings.setInizioSettimana(InizioSettimana.domenica);
    expect(settings.primoGiornoSettimana, DateTime.sunday);

    await Future<void>.delayed(Duration.zero);
    final ricaricato = AppSettingsController(db.settings)..load();
    expect(ricaricato.inizioSettimana, InizioSettimana.domenica);
    expect(ricaricato.primoGiornoSettimana, DateTime.sunday);
  });
}
