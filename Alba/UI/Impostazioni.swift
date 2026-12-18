import CoreLocation
import SwiftUI
import UIKit
import UserNotifications

struct ImpostazioniView: View {
    @EnvironmentObject var stato: StatoApp
    @State private var notifiche: UNAuthorizationStatus?
    @State private var fileLog: URL?

    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?" }

    private var scadenza: String {
        guard let s = stato.scadenza else { return "Scadenza sconosciuta" }
        if s < Date() { return "Scaduta: rinnovala" }
        let giorni = Int((s.timeIntervalSinceNow / 86400).rounded(.up))
        return "Scade tra \(giorni) \(giorni == 1 ? "giorno" : "giorni") · \(Formati.giornoBreve(s))"
    }

    private var testoNotifiche: String {
        guard let notifiche else { return "…" }
        return switch notifiche {
        case .authorized, .provisional, .ephemeral: "attive"
        case .denied: "negate (attivale in Impostazioni › Alba)"
        case .notDetermined: "non ancora richieste"
        default: "…"
        }
    }

    private var testoCasa: String {
        let imp = stato.dati.impostazioni
        if let c = imp.casa, c.dal > Date() { return "nuova dal \(Formati.giornoBreve(c.dal)) \(Formati.ora(c.dal))" }
        return imp.casa == nil ? "non impostata" : "impostata"
    }

    private var testoSveglie: String {
        switch stato.autorizzazione {
        case .authorized: "concesso"
        case .denied: "NEGATO"
        case .notDetermined: "non ancora richiesto"
        @unknown default: "sconosciuto"
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("App") {
                    Label(scadenza, systemImage: "clock.badge.exclamationmark")
                    LabeledContent("Promemoria scadenza", value: testoNotifiche)
                    if notifiche == .notDetermined {
                        Button("Attiva i promemoria") {
                            Task {
                                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                                await Scadenza.controlla("promemoria attivati")
                                notifiche = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                            }
                        }
                    }
                    LabeledContent("Versione", value: "1.0 (build \(build))")
                }
                .listRowBackground(Tema.superficie)

                Section {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { stato.guida = .benvenuto }
                    } label: {
                        Label("Rivedi la configurazione guidata", systemImage: "list.bullet.clipboard")
                    }
                }
                .listRowBackground(Tema.superficie)

                Section("Sveglie") {
                    LabeledContent("Permesso Sveglie", value: testoSveglie)
                    if stato.autorizzazione != .authorized {
                        Button("Apri le Impostazioni di iOS") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                    }
                }
                .listRowBackground(Tema.superficie)

                Section {
                    LabeledContent("Crediti", value: "\(stato.dati.impostazioni.creditiEmergenza)/\(Costanti.creditiMax)")
                    if let r = Regole.prossimaRicarica(stato.dati.impostazioni) {
                        LabeledContent("Prossima ricarica", value: Formati.quando(r))
                    }
                } header: {
                    Text("Emergency Stop")
                } footer: {
                    Text("Uno alla volta: si ricarica 7 giorni dopo averlo usato.")
                }
                .listRowBackground(Tema.superficie)

                Section {
                    NavigationLink { ImpostaCasaView() } label: {
                        LabeledContent("Casa", value: testoCasa)
                    }
                } header: {
                    Text("Posizione di casa")
                } footer: {
                    Text("Fuori casa (oltre \(Int(Costanti.raggioCasa)) m) l'Emergency Stop non usa il credito.")
                }
                .listRowBackground(Tema.superficie)

                Section {
                    LabeledContent("Sirena senza tag", value: "dopo \(Costanti.ritardoCatena / 60) min")
                    LabeledContent("Risuona dopo uno stop", value: "\(ParametriMattina(progressiva: false).intervalloCatenaSec) s")
                    LabeledContent("Durata della sirena", value: "\(ParametriMattina(progressiva: false).durataCatenaMin) min")
                    LabeledContent("Blocco modifiche", value: "\(Int(Costanti.finestraPrima / 3600)) h prima")
                    LabeledContent("Tolleranza Stop → tag", value: "\(Int(Costanti.tolleranzaStopTag)) s")
                } header: {
                    Text("Regole anti-trucco")
                }
                .listRowBackground(Tema.superficie)

                Section {
                    NavigationLink { RoutineEditor() } label: {
                        LabeledContent("Routine del mattino", value: "\(stato.dati.routine.count) voci")
                    }
                }
                .listRowBackground(Tema.superficie)

                Section("Diagnostica") {
                    NavigationLink { LogView() } label: { Label("Log", systemImage: "doc.text") }
                    if let fileLog {
                        ShareLink(item: fileLog) { Label("Esporta log", systemImage: "square.and.arrow.up") }
                    }
                }
                .listRowBackground(Tema.superficie)

                if stato.dati.impostazioni.sviluppatore {
                    Section {
                        NavigationLink { SviluppatoreView() } label: { Label("Modalità sviluppatore", systemImage: "hammer") }
                    }
                    .listRowBackground(Tema.superficie)
                }
            }
            .font(.inter(16))
            .stileAlba()
            .navigationTitle("Impostazioni")
            .task {
                fileLog = EventLog.fileDaCondividere()
                notifiche = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            }
        }
    }
}

