import BackgroundTasks
import Foundation
import UserNotifications

/// Scadenza dell'app firmata con Apple ID gratuito (7 giorni) e avviso con notifica locale.
/// L'avviso non si programma più giorni prima: un rinnovo (Sideloadly, SideInstaller) arrivato dopo l'ultima apertura
/// lo faceva suonare lo stesso (14/12: rinnovata alle 17:02, «scade domani» alle 20:00). Si manda solo dopo aver
/// riletto il profilo: a ogni apertura, a ogni tag e con un controllo in background quando iOS lo concede.
enum Scadenza {
    static let compito = "com.svegliatag.alba.scadenza"
    private static let idAvviso = "alba-scadenza-avviso"
    private static let chiaveVista = "scadenzaVista"
    private static let chiaveInviato = "scadenzaAvvisoInviato"

    /// Data letta da embedded.mobileprovision (messo da chi firma l'app), nil se assente o illeggibile.
    static func leggi() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") else {
            EventLog.scrivi("Scadenza sconosciuta: embedded.mobileprovision assente")
            return nil
        }
        guard let dati = try? Data(contentsOf: url), let data = Regole.scadenza(profilo: dati) else {
            EventLog.scrivi("Scadenza sconosciuta: embedded.mobileprovision illeggibile")
            return nil
        }
        return data
    }

    /// Rilegge la scadenza e, se mancano davvero 2 giorni o meno, manda l'avviso (una volta per livello e per scadenza).
    @discardableResult
    static func controlla(_ motivo: String) async -> Date? {
        programmaControllo()
        let centro = UNUserNotificationCenter.current()
        // promemoria fissi delle versioni precedenti: potrebbero suonare dopo un rinnovo
        centro.removePendingNotificationRequests(withIdentifiers: ["alba-scadenza-2", "alba-scadenza-1"])
        guard let scadenza = leggi() else { return nil }

        let d = UserDefaults.standard
        if d.double(forKey: chiaveVista) != scadenza.timeIntervalSince1970 {
            // nuova scadenza (prima volta o rinnovo): l'avviso in attesa o già arrivato non vale più
            centro.removePendingNotificationRequests(withIdentifiers: [idAvviso])
            centro.removeDeliveredNotifications(withIdentifiers: [idAvviso])
            d.set(scadenza.timeIntervalSince1970, forKey: chiaveVista)
            d.removeObject(forKey: chiaveInviato)
            EventLog.scrivi("Scadenza app: \(EventLog.data(scadenza)) (\(motivo))")
        }
        let ora = Date()
        guard let livello = Regole.avvisoScadenza(scadenza: scadenza, ora: ora, giaInviato: d.object(forKey: chiaveInviato) as? Int)
        else { return scadenza }

        guard await centro.notificationSettings().authorizationStatus == .authorized else {
            EventLog.scrivi("Notifiche non autorizzate: niente avviso di scadenza")
            return scadenza
        }
        let quando = Regole.orarioAvvisoScadenza(ora: ora, scadenza: scadenza)
        let c = UNMutableNotificationContent()
        c.title = livello == 1 ? "Alba scade entro domani" : "Alba scade tra 2 giorni"
        c.body = "Rinnovala (SideInstaller o Sideloadly): se scade non si apre più e le sveglie potrebbero non funzionare."
        c.sound = .default
        let trigger: UNCalendarNotificationTrigger? = quando.timeIntervalSince(ora) < 60 ? nil : UNCalendarNotificationTrigger(
            dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: quando), repeats: false)
        do {
            try await centro.add(UNNotificationRequest(identifier: idAvviso, content: c, trigger: trigger))
            d.set(livello, forKey: chiaveInviato)
            EventLog.scrivi("Avviso scadenza (\(livello == 1 ? "1 giorno" : "2 giorni")): \(trigger == nil ? "subito" : EventLog.data(quando))")
        } catch {
            EventLog.scrivi("ERRORE avviso scadenza: \(error)")
        }
        return scadenza
    }

    /// Controllo in background: iOS lo esegue quando vuole, non prima di 6 ore da adesso. Ogni apertura lo rimanda.
    static func programmaControllo() {
        let richiesta = BGAppRefreshTaskRequest(identifier: compito)
        richiesta.earliestBeginDate = Date().addingTimeInterval(6 * 3600)
        do {
            try BGTaskScheduler.shared.submit(richiesta)
        } catch {
            EventLog.scrivi("ERRORE controllo scadenza in background: \(error)")
        }
    }
}
