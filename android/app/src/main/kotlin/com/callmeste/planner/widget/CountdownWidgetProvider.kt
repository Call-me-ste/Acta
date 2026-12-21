package com.callmeste.planner.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.util.Log
import android.graphics.Paint
import android.widget.RemoteViews
import com.callmeste.planner.MainActivity
import com.callmeste.planner.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

private const val TAG = "PlannerWidget"
private const val CHIAVE_EVENTO = "widget_countdown_evento_"
private const val CHIAVE_TITOLO = "widget_countdown_titolo_"
private const val CHIAVE_DATA = "widget_countdown_data_"

/** La scelta di un countdown: evento (per il tocco), nome, data ISO. */
data class CountdownScelto(
    val eventoId: String,
    val titolo: String,
    val data: String,
)

internal fun countdownScelto(prefs: SharedPreferences, id: Int): CountdownScelto? {
    val evento = prefs.getString("$CHIAVE_EVENTO$id", null)?.takeIf { it.isNotEmpty() }
        ?: return null
    val data = prefs.getString("$CHIAVE_DATA$id", null)
        ?.takeIf { Regex("\\d{4}-\\d{2}-\\d{2}").matches(it) }
        ?: return null
    return CountdownScelto(
        eventoId = evento,
        titolo = prefs.getString("$CHIAVE_TITOLO$id", null)?.ifEmpty { null } ?: "Evento",
        data = data,
    )
}

internal fun pulisciCountdown(prefs: SharedPreferences, id: Int) {
    prefs.edit()
        .remove("$CHIAVE_EVENTO$id")
        .remove("$CHIAVE_TITOLO$id")
        .remove("$CHIAVE_DATA$id")
        .apply()
}

/**
 * Il countdown 2x2: nome, numero grande, data sotto. Il tocco riapre il
 * selettore dell'evento; il tocco sulla data apre l'evento. Senza scelta, il
 * Â«+Â» e Â«Scegli eventoÂ».
 */
internal object CountdownRenderer {

    fun disegna(
        context: Context,
        prefs: SharedPreferences,
        appWidgetId: Int,
    ): RemoteViews {
        val colori = WidgetKit.colori(context, prefs)
        val vista = RemoteViews(context.packageName, R.layout.widget_countdown)
        vista.setInt(R.id.countdown_radice, "setBackgroundColor", colori.sfondo)
        val (larghezza, altezza) = WidgetMeseNuovoRenderer.misura(context, appWidgetId, 150, 150)
        val interno = larghezza - 20
        val spazioHero = (altezza - 64).coerceAtLeast(1)
        val selettore = WidgetKit.apriCountdown(context, appWidgetId)
        val scelto = countdownScelto(prefs, appWidgetId)

        fun testo(id: Int, valore: String, sp: Float, colore: Int, altezzaDp: Int) {
            WidgetText.scrivi(context, vista, id, valore, sp, WidgetText.SEMIBOLD,
                colore, interno, altezzaDp, Paint.Align.CENTER)
            vista.setContentDescription(id, valore)
        }

        testo(R.id.countdown_titolo, scelto?.titolo ?: "Countdown", 13.5f, colori.testo, 22)
        WidgetKit.setVisibile(vista, R.id.countdown_numero, scelto != null)
        WidgetKit.setVisibile(vista, R.id.countdown_piu, scelto == null)
        if (scelto == null) {
            vista.setImageViewBitmap(R.id.countdown_piu, WidgetMeseNuovoRenderer.piu(context, 30, colori))
            testo(R.id.countdown_sotto, "Scegli evento", 11.5f, colori.tenue, 20)
            vista.setOnClickPendingIntent(R.id.countdown_sotto, selettore)
            vista.setOnClickPendingIntent(R.id.countdown_radice, selettore)
            return vista
        }

        val mancanti = WidgetKit.giorniTra(WidgetPayload.dataOggi(prefs), scelto.data)
        val numero = when (mancanti) {
            0 -> "Oggi"
            1 -> "Domani"
            in 2..Int.MAX_VALUE -> mancanti.toString()
            else -> "Concluso"
        }
        val etichetta = WidgetKit.etichettaBreve(scelto.data)
        val sotto = when {
            mancanti > 1 -> "giorni · $etichetta"
            mancanti < 0 -> "il $etichetta"
            else -> etichetta
        }
        val dimensione = if (mancanti > 1) minOf(54f, spazioHero * 0.84f, interno / (numero.length * 0.66f))
            .coerceAtLeast(10f) else 20f
        testo(R.id.countdown_numero, numero, dimensione, colori.accento, spazioHero)
        testo(R.id.countdown_sotto, sotto, 11.5f, colori.tenue, 20)

        vista.setOnClickPendingIntent(R.id.countdown_radice, selettore)
        vista.setOnClickPendingIntent(
            R.id.countdown_sotto,
            HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse(
                    "planner://apri?tipo=evento" +
                        "&id=${Uri.encode(scelto.eventoId)}&giorno=${scelto.data}",
                ),
            ),
        )
        return vista
    }
}

/** Il sesto widget: il countdown di un evento scelto, per singola istanza. */
class CountdownWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        if (appWidgetIds.isNotEmpty()) WidgetDayRefresh.scheduleMidnight(context)
        for (id in appWidgetIds) aggiorna(context, appWidgetManager, widgetData, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        aggiorna(
            context,
            appWidgetManager,
            HomeWidgetPlugin.getData(context),
            appWidgetId,
        )
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val prefs = HomeWidgetPlugin.getData(context)
        for (id in appWidgetIds) pulisciCountdown(prefs, id)
    }

    private fun aggiorna(
        context: Context,
        manager: AppWidgetManager,
        prefs: SharedPreferences,
        id: Int,
    ) {
        val vista = CountdownRenderer.disegna(context, prefs, id)
        try {
            vista.apply(context, null)
        } catch (errore: Exception) {
            Log.e(TAG, "countdown non applicato (id $id)", errore)
        }
        manager.updateAppWidget(id, vista)
    }
}
