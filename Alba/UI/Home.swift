import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject var stato: StatoApp
    @State private var modifica: InModifica?
    @State private var dormire = false

    struct InModifica: Identifiable {
        let sveglia: Sveglia
        let nuova: Bool
        var id: UUID { sveglia.id }
    }

    private var sveglie: [Sveglia] {
        stato.dati.sveglie.filter { $0.test == nil }.sorted { ($0.ora, $0.minuti) < ($1.ora, $1.minuti) }
    }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    HStack {
                        // 5 tocchi sul titolo: modalità sviluppatore
                        Titolo(testo: "Sveglie")
                            .contentShape(Rectangle())
                            .onTapGesture(count: 5) { cambiaSviluppatore() }
                        Spacer()
                        Label("\(Regole.streak(stato.dati.mattine)) giorni", systemImage: "flame")
                            .font(.inter(14, .semibold))
                            .foregroundStyle(Tema.ambra)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Tema.superficie2, in: Capsule())
                            .accessibilityLabel("Streak: \(Regole.streak(stato.dati.mattine)) giorni di fila")
                    }
                    .padding(.top, 8)

                    AvvisiHome()

                    ProssimaScheda()

                    Button { dormire = true } label: {
                        Label("Vado a dormire ora", systemImage: "moon")
                    }
                    .buttonStyle(PulsantePrincipale(altezza: 64))

                    HStack {
                        Text("Le mie sveglie").font(.inter(17, .semibold)).foregroundStyle(Tema.testo)
                        Spacer()
                        Button { modifica = InModifica(sveglia: Sveglia(), nuova: true) } label: {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(PulsanteIcona())
                        .accessibilityLabel("Nuova sveglia")
                    }
                    .padding(.top, 4)

                    if sveglie.isEmpty {
                        Text("Nessuna sveglia. Tocca + per crearne una.")
                            .font(.inter(15)).foregroundStyle(Tema.testo2)
                    }
                    ForEach(sveglie) { s in
                        RigaSveglia(sveglia: s)
                            .contentShape(Rectangle())
                            .onTapGesture { modifica = InModifica(sveglia: s, nuova: false) }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { elimina(s) } label: { Label("Elimina", systemImage: "trash") }
                            }
                            .swipeActions(edge: .leading) {
                                Button { copia(s) } label: { Label("Copia", systemImage: "plus.square.on.square") }
                                    .tint(Tema.ambra)
                            }
                    }
                    if !sveglie.isEmpty {
                        Text("Scorri una sveglia a sinistra per eliminarla, a destra per copiarla")
                            .font(.inter(13)).foregroundStyle(Tema.testo3)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }

                    if stato.dati.impostazioni.sviluppatore {
                        NavigationLink { SviluppatoreView() } label: {
                            Label("Modalità sviluppatore", systemImage: "hammer").font(.inter(15))
                        }
                        .scheda()
                    }
                }
                .rigaLibera()
            }
            .listStyle(.plain)
            .stileAlba()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $modifica) { m in
                ModificaSvegliaView(sveglia: m.sveglia, nuova: m.nuova).environmentObject(stato)
            }
            .sheet(isPresented: $dormire) {
                DormireView().environmentObject(stato)
            }
        }
    }

    private func elimina(_ s: Sveglia) {
        Task {
            let r = await AlarmEngine.shared.elimina(s.id)
            stato.avvisa(r.messaggio)
        }
    }

    /// La copia si apre nell'editor come sveglia nuova: si salva solo dopo averla sistemata.
    private func copia(_ s: Sveglia) {
        var c = s
        c.id = UUID()
        c.nome = s.nome + " (copia)"
        c.attiva = true
        modifica = InModifica(sveglia: c, nuova: true)
    }

    private func cambiaSviluppatore() {
        let attiva = !stato.dati.impostazioni.sviluppatore
        Task {
            await Store.shared.modifica { $0.impostazioni.sviluppatore = attiva }
            EventLog.scrivi("Modalità sviluppatore \(attiva ? "attivata" : "disattivata")")
            stato.avvisa(attiva ? "Modalità sviluppatore attiva" : "Modalità sviluppatore disattivata")
        }
    }
}

