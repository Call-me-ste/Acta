package com.callmeste.planner.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.assertFalse
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

/**
 * Le cose dei widget che si possono provare senza telefono: date, etichette e
 * chiavi del mese. La geometria delle griglie è affidata ai layout e alla prova
 * sul launcher; qui si bloccano i calcoli che, se sbagliati, darebbero un widget
 * silenziosamente sbagliato (un mese «2026-00», un countdown di un giorno).
 */
class WidgetMeseTest {
    @Test
    fun `la lista libera la riga alla fine dell evento o della spunta`() {
        fun riga(id: String, tipo: String, fine: Long = 0, fatto: Boolean = false) =
            WidgetRow(id, tipo, id, "", "", "", false, fatto, "", false, fine)
        val giorno = WidgetGiorno(
            "2026-12-11", "Oggi", "ok",
            listOf(riga("finito", "evento", 100), riga("dopo", "evento", 200),
                riga("app", "todo", fatto = true), riga("widget", "todo", 105, true),
                riga("aperto", "todo")),
            eventi = 2, todo = 3, todoFatti = 2,
        )
        val durante = giorno.visibile(100)
        assertEquals(listOf("dopo", "widget", "aperto"), durante.righe.map { it.id })
        assertEquals(1, durante.eventi)
        assertEquals(2, durante.todo)
        assertEquals(listOf("dopo", "aperto"), giorno.visibile(105).righe.map { it.id })
        assertEquals(listOf("aperto"), giorno.visibile(200).righe.map { it.id })
        assertEquals(5, giorno.righe.size)
    }

    @Test
    fun `le anteprime successive sostituiscono quelle scadute`() {
        val giorno = WidgetMeseGiorno("2026-12-11", 11, false, 4,
            (1..4).map { WidgetMeseAnteprima("Evento $it", "", "", it * 100L) }, true)
        val attuale = giorno.visibile(200)
        assertEquals(listOf("Evento 3", "Evento 4"), attuale.anteprime.map { it.titolo })
        assertEquals(2, attuale.eventi)
        assertEquals(0, giorno.visibile(400).eventi)
    }

    @Test
    fun `l agenda usa il fondo solo per le righe complete o per gli altri impegni`() {
        assertEquals(2, WidgetMeseAgenda.capacita(136, 38, 2, 2))
        assertEquals(1, WidgetMeseAgenda.capacita(136, 38, 3, 3))
        assertEquals(3, WidgetMeseAgenda.capacita(174, 38, 3, 3))
        assertEquals(2, WidgetMeseAgenda.capacita(174, 38, 50, 50))
        assertEquals(0, WidgetMeseAgenda.capacita(95, 42, 3, 3))
        assertEquals(38, WidgetMeseAgenda.altezzaRiga(0.85f))
        val testoGrande = WidgetMeseAgenda.altezzaRiga(2f)
        assertEquals(51, testoGrande)
        assertEquals(1, WidgetMeseAgenda.capacita(174, testoGrande, 3, 3))
        assertEquals(3, WidgetMeseAgenda.capacita(220, testoGrande, 3, 3))
        assertEquals(1, WidgetMeseAgenda.capacita(190, 42, 5, 1))
    }

    @Test
    fun `il calendario affiancato riempie sei righe anche a dicembre`() {
        val giorni = (0 until 35).map {
            val data = WidgetPayload.dataDopo("2026-11-30", it)
            WidgetMeseGiorno(data, data.takeLast(2).toInt(), !data.startsWith("2026-12"),
                0, emptyList(), false)
        }
        val mese = WidgetMese(2026, 12, "Dicembre", 5, giorni)
        val completato = WidgetVerticalSpace.meseCompleto(mese)
        assertEquals(42, completato.giorni.size)
        assertEquals(giorni, completato.giorni.take(35))
        assertEquals("2027-01-10", completato.giorni.last().data)
        assertTrue(completato.giorni.drop(35).all { it.fuoriMese })
        assertEquals(completato, WidgetVerticalSpace.meseCompleto(completato))
    }

    @Test
    fun `lo spazio piccolo non taglia righe e quello grande rispetta il limite`() {
        assertEquals(0, WidgetVerticalSpace.righe(41, 42, 3))
        assertEquals(2, WidgetVerticalSpace.righe(104, 42, 3))
        assertEquals(3, WidgetVerticalSpace.righe(300, 42, 3))
    }

    @Test
    fun `la selezione scade dieci minuti dopo l ultimo tocco o quando cambia giorno`() {
        val today = "2026-12-06"
        assertTrue(WidgetDayRefresh.active(today, today, 1_000L, 600_999L))
        assertFalse(WidgetDayRefresh.active(today, today, 1_000L, 601_000L))
        assertTrue(WidgetDayRefresh.active(today, today, 3_000L, 601_000L))
        assertFalse(WidgetDayRefresh.active(today, "2026-12-07", 1_000L, 2_000L))
        assertFalse(WidgetDayRefresh.active(today, today, 1_000L, 500L))
        assertFalse(WidgetDayRefresh.active(null, today, -1L, 2_000L))
    }

