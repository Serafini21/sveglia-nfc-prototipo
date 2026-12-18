import MediaPlayer
import SwiftUI
import UIKit
import UserNotifications

/// Passi della configurazione guidata. «Scadenza» compare solo se Alba ha una data di scadenza.
enum PassoGuida: Int, CaseIterable {
    case benvenuto, permessi, tag, casa, mattina, prova, scadenza, pronto
}

/// Configurazione guidata (canvas, righe «Primo avvio»): parte da sola a ogni nuova installazione e si riapre
/// da Impostazioni o dalla scheda «Configurazione da finire» in Home. Si può saltare, tranne il permesso Sveglie.
struct GuidaView: View {
    @EnvironmentObject var stato: StatoApp
    @Environment(\.scenePhase) private var fase
    let passo: PassoGuida
    @State private var foglio: Foglio?
    @State private var notifiche: UNAuthorizationStatus?
    @State private var musica = MPMediaLibrary.authorizationStatus()

    enum Foglio: String, Identifiable {
        case tag, casa
        var id: String { rawValue }
    }

    private enum Permesso { case attivo, daChiedere, negato }

    private var passi: [PassoGuida] { PassoGuida.allCases.filter { $0 != .scadenza || stato.scadenza != nil } }
    private var numero: Int { (passi.firstIndex(of: passo) ?? 0) + 1 }
    private var config: Regole.Configurazione {
        Regole.configurazione(stato.dati, permessoSveglie: stato.autorizzazione == .authorized)
    }
    private var provaInAttesa: Mattina? { stato.dati.mattine.first { $0.test && !$0.conclusa } }

    var body: some View {
        VStack(spacing: 18) {
            intestazione
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let icona = testi.icona {
                        Image(systemName: icona)
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(Tema.ambra)
                            .frame(width: 64, height: 64)
                            .background(Tema.ambraTenue, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(testi.titolo)
                            .font(.grotesk(30, .bold)).tracking(-0.5)
                            .foregroundStyle(Tema.testo)
                            .accessibilityAddTraits(.isHeader)
                        Text(testi.testo)
                            .font(.inter(16)).foregroundStyle(Tema.testoChiaro)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    corpo
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .id(passo) // ogni passo riparte dall'alto
            VStack(spacing: 6) { piede }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)
        .background(Tema.sfondo.ignoresSafeArea())
        .sheet(item: $foglio) { f in
            Group {
                switch f {
                case .tag:
                    GuidaTagView()
                case .casa:
                    NavigationStack {
                        ImpostaCasaView()
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { foglio = nil } } }
                    }
                }
            }
            .environmentObject(stato)
        }
        .task { await aggiornaPermessi() }
        .onChange(of: fase) { _, nuova in
            if nuova == .active { Task { await aggiornaPermessi() } }
        }
    }

    // MARK: - Intestazione e testi