/// Checklist del mattino: aggiungi, elimina (scorrendo) e riordina le voci.
struct RoutineEditor: View {
    @EnvironmentObject var stato: StatoApp
    @State private var nuova = ""

    var body: some View {
        List {
            Section {
                if stato.dati.routine.isEmpty {
                    Text("Nessuna voce. Per esempio: bevi un bicchiere d'acqua, apri le finestre.")
                        .foregroundStyle(Tema.testo2)
                }
                ForEach(stato.dati.routine) { v in Text(v.testo).foregroundStyle(Tema.testo) }
                    .onDelete { posizioni in
                        let ids = posizioni.map { stato.dati.routine[$0].id }
                        Task { await Store.shared.modifica { $0.routine.removeAll { ids.contains($0.id) } } }
                    }
                    .onMove { da, a in
                        var r = stato.dati.routine
                        r.move(fromOffsets: da, toOffset: a)
                        let nuovoOrdine = r
                        Task { await Store.shared.modifica { $0.routine = nuovoOrdine } }
                    }
            }
            .listRowBackground(Tema.superficie)

            Section {
                HStack {
                    TextField("Nuova voce", text: $nuova)
                        .submitLabel(.done)
                        .onSubmit { aggiungi() }
                    Button("Aggiungi") { aggiungi() }
                        .disabled(nuova.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .listRowBackground(Tema.superficie)
        }
        .font(.inter(16))
        .stileAlba()
        .navigationTitle("Routine del mattino")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
    }

    private func aggiungi() {
        let testo = nuova.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !testo.isEmpty else { return }
        nuova = ""
        Task { await Store.shared.modifica { $0.routine.append(VoceRoutine(testo: testo)) } }
    }
}

struct LogView: View {
    @State private var voci: [String] = []
    @State private var file: URL?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                ForEach(voci.indices, id: \.self) { i in
                    Text(voci[i])
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(Tema.testo)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
        .background(Tema.sfondo.ignoresSafeArea())
        .navigationTitle("Log (più recenti in alto)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { carica() } label: { Image(systemName: "arrow.clockwise") }.accessibilityLabel("Aggiorna")
            }
            ToolbarItem(placement: .topBarTrailing) {
                if let file {
                    ShareLink(item: file) { Image(systemName: "square.and.arrow.up") }.accessibilityLabel("Esporta log")
                }
            }
        }
        .onAppear { carica() }
    }

    /// Le righe che iniziano con spazi appartengono alla voce precedente (note del riallineamento).
    private func carica() {
        var elenco: [String] = []
        for riga in EventLog.leggi().split(separator: "\n") {
            if riga.hasPrefix(" "), !elenco.isEmpty { elenco[elenco.count - 1] += "\n" + riga } else { elenco.append(String(riga)) }
        }
        voci = Array(elenco.suffix(2000).reversed())
        file = EventLog.fileDaCondividere()
    }
}

/// Salva la posizione attuale come casa. La prima vale subito, le altre dopo 12 ore: fino ad allora resta quella di prima.
struct ImpostaCasaView: View {
    @EnvironmentObject var stato: StatoApp
    @Environment(\.dismiss) private var chiudi
    @State private var posizione: CLLocation?
    @State private var negata = false

    /// Precisione minima per salvare: con ± 100 m la casa sarebbe troppo incerta.
    private var precisa: Bool { (posizione?.horizontalAccuracy ?? .infinity) <= 100 }

    var body: some View {
        List {
            Section {
                if let p = posizione {
                    LabeledContent("Precisione", value: "± \(Int(p.horizontalAccuracy)) m")
                    if !precisa {
                        Text("Aspetta qualche secondo, meglio vicino a una finestra.").font(.inter(13)).foregroundStyle(Tema.testo2)
                    }
                } else {
                    Text(negata ? "Permesso posizione negato: attivalo in Impostazioni › Alba › Posizione."
                                : "Cerco la posizione…")
                        .font(.inter(14)).foregroundStyle(Tema.testo2)
                }
                Button("Salva questa posizione come casa") { salva() }
                    .disabled(!precisa)
            } footer: {
                Text(stato.dati.impostazioni.casa == nil ? "Fallo da casa. La prima posizione vale subito." : "Fallo da casa. La nuova posizione vale dopo 12 ore: fino ad allora resta quella di prima.")
            }
            .listRowBackground(Tema.superficie)
        }
        .stileAlba()
        .navigationTitle("Posizione di casa")
        .task {
            await Posizione.segui { p, n in
                if let p { posizione = p }
                negata = n
            }
        }
    }

    private func salva() {
        guard let p = posizione else { return }
        let ora = Date(), lat = p.coordinate.latitude, lon = p.coordinate.longitude
        Task {
            let dal = await Store.shared.modifica { Regole.impostaCasa(&$0.impostazioni, latitudine: lat, longitudine: lon, ora: ora) }
            // senza coordinate nel log: il log si condivide
            EventLog.scrivi("POSIZIONE DI CASA impostata (± \(Int(p.horizontalAccuracy)) m), vale dal \(EventLog.data(dal))")
            stato.avvisa("Casa salvata: vale dal \(Formati.giornoBreve(dal)) alle \(Formati.ora(dal))")
            chiudi()
        }
    }
}
