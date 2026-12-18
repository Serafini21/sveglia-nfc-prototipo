# Installare Alba

📄 **Guide in PDF con QR e illustrazioni: [iPhone](Guida-installazione-Alba.pdf) · [Android](Guida-installazione-Alba-Android.pdf)**

## Link fissi, sempre all'ultima versione

I file vengono sostituiti da soli a ogni nuova build: chi li ha già salvati non deve cambiare link.

| | Link | QR |
|---|---|---|
| **iPhone: installa con un tocco** (serve SideInstaller, vedi sotto) | [sideinstaller.net/open.html?url=…Alba.ipa](https://sideinstaller.net/open.html?url=https%3A%2F%2Fgithub.com%2FSerafini21%2Fsveglia-nfc-prototipo%2Freleases%2Fdownload%2Fultima%2FAlba.ipa) | <img src="qr/alba1tap.svg" width="110"> |
| **iPhone: file Alba.ipa** | <https://github.com/Serafini21/sveglia-nfc-prototipo/releases/download/ultima/Alba.ipa> | <img src="qr/ipa.svg" width="110"> |
| **Android: file Alba.apk** | <https://github.com/Serafini21/sveglia-nfc-prototipo/releases/download/ultima/Alba.apk> | <img src="qr/apk.svg" width="110"> |

## iPhone senza computer (iOS 27 o successivo)

Alba è una sveglia: fai tutto di giorno e la prima notte tieni anche una sveglia di riserva.
Con un Apple Account gratuito l'app scade dopo 7 giorni: il passo 5 la rinnova da sola.
Se usi già il tuo Apple Account con Sideloadly o strumenti simili, creane uno nuovo solo per questo.

**0 · Modalità sviluppatore.** Se non l'hai mai attivata (il caso più comune) la voce è nascosta: comparirà da sola al passo 3,
quando siboot aspetta l'abbinamento. In quel momento: *Impostazioni › Privacy e sicurezza › Modalità sviluppatore* (in fondo) ›
attiva › **Riavvia**, dopo il riavvio **Attiva** e codice, poi riapri a-Shell mini, scrivi `siboot` e tocca di nuovo **Start pairing**.
Se la voce c'è già, attivala subito con gli stessi passi.

**1 · Due app gratuite.** [WireGuard](https://apps.apple.com/app/id1441195209) e [a-Shell mini](https://apps.apple.com/app/id1543537943).

**2 · Tunnel Loopback.** Scarica [Loopback.conf](https://sideinstaller.net/assets/Loopback.conf). In WireGuard tocca **+** ›
**Create from file or archive**, scegli il file da *Download*, **Consenti**, poi accendi **Loopback**.
Funziona solo con il Wi-Fi e mentre SideInstaller o siboot sono aperti.

**3 · SideInstaller.** Con Loopback acceso apri a-Shell mini, incolla e premi Invio (lo trovi anche su
[sideinstaller.net/install.html](https://sideinstaller.net/install.html) con il tasto *Copy*):

```
curl -fsSL https://raw.githubusercontent.com/FrizzleM/siboot/main/ashell/install.sh | sh
```

Consenti l'accesso alla rete locale. In siboot: scheda **Install** › **SideInstaller** › **Install**. La prima volta tocca
**Start pairing**: in *Impostazioni › Privacy e sicurezza › Modalità sviluppatore* tocca **Pair with siboot** e inserisci il codice
di 6 cifre. Accedi con l'Apple Account (email, password, codice di verifica), poi autorizzalo in
*Impostazioni › Generali › VPN e gestione dispositivi*. Tieni a-Shell in primo piano finché non ha finito.

> ⚠️ Il sito vero è **sideinstaller.net** (sideinstaller.com è falso). Incolla solo comandi che puntano a `github.com/FrizzleM`.
> Non usare la sezione *Legacy Enterprise certificates*.

**4 · Installa Alba.** Loopback acceso, apri SideInstaller e accedi. Poi apri il link **installa con un tocco** qui sopra e conferma.
In alternativa scarica `Alba.ipa` e scegli in SideInstaller l'opzione per un .ipa personale. SideStore non serve.

**5 · Rinnovo automatico.** Prima apri Alba e configurala seguendo le sue istruzioni (permessi, scheda **Tag**, posizione di casa) e prova una sveglia tra 5 minuti. Poi in Comandi Rapidi crea il comando «Rinnova Alba»: **Imposta VPN** (Connetti, Loopback) ›
**Attendi** 3 secondi › **Refresh All Apps** (SideInstaller). Poi *Automazione › + › Ora del giorno*, ogni giorno a un'ora in cui
sei sul Wi-Fi, **Esegui immediatamente**. Una volta a settimana controlla in SideInstaller i giorni rimasti; se SideInstaller stesso
non si apre, apri a-Shell mini e scrivi `siboot`.

**Aggiornare:** apri di nuovo il link *installa con un tocco*. Dati e sveglie restano se usi sempre lo stesso Apple Account.

Aiuto: [Discord di SideInstaller](https://discord.gg/sQ5Y8vbYJS).

## Android (13 o successivo)

Guida di una pagina: [Guida-installazione-Alba-Android.pdf](Guida-installazione-Alba-Android.pdf).

Scarica `Alba.apk` dal link qui sopra. Sui Samsung spegni prima *Impostazioni › Sicurezza e privacy › Blocco automatico*.
Apri il file e consenti **Installa app sconosciute**. Per aggiornare installa il nuovo file sopra il vecchio: i dati restano.
Configurazione: [android/README.md](../android/README.md#configurazione-al-primo-avvio).

---

Le guide PDF si rigenerano con `python scripts/genera_guida.py` (Windows, Microsoft Edge, `pip install segno`).
SideInstaller, siboot, WireGuard e a-Shell sono progetti indipendenti, non collegati ad Alba né ad Apple.
