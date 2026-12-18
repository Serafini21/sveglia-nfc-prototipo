package com.svegliatag.alba

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Passi della configurazione guidata su Android (niente pagina sulla scadenza: l'APK non scade). */
@Suppress("EnumEntryName")
enum class PassoGuida { benvenuto, permessi, tag, casa, mattina, prova, pronto }

private val BORDO_FATTO = Color(0xFF1F4A36)
private val BORDO_DA_FINIRE = Color(0xFF5A4520)

/** Obbligatori: Notifiche (0) e Sveglie e promemoria (2) di Telefono.controlli. Senza, Alba non può suonare. */
fun permessiObbligatori(controlli: List<Telefono.Controllo>) = controlli[0].ok && controlli[2].ok

/**
 * Configurazione guidata (canvas, righe «Primo avvio»): parte da sola a ogni nuova installazione e si riapre
 * da Impostazioni o dalla scheda «Configurazione da finire» in Home. Si può saltare, tranne i permessi obbligatori.
 */
@Composable
fun GuidaView(passo: PassoGuida, dati: DatiAlba, ora: Long, activity: MainActivity) {
    val nav = LocalNav.current
    val ctx = LocalContext.current.applicationContext
    // ricontrollati ogni 5 secondi: l'utente torna dalle Impostazioni di Android
    val controlli = remember(ora / 5000) { Telefono.controlli(activity) }
    val config = Regole.configurazione(dati, permessiObbligatori(controlli))
    val passi = PassoGuida.entries
    val numero = passo.ordinal + 1
    val provaInAttesa = dati.mattine.firstOrNull { it.test && !it.conclusa }
    var notificheChieste by remember { mutableStateOf(false) }
    val chiediNotifiche = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { concesso ->
        EventLog.scrivi("Permesso notifiche: ${if (concesso) "concesso" else "negato"}")
    }

    fun vai(p: PassoGuida) { StatoUI.guida.value = p }
    fun fine() {
        EventLog.scrivi(if (passo == PassoGuida.pronto) "Configurazione guidata finita" else "Configurazione guidata saltata al passo $numero")
        StatoUI.guida.value = null
        StatoUI.esegui({ Store.modifica { it.copy(impostazioni = it.impostazioni.copy(guidaFinita = true)) }; null })
    }
    fun avanti() { if (numero < passi.size) vai(passi[numero]) else fine() }

    // la prima volta chiede il permesso notifiche; se negato, Android non lo richiede più: resta la sua pagina
    fun attiva(i: Int) {
        val daChiedere = i == 0 && activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        if (daChiedere && !notificheChieste) {
            notificheChieste = true
            chiediNotifiche.launch(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            Telefono.apri(activity, controlli[i].intent)
        }
    }

    fun avviaProva() {
        val s = Regole.svegliaTest("Prova generale", 2 * MINUTO, dati.impostazioni.test, progressiva = false)
        StatoUI.esegui({ Motore.salva(ctx, s) }) { r ->
            if (r.ok) {
                EventLog.scrivi("Configurazione guidata: prova generale alle ${Formati.ora(s.dataUnaTantum ?: adesso())}")
                avanti()
            }
        }
    }

    BackHandler(enabled = passo != PassoGuida.benvenuto) { vai(passi[passo.ordinal - 1]) }

    val saltabile = passo != PassoGuida.benvenuto && passo != PassoGuida.permessi && passo != PassoGuida.pronto
    val (icona: Painter?, titolo: String, testo: String) = when (passo) {
        PassoGuida.benvenuto -> Triple(rememberVectorPainter(Icons.Filled.Star), "Benvenuto in Alba",
            "La sveglia che si spegne solo con il tag, lontano dal letto. Prepariamola insieme: ci vogliono circa 5 minuti.")
        // cinque righe: niente icona grande, se no il pulsante esce dallo schermo
        PassoGuida.permessi -> Triple(null, "Permessi",
            "Ogni voce apre la sua pagina nelle Impostazioni di Android: attivala e torna qui.")
        PassoGuida.tag -> Triple(painterResource(R.drawable.ic_nfc), "Il tag",
            "Il tag spegne la sveglia. Su Android lo legge Alba direttamente: niente Comandi Rapidi.")
        PassoGuida.casa -> Triple(rememberVectorPainter(Icons.Filled.LocationOn), "La posizione di casa",
            "Se una mattina dormi fuori, Alba se ne accorge e non ti toglie la serie.")
        PassoGuida.mattina -> Triple(rememberVectorPainter(Icons.Filled.Notifications), "Come funziona la mattina",
            "Quattro cose da sapere prima della prima sveglia.")
        PassoGuida.prova -> Triple(rememberVectorPainter(Icons.Filled.PlayArrow), "Prova generale",
            "Il modo più sicuro per sapere che domattina tutto funziona: tag, suoneria e telefono.")
        PassoGuida.pronto -> Triple(rememberVectorPainter(Icons.Filled.CheckCircle), "Tutto pronto",
            "Ecco cosa hai sistemato. Se manca qualcosa, Alba te lo ricorda nella schermata delle sveglie.")
    }

    Column(
        // senza, i tocchi negli spazi vuoti passano alla Home nascosta sotto
        Modifier.fillMaxSize().pointerInput(Unit) {}.background(Tema.sfondo).statusBarsPadding().navigationBarsPadding()
            .padding(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 12.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Row(Modifier.weight(1f).semantics(mergeDescendants = true) { contentDescription = "Passo $numero di ${passi.size}" },
                horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                passi.forEach { p ->
                    Box(Modifier.weight(1f).height(4.dp).clip(RoundedCornerShape(2.dp))
                            .background(if (p.ordinal < numero) Tema.ambra else Tema.bordo))
                }
            }
            Text("$numero di ${passi.size}", style = inter(13, colore = Tema.testo2))
            if (saltabile) {
                Box(Modifier.heightIn(min = 44.dp).clickable(role = Role.Button) { fine() }.padding(horizontal = 4.dp),
                    contentAlignment = Alignment.Center) { Text("Salta", style = inter(15, colore = Tema.testo2)) }
            } else {
                Spacer(Modifier.height(44.dp))
            }
        }

        // ogni passo riparte dall'alto
        val scorrimento = remember(passo) { ScrollState(0) }
        Column(Modifier.weight(1f).verticalScroll(scorrimento), verticalArrangement = Arrangement.spacedBy(18.dp)) {
            if (icona != null) {
                Box(Modifier.size(64.dp).clip(RoundedCornerShape(20.dp)).background(Tema.ambraTenue), contentAlignment = Alignment.Center) {
                    Icon(icona, null, tint = Tema.ambra, modifier = Modifier.size(32.dp))
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(titolo, style = grotesk(30, FontWeight.Bold), modifier = Modifier.semantics { heading() })
                Text(testo, style = inter(16, colore = Tema.testoChiaro))
            }
            when (passo) {
                PassoGuida.benvenuto -> Elenco(
                    "Permessi" to "Le sveglie, le notifiche e la batteria",
                    "Il tag" to "Lo registri e lo metti lontano dal letto",
                    "La posizione di casa" to "Per le mattine in cui dormi fuori",
                    "Una prova di 2 minuti" to "Consigliata, per vedere che tutto funziona",
                )
                PassoGuida.permessi -> {
                    val icone = listOf(rememberVectorPainter(Icons.Filled.Notifications), rememberVectorPainter(Icons.Filled.Info),
                                       rememberVectorPainter(Icons.Filled.DateRange), rememberVectorPainter(Icons.Filled.Settings),
                                       painterResource(R.drawable.ic_nfc))
                    Column(Modifier.riquadro(margine = 0.dp)) {
                        controlli.forEachIndexed { i, c ->
                            if (i > 0) HorizontalDivider(color = Tema.bordo)
                            RigaPermesso(icone[i], c, obbligatorio = i == 0 || i == 2) { attiva(i) }
                        }
                    }
                    Nota("Notifiche e Sveglie e promemoria sono obbligatori: senza, Alba non può suonare. Gli altri li puoi attivare anche dopo.")
                }
                PassoGuida.tag -> {
                    Elenco(
                        "Dai un nome al tag" to "Per esempio «Bagno» o «Cucina»",
                        "Appoggialo al retro del telefono" to "Con Alba aperta e il telefono sbloccato, al centro del retro",
                        "Mettilo lontano dal letto" to "Così la mattina devi alzarti per spegnere",
                    )
                    dati.tag.lastOrNull { it.ultimaScansione != null }?.let { Fatto("Tag «${it.nome}» pronto: prova riuscita") }
                }
                PassoGuida.casa -> {
                    Column(Modifier.riquadro(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("La prima posizione vale subito.", style = inter(14, FontWeight.Bold))
                        Text("Se poi la cambi, la nuova vale dopo 12 ore: così non si può spostare la sera per spegnere la mattina dopo senza alzarsi.",
                             style = inter(14, colore = Tema.testoChiaro))
                        Text("Alba la usa solo per sapere se sei a casa quando suona la sveglia. Non la condivide con nessuno.",
                             style = inter(14, colore = Tema.testoChiaro))
                    }
                    dati.impostazioni.casa?.let { c ->
                        Fatto(if (c.dal <= ora) "Casa salvata: vale da subito"
                              else "Casa salvata: vale dal ${Formati.giornoBreve(c.dal)} alle ${Formati.ora(c.dal)}")
                    }
                }
                PassoGuida.mattina -> Elenco(
                    "Suona la sveglia" to "Stop la zittisce solo per poco: le sveglie continuano finché non usi il tag.",
                    "Alzati e vai al tag" to "Per spegnerla davvero apri Alba e appoggia il tag al retro del telefono.",
                    "Guadagni punti" to "Più sei veloce, più punti. Ogni mattina riuscita allunga la serie.",
                    "Se il tag non va" to "C'è Emergency: scrivi la frase e la sveglia si ferma, ma la serie si azzera.",
                )
                PassoGuida.prova -> {
                    Column(Modifier.riquadro(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Pastiglia("Consigliata", Tema.ambra, Tema.ambraTenue)
                        Text("2:00", style = grotesk(44))
                        Text(provaInAttesa?.let { "Prova alle ${Formati.ora(it.orario)}: tieni il tag a portata di mano e spegnila come una mattina vera." }
                                 ?: "Tra 2 minuti suona una sveglia di prova. Spegnila con il tag, come una mattina vera. Non conta nelle statistiche.",
                             style = inter(14, colore = Tema.testoChiaro))
                    }
                    if (config.prova) Fatto("Prova generale riuscita")
                }
                PassoGuida.pronto -> {
                    Column(Modifier.riquadro(margine = 0.dp)) {
                        RigaRiepilogo("Permessi", config.permessi, "Manca: attivali") { vai(PassoGuida.permessi) }
                        HorizontalDivider(color = Tema.bordo)
                        RigaRiepilogo("Il tag", config.tag, "Manca: configuralo") { vai(PassoGuida.tag) }
                        HorizontalDivider(color = Tema.bordo)
                        RigaRiepilogo("Posizione di casa", config.casa, "Manca: impostala") { vai(PassoGuida.casa) }
                        HorizontalDivider(color = Tema.bordo)
                        RigaRiepilogo("Prova generale", config.prova,
                                      provaInAttesa?.let { "Alle ${Formati.ora(it.orario)}" } ?: "Non fatta · consigliata") { vai(PassoGuida.prova) }
                    }
                    Nota("Puoi rivedere tutto quando vuoi in Impostazioni › Rivedi la configurazione guidata.")
                }
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            when (passo) {
                PassoGuida.benvenuto -> {
                    PulsantePrincipale("Iniziamo", altezza = 56.dp) { avanti() }
                    Collegamento("Salta per ora") { fine() }
                }
                PassoGuida.permessi ->
                    if (config.permessi) PulsantePrincipale("Continua", altezza = 56.dp) { avanti() }
                    else Spento("Consenti prima i permessi obbligatori")
                PassoGuida.tag ->
                    if (config.tag) PulsantePrincipale("Continua", altezza = 56.dp) { avanti() }
                    else {
                        PulsantePrincipale("Configura il tag", altezza = 56.dp) { nav.apri(Pagina.NuovoTag) }
                        Collegamento("Non ho ancora un tag") { avanti() }
                    }
                PassoGuida.casa ->
                    if (config.casa) PulsantePrincipale("Continua", altezza = 56.dp) { avanti() }
                    else {
                        PulsantePrincipale("Sono a casa: salva la posizione", altezza = 56.dp) { nav.apri(Pagina.Casa) }
                        Collegamento("Non sono a casa adesso") { avanti() }
                    }
                PassoGuida.mattina -> PulsantePrincipale("Ho capito", altezza = 56.dp) { avanti() }
                PassoGuida.prova ->
                    if (config.prova || provaInAttesa != null) PulsantePrincipale("Continua", altezza = 56.dp) { avanti() }
                    else {
                        if (config.permessi && config.tag) PulsantePrincipale("Avvia la prova", altezza = 56.dp) { avviaProva() }
                        else Spento(if (config.permessi) "Prima configura il tag" else "Prima attiva i permessi obbligatori")
                        Collegamento("La faccio più tardi") { avanti() }
                    }
                PassoGuida.pronto -> PulsantePrincipale("Vai alle sveglie", altezza = 56.dp) { fine() }
            }
        }
    }
}

/** Scheda in Home quando la guida è stata saltata o finita con qualcosa che manca. */
@Composable
fun ConfigurazioneDaFinire(config: Regole.Configurazione, mancano: String) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Tema.ambraTenue)
            .border(1.dp, BORDO_DA_FINIRE, RoundedCornerShape(18.dp)).padding(start = 16.dp, end = 0.dp, top = 8.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(Icons.Filled.Info, null, tint = Tema.ambra)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text("Configurazione da finire", style = inter(15, FontWeight.Bold))
            Text(mancano, style = inter(13, colore = Tema.testoChiaro))
        }
        Box(
            Modifier.heightIn(min = 44.dp).clickable(role = Role.Button) {
                StatoUI.guida.value = when {
                    !config.tag -> PassoGuida.tag
                    !config.casa -> PassoGuida.casa
                    else -> PassoGuida.prova
                }
            }.padding(horizontal = 8.dp),
            contentAlignment = Alignment.Center,
        ) { Text("Continua", style = inter(15, FontWeight.Bold, Tema.ambra)) }
        IconButton({
            StatoUI.esegui({
                Store.modifica { it.copy(impostazioni = it.impostazioni.copy(schedaDaFinireChiusa = true)) }
                EventLog.scrivi("Scheda «Configurazione da finire» chiusa")
                null
            })
        }) { Icon(Icons.Filled.Close, "Chiudi", tint = Tema.testo2) }
    }
}

/** Riquadro con bordo delle schermate della guida. */
private fun Modifier.riquadro(sfondo: Color = Tema.superficie, bordo: Color = Tema.bordo, margine: Dp = 16.dp) =
    fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(sfondo).border(1.dp, bordo, RoundedCornerShape(18.dp)).padding(margine)

@Composable
private fun Elenco(vararg voci: Pair<String, String>) {
    Column(Modifier.riquadro(), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        voci.forEachIndexed { i, (titolo, descrizione) ->
            Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(Modifier.size(26.dp).clip(CircleShape).background(Tema.superficie2), contentAlignment = Alignment.Center) {
                    Text("${i + 1}", style = inter(13, FontWeight.Bold, Tema.ambra))
                }
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(titolo, style = inter(15, FontWeight.SemiBold))
                    Text(descrizione, style = inter(13, colore = Tema.testo2))
                }
            }
        }
    }
}

@Composable
private fun RigaPermesso(icona: Painter, c: Telefono.Controllo, obbligatorio: Boolean, attiva: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 64.dp).padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(icona, null, tint = Tema.testoChiaro, modifier = Modifier.size(22.dp))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(c.titolo, style = inter(16, FontWeight.SemiBold), modifier = Modifier.weight(1f, fill = false))
                if (obbligatorio) Pastiglia("obbligatorio", Tema.ambra, Tema.ambraTenue)
            }
            Text(c.spiegazione, style = inter(13, colore = Tema.testo2))
        }
        if (c.ok) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Icon(Icons.Filled.Check, null, tint = Tema.successo, modifier = Modifier.size(16.dp))
                Text("Attivo", style = inter(14, FontWeight.SemiBold, Tema.successo))
            }
        } else {
            Box(
                Modifier.heightIn(min = 44.dp).clip(RoundedCornerShape(12.dp)).background(Tema.superficie2)
                    .clickable(role = Role.Button, onClickLabel = "Attiva ${c.titolo}", onClick = attiva).padding(horizontal = 14.dp),
                contentAlignment = Alignment.Center,
            ) { Text("Attiva", style = inter(14, FontWeight.Bold, Tema.ambra)) }
        }
    }
}

