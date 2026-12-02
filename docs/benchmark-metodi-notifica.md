# Promemoria di Acta su Android

Analisi del 2 dicembre 2026. Campione di 23 progetti open source, di cui 19
app, servizi o componenti di sistema e quattro librerie, e 13 app concorrenti.
Il codice e i manifest indicano le API o i permessi. La documentazione di un
prodotto può descrivere il comportamento senza identificare lo scheduler.
Le famiglie con codice condiviso, come AOSP Calendar ed Etar, non costituiscono
conferme tecniche indipendenti.

## Top 5 per il Find X8 Pro dopo la prova a batteria

L'ordine privilegia la consegna entro cinque secondi per un'agenda con
pochi avvisi. Sul Find X8 Pro sono state provate direttamente la modalità
Standard e Priorità massima. Per le altre tre strategie la posizione è
una valutazione tecnica. Da build 60 Acta adotta Priorità massima come
default su Android. Restano da verificare i risultati sulle altre marche
e il costo energetico con molte notifiche.

| Posizione | Strategia | Puntualità | Costo atteso e compromesso |
|---|---|---|---|
| 1 | **Modalità sveglia locale con `setAlarmClock` su tutti i promemoria** | 4 su 4 entro 30 ms sull'Oppo | La carica assorbita dal telefono è stata di 453 mAh/h nei blocchi in modalità sveglia, contro 478 in Standard. Una sessione senza controllo non consente di attribuire la differenza alla modalità. |
| 2 | **Allarmi locali con priorità per avviso** | Esatto ordinario per gli avvisi comuni, API sveglia per quelli importanti | Candidata per un'agenda mista o con molti avvisi. Riduce il numero di allarmi in modalità sveglia rispetto all'opzione globale. La combinazione resta da misurare. |
| 3 | **Esatto locale con `setExactAndAllowWhileIdle`** | 0 su 4 entro 5 s sull'Oppo. Mediana 132,162 s | Il test non mostra un vantaggio energetico. Resta ragionevole sui telefoni dove il ritardo osservato è accettabile. |
| 4 | **Allarme locale non esatto con `setAndAllowWhileIdle`** | Consegna più flessibile. Adatto a riepiloghi con tolleranza e come ripiego senza permesso esatto | Android può accorpare più lavoro. Può comunque svegliare il dispositivo, con un costo che dipende dalla frequenza. |
| 5 | **Push dal server all'ora prevista** | Dipende da connessione, server e canale di consegna | Un canale condiviso può limitare il lavoro della singola app. Occorrono comunque rete e infrastruttura. Utile per modifiche remote, poco adatto come unico canale per un promemoria offline. |

`setExact` senza autorizzazione a eseguire in Doze può servire a lavori
precisi durante l'uso del telefono. WorkManager e JobScheduler sono adatti
alla manutenzione e al recupero, con finestre decise da Android. Una
notifica permanente o un timer in un servizio non cambiano la politica
di consegna dell'allarme e aggiungono lavoro se usati per controllare
periodicamente l'ora. [Allarmi Android](https://developer.android.com/develop/background-work/services/alarms) · [Doze](https://developer.android.com/training/monitoring-device-state/doze-standby) · [WorkManager](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work) · [Priorità FCM](https://firebase.google.com/docs/cloud-messaging/android-message-priority).

## Dove si colloca Acta

- **Standard, posizione 3**, resta selezionabile. Lo scheduler crea un
  avviso Android per ID e riconcilia la coda quando cambiano i dati. Per
  eventi e To do calcola una finestra di 30 giorni e fino a 240 avvisi,
  a cui può aggiungere riepiloghi e rinvii. Il plugin Android converte
  `exactAllowWhileIdle` nell'allarme esatto nativo.
- **Priorità massima, posizione 1, è il default dalla build 60** per i
  promemoria di eventi e To do. Il riepilogo serale resta sul percorso
  ordinario. La scelta è globale e il codice usa `setAlarmClock` tramite
  il plugin. Dalla build 61 anche chi aggiorna passa a Priorità massima una
  volta, dopo la copia di sicurezza. La scelta successiva resta salvata.
