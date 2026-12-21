package com.callmeste.planner.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Paint
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.callmeste.planner.MainActivity
import com.callmeste.planner.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Â«Eventi di oggiÂ» 2x2: testata fissa e lista **scorribile** con una collection
 * Android vera. La lista non Ã¨ una LinearLayout travestita: Ã¨ un `ListView`
 * alimentato da [EventiWidgetService], quindi lo swipe verticale funziona.
 */
class EventiWidgetProvider : HomeWidgetProvider() {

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
        newOptions: Bundle,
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
        for (id in appWidgetIds) WidgetKit.pulisciOpzioni(prefs, id)
    }

    fun aggiorna(
        context: Context,
        manager: AppWidgetManager,
        prefs: SharedPreferences,
        id: Int,
    ) {
        val colori = WidgetKit.colori(context, prefs)
        val oggi = WidgetPayload.dataOggi(prefs)
        val giorno = WidgetPayload.leggiGiorno(prefs, oggi)
        val todoMode = WidgetKit.todoMode(prefs, id)
        val tutto = giorno?.righe.orEmpty()
        val eventiRighe = tutto.filter { !it.isTodo }
        val todoRighe = tutto.filter { it.isTodo }
        val barraInAlto = todoMode == TodoMode.COMPATTI
        val aperto = WidgetKit.todoAperto(prefs, id) && todoRighe.isNotEmpty()
        val righe = when {
            barraInAlto && aperto -> todoRighe
            barraInAlto || todoMode == TodoMode.NESSUNO -> eventiRighe
            else -> tutto
        }

        val vista = RemoteViews(context.packageName, R.layout.widget_eventi)
        vista.setInt(R.id.eventi_radice, "setBackgroundColor", colori.sfondo)
        val (larghezza, _) = WidgetMeseNuovoRenderer.misura(context, id, 150, 150)
        val interno = larghezza - 20
        val titoloOggi = "OGGI · ${WidgetKit.etichettaBreve(oggi).uppercase(java.util.Locale.ITALIAN)}"
        WidgetText.scrivi(
            context, vista, R.id.eventi_etichetta, titoloOggi, 12f, WidgetText.SEMIBOLD,
            colori.accento, (interno - 26).coerceAtLeast(1), 24, spaziatura = 0.05f,
        )
        vista.setContentDescription(R.id.eventi_etichetta, titoloOggi)
        vista.setOnClickPendingIntent(
            R.id.eventi_etichetta,
            WidgetKit.apriGiorno(context, oggi),
        )
        vista.setImageViewBitmap(R.id.eventi_nuovo, WidgetMeseNuovoRenderer.piu(context, 20, colori))
        vista.setOnClickPendingIntent(R.id.eventi_nuovo, WidgetKit.nuovoEvento(context, oggi))
        WidgetKit.setVisibile(vista, R.id.eventi_conteggi, false)
        WidgetKit.setVisibile(vista, R.id.eventi_todo_barra, barraInAlto)
        if (barraInAlto) {
            val azione = if (todoRighe.isEmpty()) null else if (aperto) "Nascondi" else "Mostra"
            vista.setImageViewBitmap(
                R.id.eventi_todo_barra,
                WidgetMeseNuovoRenderer.barraTodo(
                    context, interno, todoRighe.size, azione, aperto,
                    colori, WidgetKit.bordo(context, prefs),
                    altezzaDp = 24,
                    titoloBase = "To do",
                    mostraTestoAzione = false,
                ),
            )
            vista.setContentDescription(
                R.id.eventi_todo_barra,
                if (todoRighe.isEmpty()) "To do del giorno: 0" else "${azione ?: "Mostra"} To do del giorno (${todoRighe.size})",
            )
            vista.setOnClickPendingIntent(
                R.id.eventi_todo_barra,
                if (todoRighe.isEmpty()) WidgetKit.apriGiorno(context, oggi)
                else WidgetMeseNuovoRenderer.pendenteTodo(context, id, WidgetMeseRenderer.Variante.MESE_2X2),
            )
        }

        if (righe.isEmpty()) {
            WidgetKit.setVisibile(vista, R.id.eventi_lista, false)
            WidgetKit.setVisibile(vista, R.id.eventi_vuoto, true)
            val messaggio = if (giorno == null) context.getString(R.string.widget_aggiorna)
            else "Non ci sono eventi"
            WidgetText.scrivi(context, vista, R.id.eventi_piu, "+", 20f, WidgetText.MEDIO,
                colori.accento, interno, 24, Paint.Align.CENTER)
            vista.setContentDescription(R.id.eventi_piu, context.getString(R.string.widget_aggiungi_evento))
            WidgetText.scrivi(context, vista, R.id.eventi_vuoto_testo, messaggio, 11.5f, WidgetText.MEDIO,
                colori.tenue, interno, 20, Paint.Align.CENTER)
            vista.setContentDescription(R.id.eventi_vuoto, messaggio)
            val click = if (giorno == null) {
                WidgetKit.apriGiorno(context, oggi)
            } else {
                WidgetKit.nuovoEvento(context, oggi)
            }
            vista.setOnClickPendingIntent(R.id.eventi_vuoto, click)
            vista.setOnClickPendingIntent(R.id.eventi_radice, click)
        } else {
            WidgetKit.setVisibile(vista, R.id.eventi_lista, true)
            WidgetKit.setVisibile(vista, R.id.eventi_vuoto, false)
            vista.setViewPadding(R.id.eventi_lista, 0, 0, 0, 0)
            val adapter = Intent(context, EventiWidgetService::class.java).apply {
                putExtra(EventiWidgetService.EXTRA_ID, id)
            }
            vista.setRemoteAdapter(R.id.eventi_lista, adapter)
            vista.setOnClickPendingIntent(
                R.id.eventi_radice,
                WidgetKit.apriGiorno(context, oggi),
            )
        }

        try {
            vista.apply(context, null)
        } catch (errore: Exception) {
            android.util.Log.e("PlannerWidget", "eventi non applicati (id $id)", errore)
        }
        manager.updateAppWidget(id, vista)
        if (righe.isNotEmpty()) {
            manager.notifyAppWidgetViewDataChanged(id, R.id.eventi_lista)
        }
    }
}