struct RigaSveglia: View {
    @EnvironmentObject var stato: StatoApp
    let sveglia: Sveglia

    private var bloccata: Bool { Regole.svegliaBloccata(sveglia.id, mattine: stato.dati.mattine, ora: Date()) }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(sveglia.ora):\(String(format: "%02d", sveglia.minuti))")
                    .font(.grotesk(30))
                    .foregroundStyle(sveglia.attiva ? Tema.testo : Tema.testo3)
                Text("\(sveglia.nome) · \(Formati.giorni(sveglia))")
                    .font(.inter(14))
                    .foregroundStyle(sveglia.attiva ? Tema.testo2 : Tema.testo3)
            }
            Spacer()
            if bloccata {
                Image(systemName: "lock.fill").foregroundStyle(Tema.ambra).accessibilityLabel("Bloccata")
            }
            Toggle("Attiva", isOn: Binding(get: { sveglia.attiva }, set: { attiva($0) }))
                .labelsHidden()
                .tint(Tema.ambra)
                .disabled(bloccata)
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func attiva(_ valore: Bool) {
        var s = sveglia
        s.attiva = valore
        if valore, s.giorni.isEmpty, (s.dataUnaTantum ?? .distantPast) <= Date() {
            s.dataUnaTantum = Regole.prossimoOrario(ora: s.ora, minuti: s.minuti, dopo: Date())
        }
        Task {
            let r = await AlarmEngine.shared.salva(s)
            stato.avvisa(r.messaggio)
        }
    }
}

