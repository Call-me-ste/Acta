package com.callmeste.planner.widget

internal object WidgetVerticalSpace {
    const val SETTIMANE = 6
    const val CELLE = SETTIMANE * 7

    fun righe(spazio: Int, altezzaRiga: Int, massimo: Int): Int =
        (spazio.coerceAtLeast(0) / altezzaRiga).coerceAtMost(massimo)

    fun margineCentrato(spazio: Int, altezzaContenuto: Int): Int =
        ((spazio - altezzaContenuto) / 2).coerceAtLeast(0)

    fun meseCompleto(mese: WidgetMese): WidgetMese {
        val ultima = mese.giorni.lastOrNull()?.data ?: return mese
        if (mese.giorni.size >= CELLE) return mese
        val extra = (1..(CELLE - mese.giorni.size)).map { offset ->
            val data = WidgetPayload.dataDopo(ultima, offset)
            WidgetMeseGiorno(data, data.takeLast(2).toInt(), true, 0, emptyList(), false)
        }
        return mese.copy(giorni = mese.giorni + extra)
    }
}