/**
 * La collection: legge lo stesso pacchetto degli altri widget e costruisce una
 * riga per ogni evento/todo. Il click sulla riga porta all'elemento; il tocco
 * sul todo non Ã¨ una spunta (la spunta vive nel 4x4, dove c'Ã¨ spazio).
 */
class EventiWidgetService : RemoteViewsService() {
    companion object {
        const val EXTRA_ID = "appWidgetId"
    }

    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        EventiWidgetFactory(applicationContext, intent.getIntExtra(EXTRA_ID, -1))
}

private class EventiWidgetFactory(
    private val context: Context,
    private val appWidgetId: Int,
) : RemoteViewsService.RemoteViewsFactory {

    private var righe: List<WidgetRow> = emptyList()
    private var giorno: String = WidgetPayload.dataOggi()
    private var todoMode: TodoMode = TodoMode.NESSUNO
    private var notte: Boolean = false
    private var colori: WidgetKit.Colori = WidgetKit.Colori(
        sfondo = android.graphics.Color.WHITE,
        superficie = android.graphics.Color.WHITE,
        testo = android.graphics.Color.BLACK,
        tenue = android.graphics.Color.DKGRAY,
        accento = android.graphics.Color.BLACK,
    )

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        val prefs = HomeWidgetPlugin.getData(context)
        notte = WidgetKit.isNotte(context)
        colori = WidgetKit.colori(context, prefs)
        giorno = WidgetPayload.dataOggi(prefs)
        val pubblicato = WidgetPayload.leggiGiorno(prefs, giorno)
        todoMode = WidgetKit.todoMode(prefs, appWidgetId)
        val tutte = pubblicato?.righe.orEmpty()
        val todo = tutte.filter { it.isTodo }
        val aperto = WidgetKit.todoAperto(prefs, appWidgetId) && todo.isNotEmpty()
        righe = when {
            todoMode == TodoMode.COMPATTI && aperto -> todo
            todoMode == TodoMode.COMPATTI || todoMode == TodoMode.NESSUNO ->
                tutte.filter { !it.isTodo }
            else -> tutte
        }
    }

    override fun onDestroy() {
        righe = emptyList()
    }

    override fun getCount(): Int = righe.size

    override fun getViewAt(position: Int): RemoteViews? {
        val riga = righe.getOrNull(position) ?: return null
        val colore = WidgetKit.coloreRiga(riga, notte, colori.tenue)
        val (larghezza, _) = WidgetMeseNuovoRenderer.misura(context, appWidgetId, 150, 150)
        val interno = larghezza - 20

        if (todoMode == TodoMode.COMPATTI && riga.isTodo) {
            val compatto = RemoteViews(
                context.packageName,
                R.layout.widget_eventi_riga_compatta,
            )
            compatto.setViewVisibility(R.id.evento_riga_barra, View.GONE)
            WidgetText.scrivi(context, compatto, R.id.evento_riga_titolo, riga.titolo, 12.5f,
                WidgetText.SEMIBOLD, colori.testo, interno - 20, 22)
            compatto.setContentDescription(R.id.evento_riga_radice, riga.titolo)
            compatto.setViewVisibility(R.id.evento_riga_todo, View.VISIBLE)
            compatto.setImageViewResource(
                R.id.evento_riga_todo,
                if (riga.fatto) R.drawable.widget_spunta_fatta else R.drawable.widget_spunta_vuota,
            )
            compatto.setInt(R.id.evento_riga_todo, "setColorFilter", colore)
            compatto.setOnClickPendingIntent(
                R.id.evento_riga_radice,
                WidgetKit.apriElemento(context, riga.tipo, riga.id, giorno),
            )
            return compatto
        }

        val vista = RemoteViews(context.packageName, R.layout.widget_eventi_riga)
        vista.setInt(R.id.evento_riga_barra, "setBackgroundColor", colore)
        val ora = riga.ora.ifBlank { if (riga.isTodo) "oggi" else "" }
        WidgetText.scrivi(context, vista, R.id.evento_riga_titolo, riga.titolo, 12.5f,
            WidgetText.SEMIBOLD, colori.testo,
            interno - (if (riga.isTodo) 20 else 9) - (if (ora.isBlank()) 0 else 42), 22)
        if (ora.isNotBlank()) {
            WidgetText.scrivi(context, vista, R.id.evento_riga_ora, ora, 11f,
                WidgetText.MEDIO, colori.tenue, 42, 18)
        }
        vista.setContentDescription(R.id.evento_riga_radice,
            listOf(ora, riga.titolo).filter { it.isNotBlank() }.joinToString(", "))
        WidgetKit.setVisibile(vista, R.id.evento_riga_ora, ora.isNotBlank())
        WidgetKit.setVisibile(vista, R.id.evento_riga_barra, !riga.isTodo)
        WidgetKit.setVisibile(vista, R.id.evento_riga_todo, riga.isTodo)
        if (riga.isTodo) {
            vista.setImageViewResource(R.id.evento_riga_todo,
                if (riga.fatto) R.drawable.widget_spunta_fatta else R.drawable.widget_spunta_vuota)
            vista.setInt(R.id.evento_riga_todo, "setColorFilter", colore)
        }
        vista.setOnClickPendingIntent(
            R.id.evento_riga_radice,
            WidgetKit.apriElemento(context, riga.tipo, riga.id, giorno),
        )
        return vista
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 2

    override fun getItemId(position: Int): Long =
        righe.getOrNull(position)?.id?.hashCode()?.toLong() ?: position.toLong()

    override fun hasStableIds(): Boolean = true
}