struct ProssimaScheda: View {
    @EnvironmentObject var stato: StatoApp
    @State private var opzioni = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let m = stato.prossima {
                TimelineView(.periodic(from: .now, by: 30)) { ctx in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            EtichettaSezione(testo: "Prossima sveglia")
                            Spacer()
                            if m.test { Pastiglia(testo: "TEST") }
                            lucchetto(m, ora: ctx.date)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            // l'orario non va mai a capo: semmai va a capo il testo accanto
                            Text(Formati.ora(m.orario))
                                .font(.grotesk(56))
                                .tracking(-1)
                                .foregroundStyle(Tema.testo)
                                .lineLimit(1)
                                .fixedSize()
                            Text(Formati.traQuanto(m.orario, da: ctx.date))
                                .font(.inter(15)).foregroundStyle(Tema.testo2)
                                .lineLimit(2)
                        }
                        Text("\(m.nome) · \(Formati.quando(m.orario))")
                            .font(.inter(14)).foregroundStyle(Tema.testo2)
                        progressiva
                        if stato.guardiano {
                            HStack(spacing: 8) {
                                Label("Guardiano attivo: lascia Alba aperta", systemImage: "moon.zzz")
                                    .font(.inter(13)).foregroundStyle(Tema.testoChiaro)
                                Spacer()
                                Button("Spegni") { Guardiano.shared.annullaVadoALetto() }
                                    .buttonStyle(.plain) // in una riga di List: solo questo bottone reagisce al tocco
                                    .font(.inter(13, .semibold)).foregroundStyle(Tema.ambra)
                                    .frame(minHeight: 44)
                            }
                            if let uscita = stato.uscitaEsterna {
                                Label("Audio su «\(uscita)»: la sveglia suonerà lì", systemImage: "hifispeaker")
                                    .font(.inter(13)).foregroundStyle(Tema.pericolo)
                            }
                        } else {
                            Button {
                                Guardiano.shared.vadoALetto()
                                stato.avvisa("Buonanotte! Lascia Alba aperta in background.")
                            } label: {
                                Label("Vado a letto", systemImage: "bed.double")
                            }
                            .buttonStyle(PulsanteSecondario())
                        }
                        if let r = m.ridotta {
                            Label("Ridotta: \(r)", systemImage: "exclamationmark.triangle")
                                .font(.inter(13)).foregroundStyle(Tema.pericolo)
                        }
                    }
                }
            } else {
                EtichettaSezione(testo: "Prossima sveglia")
                Text("Nessuna sveglia programmata").font(.inter(17, .semibold)).foregroundStyle(Tema.testo2)
                progressiva
            }
        }
        .scheda(raggio: 22, margine: 20)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Tema.bordo, lineWidth: 1))
        .sheet(isPresented: $opzioni) { ProgressivaView().environmentObject(stato) }
    }

    /// In alto a destra: da che ora la sveglia si blocca, poi «Bloccata» in ambra.
    private func lucchetto(_ m: Mattina, ora: Date) -> some View {
        let bloccata = m.bloccata(ora)
        let dalle = Formati.ora(m.inizio.addingTimeInterval(-Costanti.finestraPrima))
        return Label(bloccata ? "Bloccata" : dalle, systemImage: "lock")
            .font(.inter(13, .medium))
            .foregroundStyle(bloccata ? Tema.ambra : Tema.testo2)
            .accessibilityLabel(bloccata ? "Bloccata: serve il tag" : "Bloccata dalle \(dalle)")
    }

    private var progressiva: some View {
        InterruttoreProgressiva { opzioni = true }
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(stato.dati.impostazioni.progressiva ? Tema.ambraTenue : Tema.notte,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Interruttore unico della progressiva: vale per tutte le sveglie e ricorda l'ultima scelta.
struct InterruttoreProgressiva: View {
    @EnvironmentObject var stato: StatoApp
    var titolo = "Sveglia progressiva 15 min"
    /// Se c'è, il titolo diventa un pulsante che apre le opzioni della progressiva.
    var apri: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            if let apri {
                Button(action: apri) {
                    HStack(spacing: 6) {
                        etichetta
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Tema.testo3)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain) // in una riga di List: solo questo bottone reagisce al tocco
                .accessibilityHint("Apre le opzioni della progressiva")
            } else {
                etichetta
                Spacer(minLength: 0)
            }
            Toggle(titolo, isOn: Binding(get: { stato.dati.impostazioni.progressiva }, set: { cambia($0) }))
                .labelsHidden()
                .tint(Tema.ambra)
        }
    }

    private var etichetta: some View {
        Text(titolo).font(.inter(15, .semibold)).foregroundStyle(Tema.testo)
    }

    private func cambia(_ valore: Bool) {
        stato.dati.impostazioni.progressiva = valore // riscontro immediato; lo Store conferma subito dopo
        Task {
            await AlarmEngine.shared.impostaProgressiva(valore)
            stato.avvisa(valore ? "Sveglia progressiva attiva" : "Sveglia progressiva disattivata")
        }
    }
}

/// Opzioni della progressiva: interruttore e suono, uno per tutte le sveglie.
struct ProgressivaView: View {
    @EnvironmentObject var stato: StatoApp
    @Environment(\.dismiss) private var chiudi

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button { chiudi() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(PulsanteIcona())
                    .accessibilityLabel("Indietro")

                VStack(alignment: .leading, spacing: 6) {
                    Text("Sveglia progressiva").font(.grotesk(28, .bold)).foregroundStyle(Tema.testo)
                    Text("Parte 15 minuti prima dell'orario: per 10 minuti sale piano, negli ultimi 5 sempre più forte. All'orario passa alla suoneria della sveglia.")
                        .font(.inter(15)).foregroundStyle(Tema.testo2)
                }

                InterruttoreProgressiva(titolo: "Attiva")
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    EtichettaSezione(testo: "Suono")
                    ListaSuonerie(scelta: stato.dati.impostazioni.suoneriaProgressiva, scegli: scegli)
                    Text("Tocca un suono per ascoltarlo.").font(.inter(13)).foregroundStyle(Tema.testo2)
                }
                .opacity(stato.dati.impostazioni.progressiva ? 1 : 0.4)
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 28)
        }
        .background(Tema.sfondo.ignoresSafeArea())
        .onDisappear { Anteprima.shared.ferma() }
    }

    private func scegli(_ s: Suoneria) {
        Anteprima.shared.suona(s.file)
        stato.dati.impostazioni.suonoProgressiva = s.rawValue // riscontro immediato; lo Store conferma subito dopo
        Task { await Store.shared.modifica { $0.impostazioni.suonoProgressiva = s.rawValue } }
        EventLog.scrivi("Suono della progressiva: \(s.rawValue)")
    }
}

