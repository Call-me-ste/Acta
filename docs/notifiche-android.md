# Collaudo dei promemoria Android

## Prima della prova

1. Aprire **Impostazioni → Notifiche → Batteria e Notifiche** e verificare che Android consenta le notifiche e gli allarmi puntuali. Una categoria bloccata va riattivata nelle impostazioni di Android.
2. Programmare un avviso di prova e spegnere lo schermo. Tornare in **Batteria e Notifiche → Ultima prova** lasciando l’avviso nel pannello notifiche finché Acta non ne rileva l’orario. Toccare il pulsante di aggiornamento del risultato se la pagina era già aperta. Ripetere con un evento e un To do. Il test di un minuto controlla la consegna di base. Per provare il risparmio energetico serve anche un periodo di standby più lungo.
3. Se gli avvisi ritardano con i permessi attivi, applicare la guida per la marca mostrata nella schermata. Cambiare un’impostazione per volta e ripetere la prova.
4. Da build 61, **Priorità massima** è la modalità predefinita per tutti i dispositivi Android con gli avvisi attivi. Viene attivata una volta anche per chi aggiorna da una build precedente, dopo la copia di sicurezza. Per tornare a Standard, disattivarla in **Modalità di consegna**. La scelta successiva resta salvata. Il riepilogo serale conserva la pianificazione ordinaria. [Modalità sveglia di Android](https://developer.android.com/develop/background-work/services/alarms)

- **Oppo / ColorOS** · Nelle informazioni di Acta, cercare **Batteria** e verificare attività in background e avvio automatico, se disponibili. [Assistenza Oppo](https://support.oppo.com/en/answer/?aid=2171043)
- **Samsung / One UI** · In **Batteria → Limiti per l’uso in background**, verificare gli elenchi delle app in sospensione e in sospensione avanzata. Se la prova continua a tardare, aggiungere Acta alle app senza sospensione automatica. [Assistenza Samsung](https://www.samsung.com/us/support/troubleshoot/TSG10001486/)
- **Xiaomi / HyperOS** · Nelle impostazioni di Acta, cercare **Batteria → Nessuna restrizione** e verificare l’avvio automatico in background, se presente. [Assistenza Xiaomi](https://www.mi.com/global/support/faq/details/KA-538010/)
- **Vivo / Funtouch OS** · In **Batteria → Gestione consumo in background**, consentire l’attività di Acta solo se la prova lo richiede. [Manuale Vivo](https://de-gdpr-exstatic-vivofs.vivo.com/sFhAQhTYYDsNOJz1/1648631955368/a3bb4a2a91eddbb7c235332177e31d42.pdf#page=17)

## Matrice beta

Per verificare le scadenze simultanee, impostare l'anticipo a zero e
programmare eventi e To do allo stesso orario. Verificare che ogni
notifica abbia il proprio titolo e che le azioni agiscano sull'elemento
corretto. Ripetere dopo avere spostato o completato un elemento del gruppo,
con app chiusa e con ore silenziose. Android può raggruppare gli avvisi
nel pannello o attenuare gli avvisi sonori ravvicinati.
[Comportamento delle notifiche Android](https://developer.android.com/develop/ui/compose/notifications)

La coda usa identificativi distinti per eventi e To do e ordina gli avvisi
per scadenza. La riconciliazione conserva per cinque minuti i promemoria
invariati ancora in coda dopo l'orario previsto, anche se si apre l'app.
Gli avvisi già consegnati o rimossi dalla coda non vengono programmati
di nuovo. Il margine non si applica se l'elemento è stato completato o
eliminato.

Per Oppo Find X8 Pro, Samsung A54, secondo Samsung, Xiaomi e Vivo, annotare modello, versione Android, versione del sistema del produttore, build Acta, ritardo osservato e impostazioni cambiate. Ripetere la matrice con schermo spento, dopo aver rimosso l’app dalle recenti, dopo un riavvio e con risparmio energetico attivo. Dopo un arresto forzato esplicito, riaprire Acta prima della prova.

Sul Find X8 Pro con Android 17 e build 57, in due prove distinte a schermo spento, la notifica è stata creata circa 15,9 secondi dopo l’orario in modalità standard e 23 millisecondi dopo in **Priorità massima**. Sono misure di singole consegne. Ripetere con promemoria ravvicinati e standby prolungato prima di trarre conclusioni.

Con la build 58 in **Priorità massima**, la schermata **Ultima prova** ha rilevato un ritardo di 0,03 secondi con Acta Test in background. In una seconda prova, dopo aver rimosso il processo QA dalla memoria, Android ha creato l’avviso 116 millisecondi dopo l’orario previsto.

### Confronto ripetuto via USB

Il 2 dicembre 2026, sul Find X8 Pro con Android 17 e build 58, lo script
`tools/benchmark_promemoria.py` ha programmato sei avvisi con Acta Test in
background e il display acceso. Le modalità si sono alternate nell’ordine
standard, massima, massima, standard, standard, massima.

| Modalità | Consegnati entro 85 s dalla scadenza | Ritardo mediano | Minimo–massimo | Allarmi di risveglio | Gestione mediana |
|---|---:|---:|---:|---:|---:|
| Standard | 3/3 | 44,778 s | 44,489–44,791 s | 1 per prova | 41 ms |
| Priorità massima | 3/3 | 0,016 s | 0,015–0,018 s | 1 per prova | 43 ms |

Con la modalità standard AlarmManager ha indicato finestre di 44,469–44,772
secondi. Con Priorità massima la finestra risultava di zero millisecondi.
Il tempo di gestione e il conteggio degli allarmi sono contatori di Android.
Il telefono era in carica e il display era acceso, quindi queste prove non
misurano la differenza di autonomia o l’energia necessaria a uscire da Doze.

In una coppia aggiuntiva con Doze simulato via USB, lo standard ha impiegato
44,644 secondi e Priorità massima 18 millisecondi. Entrambi hanno registrato
un allarme di risveglio. Il tempo di gestione era rispettivamente di 40 e
45 millisecondi. Il processo di Acta Test ha accumulato 9 e 8 tick CPU
(90 e 80 millisecondi alla frequenza di 100 Hz del contatore). Le finestre
di osservazione erano di durata diversa e c’era una sola prova per modalità.
Android è tornato allo stato normale dopo il collaudo. [Simulazione Doze su Android](https://developer.android.com/training/monitoring-device-state/doze-standby#testing_doze)

Su un dispositivo di test via ADB verificare anche la ricostruzione della coda a processo chiuso. L’ID del job periodico di Acta Test è `18745`, quello della ricostruzione è `18746`. I promemoria puntuali usano AlarmManager. Il job, pianificato circa ogni sei ore, rinnova la finestra degli avvisi a priorità compatibile con il risparmio energetico e non usa la rete. Android può differire il job. Rimuovere l’app dalle recenti e forzarne l’arresto sono condizioni diverse. [Allarmi Android](https://developer.android.com/develop/background-work/services/alarms) · [Arresto forzato su Android 15](https://developer.android.com/about/versions/15/behavior-changes-all)

Per verificare la consegna a processo assente, programmare prima l’avviso e poi usare `adb shell cmd activity stop-app com.callmeste.planner.qa` sul telefono di prova. Confermare che `pidof` non trovi il processo e che AlarmManager conservi l’avviso. Riaprire Acta Test dopo l’orario previsto e leggere **Ultima prova**. [Collaudo Android della chiusura del processo](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping)

## Stress test su batteria

Su Acta Test, aprire **Impostazioni → Notifiche → Batteria e Notifiche →
Stress test batteria**. Servono almeno il 20% di carica, notifiche e allarmi
esatti abilitati. Scollegare il cavo, avviare, bloccare lo schermo e lasciare
il telefono a riposo per due ore. Mantenere rete e risparmio energetico
invariati. Ricollegare il telefono al PC dopo la prova.

Il test usa quattro blocchi da 30 minuti nell’ordine Standard, Priorità
massima, Priorità massima e Standard. Programma un blocco alla volta, con
due avvisi silenziosi e una sveglia di misura identica a fine blocco.
Misura il ritardo al ricevitore Android
e il consumo complessivo del telefono. Usa le due API di AlarmManager
separatamente dal flusso Flutter di creazione dei promemoria. Percentuale,
temperatura e, se esposti dal telefono, contatori di carica ed energia sono
registrati in un CSV con le misure già acquisite. Se l’app rileva ricarica
durante la prova, conserva i campioni parziali.

Per recuperare CSV e riepilogo al ricollegamento, avviare sul PC
`python tools/raccogli_stress_batteria.py --device <seriale> --output-dir build/stress-batteria`
prima della prova. Se ADB si trova fuori dal PATH usare `--adb <percorso>`.

### Risultati a batteria su Oppo

Il 2 dicembre 2026 la build 59 di Acta Test ha completato le due ore
sul Find X8 Pro dalle 13:42:49 alle 15:42:49, ora locale. Il report
recuperato via USB coincide con quello sul telefono. A partire dal primo
avviso, il display risulta spento in tutti i campioni. Tutti i campioni
risultano senza alimentazione esterna. Il report contiene quattro avvisi
per modalità e tutti sono stati registrati come pubblicati. In ciascuna
modalità due avvisi sono stati registrati con Doze attivo al momento
della ricezione.

| Modalità | Avvisi entro 5 s | Mediana | Minimo e massimo | Carica assorbita nei blocchi | Media oraria del telefono |
|---|---:|---:|---:|---:|---:|
| Standard | 0 su 4 | 132,162 s | 132,119–132,223 s | 235 e 243 mAh | 478 mAh/h |
| Priorità massima | 4 su 4 | 21 ms | 17–30 ms | 224 e 229 mAh | 453 mAh/h |

Il telefono è passato dall'80% al 60% e il contatore ha registrato
931 mAh di carica assorbita complessiva. La temperatura campionata è
variata da 28,1 a 35,6 °C. Il contatore di energia in nWh non ha fornito
valori. Le medie riguardano il telefono intero, con lo stesso allarme
di misura in modalità sveglia alla fine di ogni blocco. I 25 mAh/h
di differenza a favore di Priorità massima sono descrittivi. Una sola
sessione senza un controllo a pari condizioni e senza avvisi lascia aperto
il costo attribuibile alla modalità.

Il campione confronta le API di pianificazione con avvisi sintetici
locali e misura il ritardo al ricevitore. Per decidere il default
generale servono repliche con eventi e To do reali, il controllo
senza avvisi e prove su altre marche.

## Consumi e Drive

Con Drive collegato, Acta controlla Google Drive all’apertura e mentre è in uso ogni cinque minuti. Al rientro, controlla prima se ci sono modifiche da inviare o se l’ultima sincronizzazione è di almeno cinque minuti fa. Il timer viene fermato quando l’app va in background. Per ora la sincronizzazione automatica non programma un lavoro giornaliero a telefono bloccato.

Per valutare una sincronizzazione giornaliera, confrontare due notti sullo stesso telefono con rete, risparmio energetico e carica comparabili. Registrare la durata di esecuzione in background e il consumo attribuito ad Acta. Se servirà un lavoro giornaliero, eseguirlo con vincoli di rete e batteria e mostrare l’avanzamento solo durante un trasferimento che ne ha bisogno. Per Wear OS, un eventuale avviso di servizio può restare solo sul telefono. [Pianificazione Android](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work) · [Notifiche su Wear OS](https://developer.android.com/training/wearables/notifications/bridger)