- **Senza allarmi esatti**, il plugin viene invocato con
  `inexactAllowWhileIdle`, posizione 4. Un job persistente a intervallo di
  circa sei ore estende o ripara la coda quando ci sono avvisi da gestire.
  La consegna all'orario usa AlarmManager.

Riferimenti locali. [Sink Flutter](../lib/features/notifications/flutter_local_notifications_sink.dart#L130) ·
[Scheduler](../lib/features/notifications/notification_scheduler.dart#L141) ·
[Finestra](../lib/features/notifications/domain/reminder_plan.dart#L5) ·
[Job Android](../android/app/src/main/kotlin/com/callmeste/planner/ReminderPlatform.kt#L203) ·
[Misure Oppo](notifiche-android.md#confronto-ripetuto-via-usb).

## Progetti open source esaminati

| N. | Progetto | Evidenza utilizzata |
|---|---|---|
| 1 | AOSP CalendarProvider | Il codice gestisce il prossimo avviso e delega ad Android l'allarme di consegna. [Scheduler](https://android.googlesource.com/platform/packages/providers/CalendarProvider/+/master/src/com/android/providers/calendar/CalendarAlarmManager.java) · [Framework](https://android.googlesource.com/platform/frameworks/base/+/HEAD/core/java/android/provider/CalendarContract.java) |
| 2 | Etar Calendar | Deriva dal calendario AOSP e usa il calendario Android come base. Riferimento per la delega al provider. [Repository](https://github.com/Etar-Group/Etar-Calendar) |
| 3 | Fossify Calendar | Il manifest dichiara gli allarmi esatti con permessi distinti per versione Android. Il manifest da solo non identifica l'API di consegna. [Manifest](https://github.com/FossifyOrg/Calendar/blob/main/app/src/main/AndroidManifest.xml) |
| 4 | Tasks.org | La documentazione riconosce ritardi in standby e offre diagnostica sulle ottimizzazioni batteria. [Repository](https://github.com/tasks/tasks) · [Diagnostica](https://tasks.org/docs/troubleshooting_notifications/) |
| 5 | KashCal | Esatto con ripiego non esatto su Android 12. Per i calendari del dispositivo espone gli avvisi che coincidono e recupera quelli maturati nel frattempo quando il risveglio tarda. [Reminders](https://kashcal.onekash.org/docs/events/reminders/) |
| 6 | OpenCal | Programmazione locale via AlarmManager. Offre notifiche e avvisi con suoneria di allarme nello stesso evento. [Repository](https://github.com/BoazCohenJ/OpenCal) |
| 7 | jtx Board | Permessi per allarmi esatti e gestione del riavvio per ripristinarli. [Repository e permessi](https://github.com/TechbeeAT/jtxBoard) |
| 8 | OpenTasks | Il codice espone canali e azioni per notifiche fissate. Evidenza di presentazione e interazione, con politica di risveglio lasciata aperta. [Servizio azioni](https://github.com/dmfs/opentasks/blob/master/opentasks/src/main/java/org/dmfs/tasks/notification/ActionService.java) |
| 9 | Loop Habit Tracker | Il progetto descrive l'impatto della scelta del permesso esatto per un'app di abitudini. [Discussione del rilascio](https://github.com/iSoron/uhabits/discussions/1927) |
| 10 | reReminder | Allarmi esatti senza polling. Servizio foreground limitato alla riproduzione di una sveglia o alla lettura del promemoria. [Architettura](https://github.com/ProfessorQuantumUniverse/reReminder) |
| 11 | UniTask | AlarmManager per scadenze, WorkManager per sincronizzazione e controllo annunci. Diagnostica e recupero dei mancati. [Repository](https://github.com/ahmad-maqsood/unitask) |
| 12 | OnlyFlows | Allarmi esatti per To do e ripristino al riavvio, con dati locali. [Repository](https://github.com/Iurika-N-T-R/OnlyFlows) |
| 13 | OpenTodo | Configura promemoria urgenti singolarmente e offre il push opzionale tramite UnifiedPush. [Guida Android](https://open-todo.app/docs/android-app/) |
| 14 | AOSP DeskClock | Il codice separa gli stati delle sveglie e la correzione delle istanze dopo cambi di orario. Riferimento per il ciclo di vita, con uso diverso da un calendario. [AlarmStateManager](https://android.googlesource.com/platform/packages/apps/DeskClock/+/refs/heads/main/src/com/android/deskclock/alarms/AlarmStateManager.kt) |
| 15 | Chronos di mickykhd | Il progetto dichiara `setExactAndAllowWhileIdle` e la ripianificazione al riavvio anche per una sveglia completa. [Repository](https://github.com/mickykhd/chronos) |
| 16 | Nextcloud Calendar | Invio dal server con notifiche o email. La guida distingue i job ordinari dal comando dedicato per ridurre il ritardo. [Manuale](https://docs.nextcloud.com/server/stable/admin_manual/groupware/calendar.html#reminder-notifications) |
| 17 | Vikunja | Il client dichiara promemoria offline e il servizio offre anche promemoria via email. [Client mobile](https://github.com/go-vikunja/app/blob/main/README.md) · [Rilascio](https://vikunja.io/changelog/vikunja-0.17.0-is-released/) |
| 18 | ntfy | Documenta consegna Firebase e connessioni mantenute aperte in altre configurazioni. Utile per distinguere push condiviso e connessione dedicata. [Guida Android](https://docs.ntfy.sh/subscribe/phone/) |
| 19 | Gotify | Client Android per messaggi push dal proprio server. Serve come riferimento per il trasporto remoto. [Client](https://github.com/gotify/android) · [Server](https://gotify.net/docs/) |
| 20 | flutter_local_notifications | Offre i tre percorsi Android usati da Acta e integra il ripristino delle notifiche pianificate. [Repository](https://github.com/MaikuB/flutter_local_notifications) |
| 21 | Notifee | Trigger con AlarmManager e supporto a `allowWhileIdle`. Documenta la gestione del permesso. [Trigger](https://notifee.app/react-native/docs/triggers/) |
| 22 | Capacitor Local Notifications | Il codice Android verifica il permesso e sceglie tra allarmi esatti e non esatti. [Implementazione](https://github.com/ionic-team/capacitor-plugins/blob/main/local-notifications/android/src/main/java/com/capacitorjs/plugins/localnotifications/LocalNotificationManager.java) |
| 23 | AndroidX WorkManager | Lavori persistenti e differibili, intervallo periodico minimo di 15 minuti. [Documentazione](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work) · [Codice](https://android.googlesource.com/platform/frameworks/support/+/androidx-main/work/) |

## App concorrenti esaminate

| N. | App | Comportamento verificabile |
|---|---|---|
| 1 | Apple Calendar | Avvisi impostabili per evento. iOS offre alle app la consegna locale gestita dal sistema. [Guida Calendar](https://support.apple.com/en-mt/guide/iphone/iph3d110f84/ios) · [API iOS](https://developer.apple.com/documentation/UserNotifications/scheduling-a-notification-locally-from-your-app) |
| 2 | Apple Reminders | Data, ora e avviso anticipato configurabili per promemoria. [Guida](https://support.apple.com/en-euro/guide/iphone/iphec7a1de82/ios) |
| 3 | Samsung Calendar | Avvisi Light, Medium e Strong, con presentazione e suoni diversi. [Assistenza Samsung](https://www.samsung.com/us/support/answer/ANS10002547/) |
| 4 | Google Calendar | Notifiche per evento o calendario, con impostazioni sincronizzate tra dispositivi. [Assistenza Google](https://support.google.com/calendar/answer/37242?co=GENIE.Platform%3DAndroid) |
| 5 | Outlook | Promemoria di calendario configurabili e gestibili dal dispositivo. [Assistenza Microsoft](https://support.microsoft.com/en-gb/outlook/calendar/add-or-delete-notifications-or-reminders-in-outlook) |
| 6 | Microsoft To Do | Su Android offre promemoria di routine per la pianificazione. [Assistenza Microsoft](https://support.microsoft.com/en-us/todo/using-routine-reminders-on-android) |
| 7 | Todoist | Documenta il canale push mobile e la diagnostica delle notifiche mancanti. [Guida](https://www.todoist.com/help/todoist/troubleshooting/troubleshoot-notifications-not-received-from-todoist-OKO3ezsK) |
| 8 | TickTick | Opzione Constant Reminder per le attività che richiedono un avviso insistente. [Guida](https://help.ticktick.com/articles/7374017550633402368) |
| 9 | Any.do | Suggerisce procedure distinte quando il produttore limita il funzionamento in background. [Diagnostica](https://support.any.do/en/articles/12910085-not-receiving-notifications-or-reminders-quick-fix-guide) |
| 10 | Business Calendar 2 | Documenta problemi quando il risparmio energetico limita l'app e propone controlli per marca. [Diagnostica](https://appgenix.uservoice.com/knowledgebase/articles/1827433-why-are-my-reminders-not-working) |
| 11 | TimeTree | Distingue promemoria e notifiche dell'app e indica i controlli quando mancano. [Diagnostica](https://support.timetreeapp.com/hc/en-us/articles/207641136-I-don-t-receive-notifications-or-reminders) |
| 12 | Proton Calendar | Documenta notifiche sul dispositivo ed email. La guida lascia aperti i dettagli dello scheduler mobile. [Guida](https://proton.me/support/calendar-notifications-android-ios) |
| 13 | DigiCal | Documenta controlli su permesso, canali e impostazioni delle notifiche Android. [Guida](https://digibites.zendesk.com/hc/en-us/articles/200300043-Not-getting-notifications) |

## Decisione e prossima misurazione

Sul Find X8 Pro, per un'agenda con pochi avvisi e orari importanti,
consigliare l'opzione globale già presente. Per estendere il consiglio
servono repliche su questo telefono e prove equivalenti sulle altre marche.

Una futura prova su Acta Test può valutare **Priorità massima per singolo
promemoria**, conservando l'impostazione globale.
Separatamente, sperimentare un solo allarme per gli avvisi con identico
istante di consegna. Il ricevitore produce le notifiche richieste e usa la
modalità più forte presente nel gruppo. Orari diversi restano distinti.
La sola riduzione dei PendingIntent registrati può alleggerire la coda,
mentre il risparmio di risvegli va verificato perché Android può già
accorparne alcuni.

Il primo stress test misura la carica del telefono intero, con avvisi
silenziosi sintetici e una sveglia identica di misura a fine blocco. Le prove
USB precedenti misurano il ritardo, con mediane di 44,778 s in Standard e
0,016 s in Priorità massima sul Find X8 Pro. A batteria, il ritardo mediano
è salito a 132,162 s in Standard, mentre Priorità massima ha registrato
21 ms. [Protocollo e risultati](notifiche-android.md#risultati-a-batteria-su-oppo) ·
[Contatori di alimentazione Android](https://developer.android.com/studio/profile/power-profiler).

Per verificare il default, confrontare sullo stesso telefono sessioni senza
avvisi, Standard, massima globale e priorità selettiva. Ripetere con
schermo bloccato, rete e impostazioni stabili. Tenere costanti orari e
quantità fuori dal controllo senza avvisi. Separare le prove dei concorrenti
per evitare che un'app svegli il sistema a beneficio di un'altra. Registrare
quota di avvisi entro 5 secondi, anticipi, avvisi mancati, ritardi mediani e
peggiori, risvegli osservabili e carica consumata rispetto al controllo. Con
un campione ampio, riportare anche il 95° percentile del ritardo. Ripetere
almeno su Oppo, Samsung, Xiaomi e Vivo prima di generalizzare.
