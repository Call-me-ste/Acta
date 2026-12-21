package com.callmeste.planner.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.text.format.DateFormat
import android.widget.RemoteViews
import com.callmeste.planner.R
import java.util.Locale

internal object WidgetMeseAgenda {
    private const val PADDING = 10
    private const val GAP = 8
    private const val WEEKDAY_HEIGHT = 13
    private const val HEADER_HEIGHT = 24
    private const val TODO_BAR_HEIGHT = 24
    private const val ROW_HEIGHT = 28
    private const val MORE_HEIGHT = 14
    private const val MAX_ROWS = 4

    fun aggiorna(context: Context, manager: AppWidgetManager, prefs: SharedPreferences, id: Int) {
        val colori = WidgetKit.colori(context, prefs)
        val vista = RemoteViews(context.packageName, R.layout.widget_mese_agenda)
        vista.setInt(R.id.split_radice, "setBackgroundColor", colori.sfondo)
        val (larghezza, altezza) = WidgetMeseNuovoRenderer.misura(context, id, 328, 154)
        val interno = larghezza - 2 * PADDING - GAP
        val griglia = interno * 51 / 100
        val agenda = interno - griglia
        val annoMese = WidgetMeseStato.vista(prefs, id)
        val giorno = WidgetMeseStato.scelto(prefs, id)
        val oggi = WidgetPayload.dataOggi(prefs)
        val disponibili = WidgetPayload.mesiPubblicati(prefs)
        val mese = WidgetPayload.leggiMese(prefs, annoMese)
        vista.setImageViewBitmap(
            R.id.split_settimana,
            WidgetMeseNuovoRenderer.testataSettimana(
                context, griglia, WEEKDAY_HEIGHT, griglia / 7, 7, colori.tenue, iniziali = true,
            ),
        )
        vista.removeAllViews(R.id.mese_griglia)
        WidgetMeseNuovoRenderer.griglia(
            context, prefs, vista, id, WidgetMeseRenderer.Variante.MESE_4X2,
            mese, giorno, griglia / 7,
            ((altezza - 2 * PADDING - WEEKDAY_HEIGHT - 1) / 6).coerceAtLeast(1),
            colori, disponibili, celleProporzionate = true,
        )
        val etichetta = WidgetKit.etichettaGiorno(giorno)
        val titoloData = (if (giorno == oggi) "OGGI · ${etichetta.substringAfter(' ')}" else etichetta)
            .uppercase(Locale.ITALIAN)
        WidgetText.scrivi(
            context, vista, R.id.split_giorno, titoloData,
            sp = 12f, peso = WidgetText.SEMIBOLD, colore = colori.accento,
            larghezzaDp = (agenda - 26).coerceAtLeast(1), altezzaDp = HEADER_HEIGHT,
            spaziatura = 0.05f,
        )
        vista.setContentDescription(R.id.split_giorno, etichetta)
        vista.setOnClickPendingIntent(R.id.split_giorno, WidgetKit.apriGiorno(context, giorno))
        vista.setImageViewBitmap(R.id.split_nuovo, WidgetMeseNuovoRenderer.piu(context, 20, colori))
        vista.setOnClickPendingIntent(R.id.split_nuovo, WidgetKit.nuovoEvento(context, giorno))

        val dettaglio = WidgetPayload.leggiGiorno(prefs, giorno)
        val anteprima = mese?.giorni?.firstOrNull { it.data == giorno }
        val righe = dettaglio?.righe.orEmpty()
        val eventiRighe = righe.filter { !it.isTodo }
        val todoRighe = righe.filter { it.isTodo }
        val mode = WidgetKit.todoMode(prefs, id)
        val aperto = WidgetKit.todoAperto(prefs, id)
        val barraInAlto = mode == TodoMode.COMPATTI
        val mostraTodo = barraInAlto && aperto && todoRighe.isNotEmpty()
        val righeMostrate = when {
            mostraTodo -> todoRighe
            mode == TodoMode.ESTESI -> righe
            else -> eventiRighe
        }
        val totale = when {
            mostraTodo -> dettaglio?.todo ?: todoRighe.size
            mode == TodoMode.ESTESI -> dettaglio?.let { it.eventi + it.todo } ?: anteprima?.eventi ?: 0
            else -> dettaglio?.eventi ?: anteprima?.eventi ?: 0
        }
        val disponibiliInAgenda = if (dettaglio == null) {
            if (mostraTodo) 0 else anteprima?.anteprime.orEmpty().size
        } else {
            righeMostrate.size
        }
        val altezzaLista = altezza - if (barraInAlto) TODO_BAR_HEIGHT else 0
        val capacita = capacita(altezzaLista, ROW_HEIGHT, totale, disponibiliInAgenda)
        val formato = WidgetPayload.leggiTema(prefs)?.formatoOra
        val ore24 = when (formato) {
            "ore12" -> false
            "ore24" -> true
            else -> DateFormat.is24HourFormat(context)
        }

        WidgetKit.setVisibile(vista, R.id.split_todo_barra, barraInAlto)
        if (barraInAlto) {
            val azione = if (todoRighe.isEmpty()) null else if (aperto) "Nascondi" else "Mostra"
            vista.setImageViewBitmap(
                R.id.split_todo_barra,
                WidgetMeseNuovoRenderer.barraTodo(
                    context, agenda, todoRighe.size, azione, aperto,
                    colori, WidgetKit.bordo(context, prefs),
                    altezzaDp = TODO_BAR_HEIGHT,
                    titoloBase = "To do",
                    mostraTestoAzione = false,
                ),
            )
            vista.setContentDescription(
                R.id.split_todo_barra,
                if (todoRighe.isEmpty()) "To do del giorno: 0" else "${azione ?: "Mostra"} To do del giorno (${todoRighe.size})",
            )
            vista.setOnClickPendingIntent(
                R.id.split_todo_barra,
                if (todoRighe.isEmpty()) WidgetKit.apriGiorno(context, giorno)
                else WidgetMeseNuovoRenderer.pendenteTodo(context, id, WidgetMeseRenderer.Variante.MESE_4X2),
            )
        }

        vista.removeAllViews(R.id.split_agenda)
        vista.removeAllViews(R.id.split_vuoto)
        val voci = when {
            dettaglio != null -> righeMostrate.take(capacita).mapIndexed { idx, row ->
                val ora = formattaOra(row.ora, ore24)
                if (row.isTodo) {
                    WidgetMeseNuovoRenderer.rigaTodo(
                        context, row, giorno, agenda, colori, compatto = true, oraTesto = ora,
                    )
                } else {
                    WidgetMeseNuovoRenderer.rigaEvento(
                        context, row, giorno, agenda, colori, idx, id, compatto = true, oraTesto = ora,
                    )
                }
            }
            mostraTodo -> emptyList()
            else -> anteprima?.anteprime.orEmpty().take(capacita).map {
                WidgetMeseNuovoRenderer.rigaAnteprima(
                    context, it.titolo, it.colore, it.coloreScuro, giorno, agenda, colori, compatto = true,
                )
            }
        }
        voci.forEach { vista.addView(R.id.split_agenda, it) }
        WidgetKit.setVisibile(vista, R.id.split_agenda, voci.isNotEmpty())
        val vuoto = voci.isEmpty() && totale == 0
        WidgetKit.setVisibile(vista, R.id.split_vuoto, vuoto)
        if (vuoto) {
            val testo = if (mese == null) "Apri Acta" else "Non ci sono eventi"
            vista.addView(
                R.id.split_vuoto,
                WidgetMeseNuovoRenderer.rigaVuoto(context, testo, giorno, agenda, colori, compatto = true),
            )
        }
        val mancanti = totale - voci.size
        if (mancanti > 0) {
            WidgetText.scrivi(
                context, vista, R.id.split_altro, "+$mancanti", 10f, WidgetText.MEDIO,
                colori.tenue, agenda, MORE_HEIGHT,
            )
        }
        WidgetKit.setVisibile(vista, R.id.split_altro, mancanti > 0)
        vista.setContentDescription(R.id.split_altro, if (mancanti > 0) "Mostra altri $mancanti" else null)
        vista.setOnClickPendingIntent(R.id.split_altro, if (mancanti > 0) WidgetKit.apriGiorno(context, giorno) else null)
        manager.updateAppWidget(id, vista)
    }

    internal fun capacita(altezza: Int, altezzaVoce: Int, totale: Int, disponibili: Int): Int {
        val spazio = (altezza - 2 * PADDING - HEADER_HEIGHT).coerceAtLeast(0)
        val senzaIndicatore = minOf(spazio / altezzaVoce, MAX_ROWS, disponibili)
        if (totale <= senzaIndicatore) return senzaIndicatore
        return minOf(((spazio - MORE_HEIGHT) / altezzaVoce).coerceAtLeast(0), senzaIndicatore)
    }

    internal fun altezzaRiga(@Suppress("UNUSED_PARAMETER") scalaTesto: Float = 1f): Int = ROW_HEIGHT

    internal fun formattaOra(value: String, ore24: Boolean): String {
        if (ore24 || value.length != 5 || value[2] != ':') return value
        val ora = value.substring(0, 2).toIntOrNull()?.takeIf { it in 0..23 } ?: return value
        val ora12 = (ora % 12).takeIf { it != 0 } ?: 12
        return "${ora12}${value.substring(2)} ${if (ora < 12) "AM" else "PM"}"
    }
}
