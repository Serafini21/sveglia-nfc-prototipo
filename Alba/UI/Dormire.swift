import SwiftUI

/// "Vado a dormire ora": orari a cicli completi di sonno, ritocco di ±1 minuto, sveglia una tantum.
struct DormireView: View {
    @EnvironmentObject var stato: StatoApp
    @Environment(\.dismiss) private var chiudi
    @State private var adesso = Date()
    @State private var scelta = Costanti.cicliConsigliati
    @State private var ritocco = 0
    @State private var salvo = false
    @State private var aperto = false
    @State private var suoneria = Suoneria.normale
    @State private var volume = 1.0

    private var opzioni: [Regole.Ciclo] { Regole.cicliSonno(da: adesso) }
    private var orario: Date {
        let base = opzioni.first { $0.cicli == scelta }?.orario ?? adesso
        return base.addingTimeInterval(Double(ritocco * 60))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button { chiudi() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(PulsanteIcona())
                    .accessibilityLabel("Indietro")

                VStack(alignment: .leading, spacing: 6) {
                    Text("Buonanotte").font(.grotesk(28, .bold)).foregroundStyle(Tema.testo)
                    Text("Sono le \(Formati.ora(adesso)). Calcolo 15 min per addormentarti e cicli di sonno da 90 min. Scegli quando svegliarti.")
                        .font(.inter(15)).foregroundStyle(Tema.testo2)
                }

                VStack(spacing: 10) {
                    ForEach(opzioni, id: \.cicli) { o in opzione(o) }
                }

                VStack(alignment: .leading, spacing: 10) {
                    EtichettaSezione(testo: "Ritocca l'orario")
                    HStack {
                        Button("−") { ritocco -= 1 }
                            .buttonStyle(PulsanteIcona())
                            .accessibilityLabel("Un minuto prima")
                        Spacer()
                        VStack(spacing: 2) {
                            Text(Formati.ora(orario)).font(.grotesk(40)).foregroundStyle(Tema.testo)
                            Text("± 1 minuto per tocco").font(.inter(12)).foregroundStyle(Tema.testo2)
                        }
                        Spacer()
                        Button("+") { ritocco += 1 }
                            .buttonStyle(PulsanteIcona())
                            .accessibilityLabel("Un minuto dopo")
                    }
                }
                .scheda()

                InterruttoreProgressiva()
                    .padding(.horizontal, 4)

                bloccoSuoneria

                Button(salvo ? "Imposto…" : "Imposta sveglia alle \(Formati.ora(orario))") { salva() }
                    .buttonStyle(PulsantePrincipale())
                    .disabled(salvo)
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 28)
        }
        .background(Tema.sfondo.ignoresSafeArea())
        .onAppear {
            adesso = Date()
            suoneria = stato.dati.impostazioni.suoneriaDormire
            volume = stato.dati.impostazioni.volumeSveglia ?? 1
        }
        .onChange(of: volume) { _, v in
            // vale subito per tutte le sveglie; il cursore legge il suo stato, così le conferme dello Store non lo fanno saltare
            Task { await Store.shared.modifica { $0.impostazioni.volumeSveglia = v } }
        }
        .onDisappear { Anteprima.shared.ferma() }
    }

    /// Suoneria (ricordata alla pressione di «Imposta sveglia») e volume di tutte le sveglie: si apre sul posto.
    private var bloccoSuoneria: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation { aperto.toggle() }
                if !aperto { Anteprima.shared.ferma() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "music.note").font(.system(size: 18, weight: .semibold)).foregroundStyle(Tema.ambra)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Suoneria e volume").font(.inter(15, .semibold)).foregroundStyle(Tema.testo)
                        Text("\(suoneria.nome) · volume \(percentuale)").font(.inter(13)).foregroundStyle(Tema.testo2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(Tema.testo3)
                        .rotationEffect(.degrees(aperto ? 180 : 0))
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .frame(minHeight: 60)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aperto ? "Chiude la scelta" : "Apre la scelta di suoneria e volume")

            if aperto {
                Divider().overlay(Tema.bordo)
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            EtichettaSezione(testo: "Volume")
                            Spacer()
                            Text(percentuale).font(.inter(13, .semibold)).foregroundStyle(Tema.testo)
                        }
                        Slider(value: $volume, in: 0.1...1, step: 0.05) {
                            Text("Volume sveglia")
                        } minimumValueLabel: {
                            Image(systemName: "speaker.fill").accessibilityHidden(true)
                        } maximumValueLabel: {
                            Image(systemName: "speaker.wave.3.fill").accessibilityHidden(true)
                        }
                        .tint(Tema.ambra)
                        .foregroundStyle(Tema.testo2)
                        Text("Vale per tutte le sveglie. La sirena dopo 5 minuti resta al massimo.")
                            .font(.inter(13)).foregroundStyle(Tema.testo2)
                    }
                    ListaSuonerie(scelta: suoneria, sfondo: Tema.superficie2) { s in
                        suoneria = s
                        Anteprima.shared.suona(s.file)
                    }
                    Text("Tocca una suoneria per ascoltarla.").font(.inter(13)).foregroundStyle(Tema.testo2)
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 16)
            }
        }
        .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var percentuale: String { "\(Int((volume * 100).rounded()))%" }

    private func opzione(_ o: Regole.Ciclo) -> some View {
        let scelto = o.cicli == scelta
        return Button {
            scelta = o.cicli
            ritocco = 0
        } label: {
            HStack {
                Text(Formati.ora(o.orario))
                    .font(.grotesk(28))
                    .foregroundStyle(scelto ? Tema.ambra : Tema.testo)
                    .lineLimit(1)
                    .fixedSize()
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(o.cicli) cicli · \(Formati.ore(o.durata))")
                        .font(.inter(14, scelto ? .semibold : .regular))
                        .foregroundStyle(scelto ? Tema.testo : Tema.testo2)
                    if o.cicli == Costanti.cicliConsigliati {
                        Text("Consigliato").font(.inter(12)).foregroundStyle(Tema.ambra)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(scelto ? Tema.ambraTenue : Tema.superficie, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(scelto ? Tema.ambra : Tema.bordo, lineWidth: scelto ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(scelto ? .isSelected : [])
    }

    private func salva() {
        salvo = true
        Anteprima.shared.ferma()
        let t = orario
        let c = Calendar.current.dateComponents([.hour, .minute], from: t)
        let scelta = suoneria.rawValue
        let s = Sveglia(nome: "Vado a dormire", ora: c.hour ?? 7, minuti: c.minute ?? 0, giorni: [], attiva: true,
                        dataUnaTantum: t, suoneria: scelta)
        Task {
            let r = await AlarmEngine.shared.salva(s)
            salvo = false
            stato.avvisa(r.messaggio)
            if r.ok {
                await Store.shared.modifica { $0.impostazioni.suonoDormire = scelta } // la prossima volta riparte da questa
                Guardiano.shared.vadoALetto() // si va a dormire adesso: guardiano acceso fino alla sveglia
                chiudi()
            }
        }
    }
}