    @Test
    fun `la prossima mezzanotte segue il fuso anche nel giorno di ora legale`() {
        val now = Calendar.getInstance(TimeZone.getTimeZone("Europe/Rome")).apply {
            clear()
            set(2026, Calendar.MARCH, 29, 0, 0)
        }
        assertEquals(23 * 60 * 60 * 1_000L, WidgetDayRefresh.nextMidnight(now) - now.timeInMillis)
    }

    @Test
    fun `l'agenda mostra mezzanotte e mezzogiorno senza perdere i minuti`() {
        assertEquals("12:09 AM", WidgetMeseAgenda.formattaOra("00:09", false))
        assertEquals("12:09 PM", WidgetMeseAgenda.formattaOra("12:09", false))
        assertEquals("5:09 PM", WidgetMeseAgenda.formattaOra("17:09", false))
        assertEquals("17:09", WidgetMeseAgenda.formattaOra("17:09", true))
        assertEquals("", WidgetMeseAgenda.formattaOra("", false))
    }

    @Test
    fun `il countdown conta i giorni in UTC, anche attraverso l'ora legale`() {
        assertEquals(2, WidgetKit.giorniTra("2026-10-24", "2026-10-26"))
        assertEquals(0, WidgetKit.giorniTra("2026-10-26", "2026-10-26"))
        assertEquals(-1, WidgetKit.giorniTra("2026-10-26", "2026-10-25"))
        // 25 ottobre 2026 è il cambio d'ora in Italia: in UTC restano 2 giorni.
        assertEquals(2, WidgetKit.giorniTra("2026-10-24", "2026-10-26"))
    }

    @Test
    fun `oggi e domani hanno un'etichetta vera`() {
        assertEquals("Oggi", WidgetKit.etichettaData("2026-10-26", "2026-10-26"))
        assertEquals("Domani", WidgetKit.etichettaData("2026-10-27", "2026-10-26"))
        assertEquals("28 ott", WidgetKit.etichettaData("2026-10-28", "2026-10-26"))
        assertTrue(WidgetKit.etichettaGiorno("2026-10-26").contains("26"))
    }

    @Test
    fun `la freccia attraversa l'anno`() {
        assertEquals("2025-12", WidgetPayload.spostaMese("2026-01", -1))
        assertEquals("2027-01", WidgetPayload.spostaMese("2026-12", 1))
        assertEquals("2026-09", WidgetPayload.spostaMese("2026-09", 0))
    }

    @Test
    fun `una chiave malformata non fa saltare il widget`() {
        assertEquals("storto", WidgetPayload.spostaMese("storto", 1))
        assertEquals("2026-xx", WidgetPayload.spostaMese("2026-xx", 1))
    }

    @Test
    fun `la data e l'anno-mese si ricavano l'uno dall'altro`() {
        assertEquals("2026-09", WidgetPayload.annoMese("2026-09-24"))
        assertEquals("2026-09-01", WidgetPayload.primoDelMese("2026-09"))
    }

    @Test
    fun `l'etichetta del mese e' in italiano`() {
        assertEquals("settembre 2026", WidgetPayload.etichettaMese("2026-09"))
        assertEquals("gennaio 2027", WidgetPayload.etichettaMese("2027-01"))
    }

    @Test
    fun `il mese sa la propria chiave`() {
        val mese = WidgetMese(
            anno = 2026,
            mese = 9,
            etichetta = "settembre 2026",
            settimane = 5,
            giorni = emptyList(),
        )
        assertEquals("2026-09", mese.annoMese)
    }

    @Test
    fun `il piu' N e' la differenza vera, non zero per caso`() {
        val anteprime = listOf(
            WidgetMeseAnteprima("a", "#111111", "#222222"),
            WidgetMeseAnteprima("b", "#333333", "#444444"),
        )
        val giorno = WidgetMeseGiorno(
            data = "2026-09-24",
            giorno = 24,
            fuoriMese = false,
            eventi = 5,
            anteprime = anteprime,
            oggi = true,
        )
        assertEquals(3, giorno.altre)

        val vuoto = giorno.copy(eventi = 0, anteprime = emptyList())
        assertEquals(0, vuoto.altre)
    }

    @Test
    fun `todoMode unifica i widget su compatta e applica la modifica piu recente`() {
        assertEquals(TodoMode.COMPATTI, WidgetKit.parseTodoMode("compatta"))
        assertEquals(TodoMode.ESTESI, WidgetKit.parseTodoMode("pieni"))
        assertEquals(TodoMode.NESSUNO, WidgetKit.parseTodoMode("nascosta"))
        assertEquals(
            TodoMode.COMPATTI,
            WidgetKit.resolveTodoMode(null, 0L, null, 0L),
        )
        assertEquals(
            TodoMode.ESTESI,
            WidgetKit.resolveTodoMode(TodoMode.COMPATTI, 0L, TodoMode.ESTESI, 0L),
        )
        assertEquals(
            TodoMode.NESSUNO,
            WidgetKit.resolveTodoMode(TodoMode.NESSUNO, 200L, TodoMode.ESTESI, 100L),
        )
        assertEquals(
            TodoMode.ESTESI,
            WidgetKit.resolveTodoMode(TodoMode.NESSUNO, 200L, TodoMode.ESTESI, 300L),
        )
    }
}