    private var intestazione: some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                ForEach(passi.indices, id: \.self) { i in
                    Capsule().fill(i < numero ? Tema.ambra : Tema.bordo).frame(height: 4)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Passo \(numero) di \(passi.count)")
            Text("\(numero) di \(passi.count)").font(.inter(13)).foregroundStyle(Tema.testo2).accessibilityHidden(true)
            // Permessi si salta solo rivedendo la guida: qui non c'è un «indietro» per uscirne
            if passo != .benvenuto && passo != .pronto && (passo != .permessi || stato.dati.impostazioni.guidaFinita == true) {
                Button("Salta") { fine() }
                    .buttonStyle(.plain)
                    .font(.inter(15)).foregroundStyle(Tema.testo2)
                    .frame(minHeight: 44)
            } else {
                Color.clear.frame(width: 1, height: 44)
            }
        }
    }

    private var testi: (icona: String?, titolo: String, testo: String) {
        switch passo {
        case .benvenuto:
            ("sunrise", "Benvenuto in Alba",
             "La sveglia che si spegne solo con il tag, lontano dal letto. Prepariamola insieme: ci vogliono circa 5 minuti.")
        case .permessi:
            ("checkmark.shield", "Permessi", "iOS ti chiederà conferma per ognuno. Puoi cambiarli quando vuoi in Impostazioni.")
        case .tag:
            ("wave.3.right", "Il tag",
             "Il tag spegne la sveglia. Alba ti guida passo passo; quando la prova riesce, qui compare la spunta.")
        case .casa:
            ("mappin.and.ellipse", "La posizione di casa", "Se una mattina dormi fuori, Alba se ne accorge e non ti toglie la serie.")
        case .mattina:
            ("alarm", "Come funziona la mattina", "Quattro cose da sapere prima della prima sveglia.")
        case .prova:
            ("play.circle", "Prova generale", "Il modo più sicuro per sapere che domattina tutto funziona: tag, suoneria e iPhone.")
        case .scadenza:
            ("calendar.badge.clock", "Scadenza e rinnovo",
             "Con l'Apple Account gratuito Alba va rinnovata ogni 7 giorni. Con SideInstaller o Sideloadly lo fa da sola.")
        case .pronto:
            ("checkmark.circle", "Tutto pronto",
             "Ecco cosa hai sistemato. Se manca qualcosa, Alba te lo ricorda nella schermata delle sveglie.")
        }
    }

    // MARK: - Contenuto dei passi

    @ViewBuilder private var corpo: some View {
        switch passo {
        case .benvenuto:
            elenco([("Permessi", "Le sveglie, le notifiche e la musica"),
                    ("Il tag", "Lo registri e lo metti lontano dal letto"),
                    ("La posizione di casa", "Per le mattine in cui dormi fuori"),
                    ("Una prova di 2 minuti", "Consigliata, per vedere che tutto funziona")])
        case .permessi:
            VStack(spacing: 0) {
                rigaPermesso("alarm", "Sveglie", "Senza questo permesso Alba non può suonare.",
                             obbligatorio: true, stato: permessoSveglie, chiedi: chiediSveglie)
                Divider().overlay(Tema.bordo)
                rigaPermesso("bell", "Notifiche", "Avviso di scadenza e promemoria «Vado a letto».",
                             stato: permessoNotifiche, chiedi: chiediNotifiche)
                Divider().overlay(Tema.bordo)
                rigaPermesso("music.note", "Apple Music", "Mette in pausa la musica quando parte la sveglia.",
                             stato: permessoMusica, chiedi: chiediMusica)
            }
            .riquadro(margine: 0)
            nota("Solo Sveglie è obbligatorio. Notifiche e Apple Music li puoi attivare anche dopo.")
        case .tag:
            elenco([("Dai un nome al tag", "Per esempio «Bagno» o «Cucina»"),
                    ("Crea l'automazione", "In Comandi Rapidi, con il nome e il codice segreto che ti mostra Alba"),
                    ("Prova il tag", "Avvicina l'iPhone al tag: se la prova riesce, è pronto")])
            if let t = stato.dati.tag.last(where: { $0.ultimaScansione != nil }) {
                fatto("Tag «\(t.nome)» pronto: prova riuscita")
            }
        case .casa:
            VStack(alignment: .leading, spacing: 8) {
                Text("La prima posizione vale subito.").font(.inter(14, .bold)).foregroundStyle(Tema.testo)
                Text("Se poi la cambi, la nuova vale dopo 12 ore: così non si può spostare la sera per spegnere la mattina dopo senza alzarsi.")
                Text("Alba la usa solo per sapere se sei a casa quando suona la sveglia. Non la condivide con nessuno.")
            }
            .font(.inter(14)).foregroundStyle(Tema.testoChiaro)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .riquadro()
            if let c = stato.dati.impostazioni.casa {
                fatto(c.dal <= Date() ? "Casa salvata: vale da subito"
                                      : "Casa salvata: vale dal \(Formati.giornoBreve(c.dal)) alle \(Formati.ora(c.dal))")
            }
        case .mattina:
            elenco([("Suona la sveglia", "Stop la zittisce solo per poco: le sveglie continuano finché non usi il tag."),
                    ("Alzati e vai al tag", "Per spegnerla davvero avvicina l'iPhone al tag."),
                    ("Guadagni punti", "Più sei veloce, più punti. Ogni mattina riuscita allunga la serie."),
                    ("Se il tag non va", "C'è Emergency: scrivi la frase e la sveglia si ferma, ma la serie si azzera.")])
        case .prova:
            VStack(alignment: .leading, spacing: 12) {
                Pastiglia(testo: "Consigliata", colore: Tema.ambra, fondo: Tema.ambraTenue)
                Text("2:00").font(.grotesk(44)).foregroundStyle(Tema.testo)
                Text(provaInAttesa.map { "Prova alle \(Formati.ora($0.orario)): tieni il tag a portata di mano e spegnila come una mattina vera." }
                     ?? "Tra 2 minuti suona una sveglia di prova. Spegnila con il tag, come una mattina vera. Non conta nelle statistiche.")
                    .font(.inter(14)).foregroundStyle(Tema.testoChiaro)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .riquadro()
            if config.prova { fatto("Prova generale riuscita") }
        case .scadenza:
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Scade").font(.inter(15)).foregroundStyle(Tema.testo2)
                    Spacer()
                    Text(testoScadenza).font(.inter(17, .bold)).foregroundStyle(Tema.testo)
                }
                Text("Alba controlla la scadenza ogni giorno e ti avvisa solo quando mancano davvero 2 giorni. Se nel frattempo l'hai già rinnovata, non ricevi niente.")
                    .font(.inter(14)).foregroundStyle(Tema.testoChiaro)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .riquadro()
        case .pronto:
            VStack(spacing: 0) {
                rigaRiepilogo("Permessi", fatto: config.permessi, manca: "Manca: consentili", vai: .permessi)
                Divider().overlay(Tema.bordo)
                rigaRiepilogo("Il tag", fatto: config.tag, manca: "Manca: configuralo", vai: .tag)
                Divider().overlay(Tema.bordo)
                rigaRiepilogo("Posizione di casa", fatto: config.casa, manca: "Manca: impostala", vai: .casa)
                Divider().overlay(Tema.bordo)
                rigaRiepilogo("Prova generale", fatto: config.prova,
                              manca: provaInAttesa.map { "Alle \(Formati.ora($0.orario))" } ?? "Non fatta · consigliata", vai: .prova)
            }
            .riquadro(margine: 0)
            nota("Puoi rivedere tutto quando vuoi in Impostazioni › Rivedi la configurazione guidata.")
        }
    }

    @ViewBuilder private var piede: some View {
        switch passo {
        case .benvenuto:
            principale("Iniziamo") { avanti() }
            secondario("Salta per ora") { fine() }
        case .permessi:
            if config.permessi { principale("Continua") { avanti() } } else { spento("Consenti prima i permessi obbligatori") }
        case .tag:
            if config.tag {
                principale("Continua") { avanti() }
            } else {
                principale("Configura il tag") { foglio = .tag }
                secondario("Non ho ancora un tag") { avanti() }
            }
        case .casa:
            if config.casa {
                principale("Continua") { avanti() }
            } else {
                principale("Sono a casa: salva la posizione") { foglio = .casa }
                secondario("Non sono a casa adesso") { avanti() }
            }
        case .mattina:
            principale("Ho capito") { avanti() }
        case .prova:
            if config.prova || provaInAttesa != nil {
                principale("Continua") { avanti() }
            } else {
                if config.permessi && config.tag {
                    principale("Avvia la prova") { avviaProva() }
                } else {
                    spento(config.permessi ? "Prima configura il tag" : "Prima consenti le sveglie")
                }
                secondario("La faccio più tardi") { avanti() }
            }
        case .scadenza:
            principale("Continua") { avanti() }
            secondario("Apri la guida al rinnovo") {
                if let url = URL(string: "https://github.com/Serafini21/sveglia-nfc-prototipo/tree/main/guida") { UIApplication.shared.open(url) }
            }
        case .pronto:
            principale("Vai alle sveglie") { fine() }
        }
    }

    private var testoScadenza: String {
        guard let s = stato.scadenza else { return "" }
        if s < Date() { return "scaduta" }
        let giorni = Int((s.timeIntervalSinceNow / 86400).rounded(.up))
        return "tra \(giorni) \(giorni == 1 ? "giorno" : "giorni") · \(Formati.giornoBreve(s))"
    }

    // MARK: - Azioni

    private func vai(_ p: PassoGuida) {
        withAnimation(.easeInOut(duration: 0.2)) { stato.guida = p }
    }

    private func avanti() {
        guard let i = passi.firstIndex(of: passo), i + 1 < passi.count else { fine(); return }
        vai(passi[i + 1])
    }

    private func fine() {
        let saltataSubito = passo == .benvenuto
        EventLog.scrivi(passo == .pronto ? "Configurazione guidata finita" : "Configurazione guidata saltata al passo \(numero)")
        withAnimation(.easeInOut(duration: 0.2)) { stato.guida = nil }
        Task {
            await Store.shared.modifica { $0.impostazioni.guidaFinita = true }
            // chi salta subito non ha visto i permessi: li chiede iOS, come prima della guida
            if saltataSubito { await stato.chiediPermessi() }
        }
    }

    /// Come la mattina di test della modalità sviluppatore: tra 2 minuti, catena breve, guardiano acceso.
    private func avviaProva() {
        let s = Regole.svegliaTest("Prova generale", tra: 120, parametri: stato.dati.impostazioni.test, progressiva: false)
        let t = s.dataUnaTantum ?? Date()
        Task {
            let r = await AlarmEngine.shared.salva(s)
            guard r.ok else { stato.avvisa(r.messaggio); return }
            Guardiano.shared.vadoALetto()
            EventLog.scrivi("Configurazione guidata: prova generale alle \(Formati.ora(t))")
            stato.avvisa("Prova alle \(Formati.ora(t)): tieni il tag a portata di mano")
            avanti()
        }
    }

    private var permessoSveglie: Permesso {
        switch stato.autorizzazione {
        case .authorized: .attivo
        case .denied: .negato
        default: .daChiedere
        }
    }

    private var permessoNotifiche: Permesso {
        switch notifiche {
        case .authorized?, .provisional?, .ephemeral?: .attivo
        case .denied?: .negato
        default: .daChiedere
        }
    }

    private var permessoMusica: Permesso {
        switch musica {
        case .authorized: .attivo
        case .denied, .restricted: .negato
        default: .daChiedere
        }
    }

    private func chiediSveglie() {
        if permessoSveglie == .negato { apriImpostazioni(); return }
        Task { stato.autorizzazione = await AlarmEngine.shared.chiediAutorizzazione() }
    }

    private func chiediNotifiche() {
        if permessoNotifiche == .negato { apriImpostazioni(); return }
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await aggiornaPermessi()
        }
    }

    private func chiediMusica() {
        if permessoMusica == .negato { apriImpostazioni(); return }
        Task {
            await Guardiano.chiediPermessoMusica()
            musica = MPMediaLibrary.authorizationStatus()
        }
    }

    private func aggiornaPermessi() async {
        notifiche = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        musica = MPMediaLibrary.authorizationStatus()
    }

    private func apriImpostazioni() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    // MARK: - Pezzi della schermata

    private func elenco(_ voci: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(voci.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(i + 1)")
                        .font(.inter(13, .bold)).foregroundStyle(Tema.ambra)
                        .frame(width: 26, height: 26)
                        .background(Tema.superficie2, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(voci[i].0).font(.inter(15, .semibold)).foregroundStyle(Tema.testo)
                        Text(voci[i].1).font(.inter(13)).foregroundStyle(Tema.testo2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .riquadro()
    }

    private func rigaPermesso(_ icona: String, _ nome: String, _ descrizione: String, obbligatorio: Bool = false,
                              stato s: Permesso, chiedi: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icona).font(.system(size: 20)).foregroundStyle(Tema.testoChiaro)
                .frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(nome).font(.inter(16, .semibold)).foregroundStyle(Tema.testo)
                    if obbligatorio { Pastiglia(testo: "obbligatorio", colore: Tema.ambra, fondo: Tema.ambraTenue) }
                }
                Text(descrizione).font(.inter(13)).foregroundStyle(Tema.testo2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if s == .attivo {
                Label("Attivo", systemImage: "checkmark")
                    .font(.inter(14, .semibold)).foregroundStyle(Tema.successo)
            } else {
                Button(s == .negato ? "Impostazioni" : "Consenti", action: chiedi)
                    .buttonStyle(.plain)
                    .font(.inter(14, .bold)).foregroundStyle(Tema.ambra)
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(Tema.superficie2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHint(s == .negato ? "Apre le Impostazioni di iOS" : "")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 64)
    }

    private func rigaRiepilogo(_ testo: String, fatto ok: Bool, manca: String, vai p: PassoGuida) -> some View {
        HStack(spacing: 10) {
            Text(testo).font(.inter(15)).foregroundStyle(Tema.testo)
            Spacer()
            if ok {
                Label("Fatto", systemImage: "checkmark").font(.inter(14, .semibold)).foregroundStyle(Tema.successo)
            } else {
                Button(manca) { vai(p) }
                    .buttonStyle(.plain)
                    .font(.inter(14, .semibold)).foregroundStyle(Tema.ambra)
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
    }

    private func fatto(_ testo: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle").font(.system(size: 22)).foregroundStyle(Tema.successo).accessibilityHidden(true)
            Text(testo).font(.inter(15, .semibold)).foregroundStyle(Tema.testo)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .riquadro(sfondo: Tema.successoFondo, bordo: Color(hex: 0x1F4A36))
    }

    private func nota(_ testo: String) -> some View {
        Text(testo).font(.inter(13)).foregroundStyle(Tema.testo2).padding(.horizontal, 4)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func principale(_ testo: String, _ azione: @escaping () -> Void) -> some View {
        Button(testo, action: azione).buttonStyle(PulsantePrincipale(altezza: 56))
    }

    private func secondario(_ testo: String, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Text(testo).font(.inter(15, .semibold)).foregroundStyle(Tema.ambra)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func spento(_ testo: String) -> some View {
        Text(testo).font(.inter(16, .semibold)).foregroundStyle(Tema.testo3)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Tema.superficie2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Scheda in Home quando la guida è stata saltata o finita con qualcosa che manca.
struct ConfigurazioneDaFinire: View {
    @EnvironmentObject var stato: StatoApp
    let config: Regole.Configurazione
    let mancano: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield").font(.system(size: 22)).foregroundStyle(Tema.ambra).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Configurazione da finire").font(.inter(15, .bold)).foregroundStyle(Tema.testo)
                Text(mancano).font(.inter(13)).foregroundStyle(Tema.testoChiaro)
            }
            Spacer(minLength: 0)
            Button("Continua") {
                let primo: PassoGuida = !config.tag ? .tag : !config.casa ? .casa : .prova
                withAnimation(.easeInOut(duration: 0.2)) { stato.guida = primo }
            }
            .buttonStyle(.plain) // in una riga di List: solo questo bottone reagisce al tocco
            .font(.inter(15, .bold)).foregroundStyle(Tema.ambra)
            .frame(minHeight: 44)
            Button {
                EventLog.scrivi("Scheda «Configurazione da finire» chiusa")
                Task { await Store.shared.modifica { $0.impostazioni.schedaDaFinireChiusa = true } }
            } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Tema.testo2)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chiudi")
        }
        .padding(.leading, 16).padding(.trailing, 4).padding(.vertical, 14)
        .background(Tema.ambraTenue, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: 0x5A4520), lineWidth: 1))
    }
}

private extension View {
    /// Riquadro con bordo delle schermate della guida.
    func riquadro(margine: CGFloat = 16, sfondo: Color = Tema.superficie, bordo: Color = Tema.bordo) -> some View {
        padding(margine)
            .background(sfondo, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(bordo, lineWidth: 1))
    }
}