@Composable
private fun RigaRiepilogo(testo: String, fatto: Boolean, manca: String, vai: () -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(testo, style = inter(15), modifier = Modifier.weight(1f))
        if (fatto) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Icon(Icons.Filled.Check, null, tint = Tema.successo, modifier = Modifier.size(16.dp))
                Text("Fatto", style = inter(14, FontWeight.SemiBold, Tema.successo))
            }
        } else {
            Box(Modifier.heightIn(min = 44.dp).clickable(role = Role.Button, onClick = vai), contentAlignment = Alignment.Center) {
                Text(manca, style = inter(14, FontWeight.SemiBold, Tema.ambra))
            }
        }
    }
}

@Composable
private fun Fatto(testo: String) {
    Row(Modifier.riquadro(Tema.successoFondo, BORDO_FATTO), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(Icons.Filled.CheckCircle, null, tint = Tema.successo)
        Text(testo, style = inter(15, FontWeight.SemiBold))
    }
}

@Composable
private fun Nota(testo: String) {
    Text(testo, style = inter(13, colore = Tema.testo2), modifier = Modifier.padding(horizontal = 4.dp))
}

@Composable
private fun Collegamento(testo: String, onClick: () -> Unit) {
    Box(Modifier.fillMaxWidth().heightIn(min = 44.dp).clickable(role = Role.Button, onClick = onClick), contentAlignment = Alignment.Center) {
        Text(testo, style = inter(15, FontWeight.SemiBold, Tema.ambra))
    }
}

@Composable
private fun Spento(testo: String) {
    Box(Modifier.fillMaxWidth().heightIn(min = 56.dp).clip(RoundedCornerShape(18.dp)).background(Tema.superficie2).padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center) {
        Text(testo, style = inter(16, FontWeight.SemiBold, Tema.testo3), textAlign = TextAlign.Center)
    }
}