/// Suonerie divise per categoria, con la spunta su quella scelta (progressiva e «Vado a dormire ora»).
struct ListaSuonerie: View {
    let scelta: Suoneria
    var sfondo = Tema.superficie
    let scegli: (Suoneria) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Suoneria.Categoria.allCases) { categoria in
                let suoni = Suoneria.allCases.filter { $0.categoria == categoria }
                VStack(alignment: .leading, spacing: 6) {
                    Text(categoria.nome).font(.inter(12)).foregroundStyle(Tema.testo3).padding(.leading, 4)
                    VStack(spacing: 0) {
                        ForEach(suoni) { s in
                            riga(s)
                            if s != suoni.last { Divider().overlay(Tema.bordo) }
                        }
                    }
                    .background(sfondo, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }

    private func riga(_ s: Suoneria) -> some View {
        let scelto = s == scelta
        return Button { scegli(s) } label: {
            HStack {
                Text(s.nome).font(.inter(16)).foregroundStyle(Tema.testo)
                Spacer()
                if scelto {
                    Image(systemName: "checkmark").foregroundStyle(Tema.ambra).accessibilityLabel("Scelto")
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(scelto ? .isSelected : [])
    }
}

struct AvvisiHome: View {
    @EnvironmentObject var stato: StatoApp

    var body: some View {
        if stato.autorizzazione == .notDetermined {
            avviso("Serve il permesso Sveglie.", pulsante: "Concedi") {
                Task { stato.autorizzazione = await AlarmEngine.shared.chiediAutorizzazione(); await stato.attiva() }
            }
        } else if stato.autorizzazione != .authorized {
            avviso("Permesso Sveglie negato: Alba non può suonare.", pulsante: "Apri Impostazioni") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
        if let testo = stato.dati.avviso {
            avviso(testo, pulsante: "OK") { Task { await AlarmEngine.shared.chiudiAvviso() } }
        }
        if let s = stato.scadenza, s.timeIntervalSinceNow < 2 * 86400 {
            avviso(s < Date() ? "Alba è scaduta: rinnovala." : "Alba scade \(Formati.quando(s)): rinnovala.", pulsante: nil) {}
        }
        if let mancano = daFinire {
            ConfigurazioneDaFinire(config: config, mancano: mancano)
        } else if stato.caricato && stato.dati.tag.isEmpty {
            avviso("Nessun tag: aggiungine uno nella scheda Tag.", pulsante: nil) {}
        }
    }

    private var config: Regole.Configurazione {
        Regole.configurazione(stato.dati, permessoSveglie: stato.autorizzazione == .authorized)
    }

    /// Dopo la guida saltata o finita a metà: cosa manca ancora.
    private var daFinire: String? {
        let imp = stato.dati.impostazioni
        return stato.caricato && imp.guidaFinita == true && imp.schedaDaFinireChiusa != true ? config.mancano : nil
    }

    private func avviso(_ testo: String, pulsante: String?, azione: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(testo, systemImage: "exclamationmark.triangle.fill")
                .font(.inter(14))
                .foregroundStyle(Tema.testo)
            if let pulsante {
                Button(pulsante, action: azione).buttonStyle(PulsantePrincipale(altezza: 44))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .scheda(Tema.ambraTenue)
    }
}
