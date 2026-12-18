"""Genera la guida «Installare Alba senza computer» in PDF, con QR e illustrazioni.

Uso (Windows, con Microsoft Edge installato):  python scripts/genera_guida.py
Scrive guida/Guida-installazione-Alba.pdf e guida/qr/*.svg. Serve `pip install segno`.
"""
import html
import pathlib
import subprocess
import tempfile
import time
import urllib.parse

import segno

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "guida"
PDF = OUT / "Guida-installazione-Alba.pdf"
EDGE = pathlib.Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")

REPO = "https://github.com/Serafini21/sveglia-nfc-prototipo"
IPA = f"{REPO}/releases/download/ultima/Alba.ipa"
APK = f"{REPO}/releases/download/ultima/Alba.apk"
SIBOOT = "curl -fsSL https://raw.githubusercontent.com/FrizzleM/siboot/main/ashell/install.sh | sh"

LINK = {
    "guida": (f"{REPO}/tree/main/guida", "Questa guida online"),
    "account": ("https://account.apple.com/account", "Crea un Apple Account"),
    "wireguard": ("https://apps.apple.com/app/id1441195209", "WireGuard"),
    "ashell": ("https://apps.apple.com/app/id1543537943", "a-Shell mini"),
    "loopback": ("https://sideinstaller.net/assets/Loopback.conf", "Loopback.conf"),
    "install": ("https://sideinstaller.net/install.html", "Pagina di installazione di SideInstaller"),
    "alba1tap": ("https://sideinstaller.net/open.html?url=" + urllib.parse.quote(IPA, safe=""),
                 "Installa Alba con un tocco"),
    "ipa": (IPA, "Alba.ipa · iPhone"),
    "apk": (APK, "Alba.apk · Android"),
    "discord": ("https://discord.gg/sQ5Y8vbYJS", "Aiuto: Discord di SideInstaller"),
}

esc = html.escape


def qr(key, note="", small=False):
    url, label = LINK[key]
    code = segno.make(url, error="m")
    code.save(OUT / "qr" / f"{key}.svg", scale=4, border=2, dark="#0B1020")
    svg = code.svg_inline(scale=4, border=2, dark="#0B1020", omitsize=True)
    nota = f"<span>{note}</span>" if note else ""
    return (f'<a class="qr{" small" if small else ""}" href="{esc(url)}"><div class="code">{svg}</div>'
            f'<div class="txt"><b>{label}</b>{nota}<code>{esc(url)}</code></div></a>')


# ---------- illustrazioni (schermate semplificate) ----------

def phone(body, title="", back="", dark=False, vpn=False, caption="", overlay="", short=False, plus=False):
    sb = '<span class="vpn">VPN</span>' if vpn else ""
    piu = '<b class="plus hl">+</b>' if plus else ""
    nav = f'<div class="nav">{"‹ " + back if back else ""}{piu}</div>' if back or title else ""
    h = f"<h5>{title}</h5>" if title else ""
    cap = f"<figcaption>{caption}</figcaption>" if caption else ""
    return (f'<figure><div class="phone{" dark" if dark else ""}{" short" if short else ""}"><div class="island"></div>'
            f'<div class="sb"><span>9:41</span><span>{sb}▮▮▮</span></div>{nav}{h}{body}{overlay}</div>{cap}</figure>')


def row(label, right="chev", hl=False, n=None, blue=False):
    tag = f'<i class="n">{n}</i>' if n else ""
    r = {"chev": '<span class="chev"></span>', "on": '<span class="tg on"></span>',
         "off": '<span class="tg"></span>', "": ""}.get(right, f'<span class="rt">{right}</span>')
    cls = "row" + (" hl" if hl else "") + (" blue" if blue else "")
    return f'<div class="{cls}"><span>{tag}{label}</span>{r}</div>'


def grp(*rows, hd="", ft=""):
    h = f'<div class="hd">{hd}</div>' if hd else ""
    f = f'<div class="ft">{ft}</div>' if ft else ""
    return f'{h}<div class="grp">{"".join(rows)}</div>{f}'


def alert(title, msg, buttons, hl_last=True):
    b = "".join(f'<span class="{"hl" if hl_last and i == len(buttons) - 1 else ""}">{x}</span>'
                for i, x in enumerate(buttons))
    return f'<div class="dim"><div class="alert"><b>{title}</b><p>{msg}</p><div class="btns">{b}</div></div></div>'


def page(n, body, cls=""):
    return (f'<section class="page {cls}">{body}'
            f'<footer><span>Alba · Installare senza computer</span><span>{n}</span></footer></section>')


def step(num, title, lead):
    return f'<div class="step"><span class="badge">{num}</span><div><h2>{title}</h2><p class="lead">{lead}</p></div></div>'


LOGO = ('<svg viewBox="0 0 64 64" class="logo"><circle cx="32" cy="32" r="32" fill="#0B1020"/>'
        '<path d="M14 40a18 18 0 0 1 36 0z" fill="#FFB547"/><rect x="10" y="42" width="44" height="3" rx="1.5" fill="#FFB547"/>'
        '<g stroke="#FFB547" stroke-width="3" stroke-linecap="round"><line x1="32" y1="10" x2="32" y2="16"/>'
        '<line x1="16" y1="17" x2="20" y2="21"/><line x1="48" y1="17" x2="44" y2="21"/></g></svg>')

CSS = """
@page { size: A4; margin: 0 }
* { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact }
body { margin: 0; font-family: "Segoe UI", Arial, sans-serif; color: #0B1020; font-size: 10.5pt; line-height: 1.45 }
.page { width: 210mm; height: 297mm; padding: 15mm 16mm 16mm; position: relative; overflow: hidden; page-break-after: always }
footer { position: absolute; left: 16mm; right: 16mm; bottom: 8mm; display: flex; justify-content: space-between;
         font-size: 8pt; color: #8A93A8; border-top: 1px solid #E4E7EE; padding-top: 2mm }
h1 { font-size: 30pt; line-height: 1.1; margin: 6mm 0 3mm; letter-spacing: -.5px }
h2 { font-size: 18pt; margin: 0; line-height: 1.15 }
h3 { font-size: 12pt; margin: 5mm 0 2mm }
p { margin: 0 0 2.2mm }
code, .cmd { font-family: Consolas, monospace }
a { color: inherit; text-decoration: none }
.lead { color: #4A5370; margin-top: 1.5mm }
.step { display: flex; gap: 4mm; align-items: flex-start; margin-bottom: 5mm; padding-bottom: 4mm; border-bottom: 2px solid #FFB547 }
.badge { flex: none; width: 13mm; height: 13mm; border-radius: 50%; background: #0B1020; color: #FFB547;
         font-size: 18pt; font-weight: 700; display: flex; align-items: center; justify-content: center }
ol.s { margin: 0 0 3mm; padding-left: 6mm } ol.s li { margin-bottom: 1.6mm; padding-left: 1mm }
ul { margin: 0 0 2mm; padding-left: 5mm } ul li { margin-bottom: 1mm }
b.k { background: #F1F3F8; border: 1px solid #DDE1EA; border-radius: 4px; padding: 0 4px; font-weight: 600; white-space: nowrap }
.box { border-radius: 8px; padding: 3mm 4mm; margin: 3mm 0; font-size: 9.8pt }
.box b:first-child { display: block; margin-bottom: 1mm }
.warn { background: #FFF4E0; border-left: 4px solid #FFB547 }
.danger { background: #FFECEA; border-left: 4px solid #E5484D }
.tip { background: #E9F7F0; border-left: 4px solid #2BA471 }
.info { background: #EEF2FA; border-left: 4px solid #5B6B95 }
.cmd { display: block; background: #0B1020; color: #7FE0B4; border-radius: 8px; padding: 3mm 4mm; font-size: 9.5pt;
       margin: 2mm 0 3mm; word-break: break-all }
.cols { display: flex; gap: 6mm; align-items: flex-start } .cols > * { flex: 1 }
.shots { display: flex; gap: 6mm; justify-content: center; margin: 3mm 0 }
.qrs { display: flex; gap: 4mm; flex-wrap: wrap; margin: 3mm 0 }
.qr { display: flex; gap: 3mm; align-items: center; border: 1px solid #DDE1EA; border-radius: 10px; padding: 2.5mm;
      flex: 1 1 80mm; min-width: 0; background: #fff }
.qr .code { flex: none; width: 31mm; height: 31mm } .qr .code svg { width: 100%; height: 100% }
.qr.small .code { width: 24mm; height: 24mm }
.qr .txt { min-width: 0 } .qr b { display: block; font-size: 10.5pt }
.qr span { display: block; font-size: 8.8pt; color: #4A5370; margin: .5mm 0 }
.qr code { display: block; font-size: 7.6pt; color: #3B5BDB; word-break: break-all; margin-top: 1mm }
figure { margin: 0; display: flex; flex-direction: column; align-items: center }
figcaption { font-size: 8.5pt; color: #4A5370; text-align: center; max-width: 52mm; margin-top: 2mm }
.phone { width: 182px; height: 372px; border: 7px solid #1C1C1E; border-radius: 30px; background: #F2F2F7;
         position: relative; overflow: hidden; box-shadow: 0 5px 16px rgba(11,16,32,.2); flex: none; font-size: 9px; color: #000 }
.phone.dark { background: #0B1020; color: #F2F4F8 }
.phone.short { height: 290px }
.lock { position: absolute; inset: 0; background: linear-gradient(160deg, #2b3a6b, #0B1020) }
.nav .plus { float: right; font-size: 14px; line-height: 12px; padding: 0 4px }
.island { position: absolute; top: 5px; left: 50%; transform: translateX(-50%); width: 40px; height: 14px; background: #000; border-radius: 9px }
.sb { height: 24px; display: flex; justify-content: space-between; align-items: center; padding: 0 15px; font-size: 8px; font-weight: 700 }
.sb .vpn { background: #8E8E93; color: #fff; border-radius: 3px; padding: 0 3px; margin-right: 4px; font-size: 7px }
.nav { padding: 2px 10px; height: 15px; color: #007AFF; font-size: 9px }
.phone h5 { margin: 0 11px 7px; font-size: 15px; font-weight: 700 }
.hd { font-size: 7px; color: #6D6D72; text-transform: uppercase; margin: 5px 18px 2px }
.ft { font-size: 7px; color: #6D6D72; margin: 2px 18px 6px; line-height: 1.3 }
.grp { background: #fff; border-radius: 9px; margin: 0 8px 6px; overflow: hidden }
.dark .grp { background: #151B2E }
.row { display: flex; align-items: center; justify-content: space-between; padding: 5px 9px; font-size: 9px;
       border-bottom: .5px solid #E5E5EA; min-height: 22px }
.dark .row { border-color: #232B45 }
.row:last-child { border-bottom: none }
.row.blue { color: #007AFF }
.rt { color: #8E8E93 } .dark .rt { color: #9AA3B8 }
.chev:after { content: "›"; color: #C7C7CC; font-size: 13px; line-height: 1 }
.tg { width: 25px; height: 15px; border-radius: 8px; background: #E9E9EB; position: relative; flex: none }
.tg:after { content: ""; position: absolute; top: 1.5px; left: 1.5px; width: 12px; height: 12px; border-radius: 50%; background: #fff;
            box-shadow: 0 1px 2px rgba(0,0,0,.3) }
.tg.on { background: #34C759 } .tg.on:after { left: 11.5px }
.hl { box-shadow: inset 0 0 0 2px #FFB547; background: #FFF6E5 !important; border-radius: 6px }
.dark .hl { background: #2A2418 !important }
.n { display: inline-flex; width: 13px; height: 13px; border-radius: 50%; background: #FFB547; color: #1A1206; font-style: normal;
     font-size: 8px; font-weight: 700; align-items: center; justify-content: center; margin-right: 4px }
.dim { position: absolute; inset: 0; background: rgba(0,0,0,.38); display: flex; align-items: center; justify-content: center }
.alert { width: 148px; color: #000; background: #F2F2F7; border-radius: 12px; text-align: center; overflow: hidden }
.alert b { display: block; font-size: 9.5px; padding: 9px 9px 2px } .alert p { font-size: 7.5px; margin: 0 9px 7px; color: #333 }
.alert .btns { display: flex; border-top: .5px solid #C6C6C8 }
.alert .btns span { flex: 1; padding: 7px 0; font-size: 9px; color: #007AFF }
.alert .btns span + span { border-left: .5px solid #C6C6C8 }
.alert .btns span.hl { font-weight: 700; box-shadow: inset 0 0 0 2px #FFB547; background: #FFF6E5 !important; border-radius: 0 0 10px 0 }
.sheet { position: absolute; left: 6px; right: 6px; bottom: 8px }
.sheet .grp { margin: 0 0 6px; background: rgba(250,250,252,.98) } .sheet .row { justify-content: center; color: #007AFF }
.term { background: #111; color: #E8E8E8; font-family: Consolas, monospace; font-size: 8px; padding: 8px 9px; height: 100%; word-break: break-all }
.term .p { color: #7FE0B4 }
.pip { position: absolute; top: 150px; right: 10px; width: 92px; background: #1C1C1E; color: #fff; border-radius: 9px; padding: 6px;
       text-align: center; box-shadow: 0 4px 10px rgba(0,0,0,.35); outline: 2px solid #FFB547 }
.pip small { display: block; font-size: 6.5px; color: #aaa } .pip b { font-size: 14px; letter-spacing: 1px }
.tabs { display: flex; margin: 0 8px 8px; background: #E3E3E8; border-radius: 7px; padding: 2px }
.tabs span { flex: 1; text-align: center; padding: 3px 0; font-size: 8px; border-radius: 5px }
.tabs span.on { background: #fff; font-weight: 700 }
.btn { display: inline-block; background: #007AFF; color: #fff; border-radius: 6px; padding: 2px 7px; font-size: 8px }
.act { margin: 0 8px 6px; background: #fff; border-radius: 9px; padding: 7px 9px; font-size: 8.5px; line-height: 1.5 }
.act i { font-style: normal; color: #007AFF; background: #E8F0FE; border-radius: 4px; padding: 0 3px }
.act.hl i { background: #FFE7BF; color: #8A5A00 }
.amber { display: block; margin: 0 8px 6px; background: #FFB547; color: #1A1206; text-align: center; border-radius: 9px; padding: 7px; font-weight: 700 }
.home { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px 6px; padding: 18px 12px }
.home div { text-align: center; font-size: 7px; color: #fff }
.home i { display: block; width: 32px; height: 32px; border-radius: 8px; margin: 0 auto 2px; background: #3a4a7a }
.homebg { background: linear-gradient(160deg, #2b3a6b, #0B1020) }
.flow { display: flex; flex-wrap: wrap; gap: 2.5mm; margin: 2mm 0 4mm }
.flow div { flex: 1 1 38mm; background: #0B1020; color: #F2F4F8; border-radius: 9px; padding: 2.5mm 3mm; font-size: 9.5pt }
.flow b { color: #FFB547; font-size: 13pt; margin-right: 2mm }
.cover h1 { color: #0B1020 }
.brandline { display: flex; align-items: center; gap: 3mm; font-weight: 700; letter-spacing: 3px; color: #4A5370 }
.logo { width: 16mm; height: 16mm }
.card { border: 1px solid #DDE1EA; border-radius: 10px; padding: 3mm 4mm }
.card h3 { margin-top: 0 }
table { border-collapse: collapse; width: 100%; font-size: 9.5pt }
td, th { border-bottom: 1px solid #E4E7EE; padding: 2mm 2mm; vertical-align: top; text-align: left }
th { background: #0B1020; color: #fff; font-weight: 600 }
.arrow { align-self: center; font-size: 22pt; color: #FFB547; flex: none !important }
.mini { zoom: .74 }
.ill { font-size: 8pt; color: #8A93A8; text-align: center; margin-top: 1mm }
"""


def build():
    (OUT / "qr").mkdir(parents=True, exist_ok=True)
    P = []

    # 1 · Copertina
    P.append(page(1, f"""
<div class="brandline">{LOGO}<span>ALBA</span></div>
<h1>Installare Alba su iPhone<br>senza computer</h1>
<p class="lead" style="font-size:12.5pt">Guida passo passo con <b>SideInstaller</b>, per iPhone con <b>iOS 27 o successivo</b>.
Aggiornata al 18 dicembre 2026.</p>
<div class="cols" style="margin-top:6mm">
 <div class="card"><h3>Cosa ti serve</h3><ul>
  <li>Un iPhone con <b>iOS 27</b> o successivo</li>
  <li>Una rete <b>Wi-Fi</b></li>
  <li>Un <b>Apple Account</b>, meglio uno secondario (passo 1)</li>
  <li>Un <b>tag NFC</b> adesivo, uno qualsiasi</li>
  <li>Mezz'ora di tempo, <b>di giorno</b></li></ul></div>
 <div class="card"><h3>Prima di iniziare</h3>
  <p>Alba è una sveglia: falla funzionare bene prima di fidarti. La prima notte tieni anche una <b>sveglia di riserva</b>.</p>
  <p>Con un Apple Account gratuito le app installate così <b>scadono dopo 7 giorni</b>. Il passo 7 le rinnova da sole: non saltarlo.</p></div>
</div>
<h3>Il percorso</h3>
<div class="flow">
 <div><b>0</b>Modalità sviluppatore</div><div><b>1</b>Apple Account</div><div><b>2</b>Due app gratuite</div><div><b>3</b>Tunnel Loopback</div>
 <div><b>4</b>SideInstaller</div><div><b>5</b>Installa Alba</div><div><b>6</b>Configura Alba</div><div><b>7</b>Rinnovo automatico</div>
</div>
<div class="box tip"><b>Come usare i QR</b>Inquadra un QR con la Fotocamera dell'iPhone e tocca il link che compare.
Se stai leggendo la guida sull'iPhone stesso, tocca direttamente il riquadro: ogni QR è anche un link, e sotto c'è l'indirizzo scritto.</div>
<div class="qrs">{qr("guida", "Testo e PDF sempre aggiornati")}{qr("alba1tap", "Serve al passo 5, quando SideInstaller è già installato")}</div>
<p class="ill">Le schermate in questa guida sono illustrazioni semplificate: sul tuo iPhone testi e aspetto possono essere un po' diversi.
Hai un telefono Android? Vai a pagina 11: basta un file.</p>
""", "cover"))

    # 2 · Passo 0 · Modalità sviluppatore
    p_priv = phone(grp(row("Servizi di localizzazione", "Attivi"), row("Tracciamento"), hd="")
                   + grp(row("Contatti"), row("Calendari"), row("Foto"))
                   + grp(row("Modalità sviluppatore", "chev", hl=True, n=2), row("Modalità di isolamento", "No"), hd="Sicurezza"),
                   "Privacy e sicurezza", "Impostazioni", caption="① Impostazioni › Privacy e sicurezza, ② in fondo: Modalità sviluppatore")
    p_toggle = phone(grp(row("Modalità sviluppatore", "on", hl=True, n=3),
                         ft="Consente di usare app di sviluppo. Riduce la sicurezza dell'iPhone."),
                     "Modalità sviluppatore", "Privacy e sicurezza",
                     overlay=alert("Riavviare l'iPhone?", "Per attivare la Modalità sviluppatore l'iPhone deve riavviarsi.", ["Annulla", "Riavvia"]),
                     caption="③ Attiva l'interruttore e tocca Riavvia")
    p_on = phone('<div class="lock"></div>',
                 overlay=alert("Attivare la Modalità sviluppatore?", "Riduce la sicurezza dell'iPhone.", ["Annulla", "Attiva"]),
                 caption="④ Dopo il riavvio: Attiva, poi il codice dell'iPhone")
    P.append(page(2, step(0, "Attiva la Modalità sviluppatore",
                          "Senza questa opzione l'iPhone non apre le app installate fuori dall'App Store. Si attiva una volta sola.") + f"""
<ol class="s">
 <li>Apri <b class="k">Impostazioni</b> › <b class="k">Privacy e sicurezza</b>.</li>
 <li>Scorri fino in fondo, nella sezione <i>Sicurezza</i>, e tocca <b class="k">Modalità sviluppatore</b>.</li>
 <li>Accendi l'interruttore. L'iPhone chiede di riavviarsi: tocca <b class="k">Riavvia</b>.</li>
 <li>Dopo il riavvio sblocca l'iPhone: compare una richiesta. Tocca <b class="k">Attiva</b> e inserisci il codice dell'iPhone.</li>
</ol>
<div class="shots">{p_priv}{p_toggle}{p_on}</div>
<div class="box warn"><b>Non trovi «Modalità sviluppatore»?</b>È normale se sull'iPhone non è mai stata installata un'app di sviluppo.
La voce compare da sola al <b>passo 4</b>, quando siboot aspetta l'abbinamento: attivala in quel momento.
L'iPhone si riavvia; dopo, apri di nuovo <b>a-Shell mini</b>, scrivi <code>siboot</code> e premi Invio per ripartire da dove eri.</div>
"""))

    # 3 · Passo 1 · Apple Account
    P.append(page(3, step(1, "Scegli l'Apple Account da usare",
                          "SideInstaller firma le app con un Apple Account gratuito. Ti consigliamo di crearne uno solo per questo.") + f"""
<h3>Perché un account secondario</h3>
<ul>
 <li>La password la scrivi in <b>siboot</b> e in <b>SideInstaller</b>, due progetti indipendenti, non di Apple.
     I loro autori dichiarano che resta sull'iPhone, ma nessuno lo ha verificato per te.</li>
 <li>Se usi già quell'account con <b>Sideloadly, AltStore o SideStore</b>, il nuovo certificato può far smettere di aprirsi
     le app installate in quel modo. Un account gratuito ha un solo certificato.</li>
 <li>Con un account gratuito valgono questi limiti: al massimo <b>3 app</b> installate così (SideInstaller + Alba ne usano 2),
     al massimo <b>10 app nuove a settimana</b>, e ogni app <b>scade dopo 7 giorni</b> se non la rinnovi.</li>
</ul>
<h3>Come crearlo</h3>
<ol class="s">
 <li>Apri il link qui sotto e tocca <b class="k">Crea il tuo Apple Account</b>.</li>
 <li>Inserisci nome, data di nascita, un indirizzo <b>email che non usi già</b> per un altro Apple Account e una password.</li>
 <li>Aggiungi un numero di telefono e conferma i codici che ricevi via email e SMS.</li>
</ol>
<div class="qrs">{qr("account", "Pagina ufficiale di Apple")}</div>
<div class="box info"><b>Non serve entrare con questo account nelle Impostazioni dell'iPhone.</b>
Il tuo account principale (iCloud, App Store, foto) resta com'è. Quello nuovo lo scriverai solo dentro siboot e SideInstaller.
Tieni a portata di mano email, password e telefono: al passo 4 ti servirà il <b>codice di verifica</b>.</div>
<div class="box danger"><b>Se SideInstaller dice «A certificate already exists»</b>
quell'Apple Account è già usato da un altro strumento di installazione. Fermati e usa un altro account,
altrimenti le app installate con l'altro strumento potrebbero smettere di aprirsi.</div>
"""))

    # 4 · Passi 2 e 3 · App Store e Loopback
    p_wg = phone(grp(row("Nessun tunnel", "")),
                 "WireGuard", plus=True, overlay='<div class="dim" style="align-items:flex-end"><div class="sheet">'
                 + grp(row("Create from file or archive", "", hl=True, n=2), row("Create from QR code", ""), row("Create from scratch", ""))
                 + grp(row("<b>Cancel</b>", "")) + "</div></div>",
                 caption="② In WireGuard: + › Create from file or archive (o «Crea da file o archivio»)")
    p_wg2 = phone(grp(row("Loopback", "on", hl=True, n=4)), "WireGuard", vpn=True,
                  caption="④ Accendi Loopback: in alto compare «VPN»")
    P.append(page(4, step(2, "Installa due app gratuite dall'App Store",
                          "Servono entrambe. Sono app normali dell'App Store, quindi non scadono mai.") + f"""
<div class="qrs">{qr("wireguard", "Il tunnel che collega SideInstaller all'iPhone")}{qr("ashell", "Il terminale da cui parte siboot. Se dà problemi usa «a-Shell», la versione completa")}</div>
""" + step(3, "Prepara il tunnel «Loopback»",
           "È una VPN che resta dentro l'iPhone: non manda i tuoi dati a nessun server. Serve a SideInstaller per parlare con l'iPhone.") + f"""
<div class="cols"><div>
<ol class="s">
 <li>Scarica <b>Loopback.conf</b> dal QR qui sotto. Safari lo salva in <b class="k">File</b> › <b class="k">Download</b>.</li>
 <li>Apri WireGuard, tocca <b class="k">+</b> e poi <b class="k">Create from file or archive</b>. Scegli Loopback.conf da Download.</li>
 <li>iOS chiede di aggiungere una configurazione VPN: tocca <b class="k">Consenti</b> e inserisci il codice.</li>
 <li>Accendi l'interruttore di <b>Loopback</b>.</li>
</ol>
{qr("loopback", "Il file del tunnel, dal sito ufficiale di SideInstaller", small=True)}
<div class="box warn"><b>Da ricordare</b>Loopback funziona solo con il <b>Wi-Fi</b> e solo mentre SideInstaller o siboot sono aperti.
La <b>modalità aereo</b> lo spegne.</div>
</div><div class="shots" style="flex:none;margin:0">{p_wg}{p_wg2}</div></div>
"""))

    # 5 · Passo 4 · siboot (parte 1)
    p_term = phone(f'<div class="term"><span class="p">[~]$</span> {SIBOOT}<br><br>siboot: avvio…</div>', dark=True,
                   overlay=alert("«a-Shell mini» vuole trovare dispositivi sulla rete locale", "", ["Non consentire", "Consenti"]),
                   caption="② Incolla il comando e premi Invio, poi Consenti")
    p_siboot = phone('<div class="tabs"><span class="on">Install</span><span>My apps</span><span>Pairing</span></div>'
                     + grp(row("SideInstaller", '<span class="btn">Install</span>', hl=True, n=3), row("SideStore", '<span class="btn">Install</span>'),
                           row("LiveContainer + SideStore", '<span class="btn">Install</span>')),
                     "siboot", caption="③ Scheda Install › SideInstaller › Install")
    P.append(page(5, step(4, "Installa SideInstaller con siboot",
                          "siboot è un piccolo programma che gira dentro a-Shell mini. Installa SideInstaller firmandolo con il tuo Apple Account, senza computer.") + f"""
<ol class="s">
 <li>Controlla che il <b>Wi-Fi</b> e <b>Loopback</b> in WireGuard siano accesi.</li>
 <li>Apri <b>a-Shell mini</b>, incolla questo comando e premi <b class="k">Invio</b>. Se a-Shell chiede l'accesso alla rete locale, tocca <b class="k">Consenti</b>.</li>
</ol>
<code class="cmd">{SIBOOT}</code>
<p style="font-size:9.5pt">Per non scriverlo a mano apri la pagina di installazione di SideInstaller: spunta <i>I have read and accept the Terms of Service</i>
e tocca <b class="k">Copy</b> accanto al comando.</p>
<div class="qrs">{qr("install", "Dal sito ufficiale: il comando con il tasto Copy", small=True)}</div>
<ol class="s" start="3"><li>Si apre la pagina di siboot. Vai nella scheda <b class="k">Install</b>, scegli <b>SideInstaller</b> e tocca <b class="k">Install</b>.</li></ol>
<div class="shots">{p_term}{p_siboot}</div>
<div class="box danger"><b>Sicurezza</b>Il sito vero è <b>sideinstaller.net</b>: <b>sideinstaller.com è falso</b>.
Incolla solo comandi che puntano a <code>github.com/FrizzleM</code>. Nella pagina di installazione <b>non usare</b> la sezione
<i>Legacy Enterprise certificates</i>: sono certificati aziendali di altri, revocati di continuo.</div>
"""))

    # 6 · Passo 4 · abbinamento e accesso
    p_pair = phone(grp(row("Modalità sviluppatore", "on"))
                   + grp(row("Pair with siboot", "chev", hl=True, n=5, blue=True), hd="Abbinamento"),
                   "Modalità sviluppatore", "Privacy e sicurezza",
                   overlay='<div class="pip"><small>siboot · codice</small><b>123 456</b></div>',
                   caption="④ Il codice nella finestrella, ⑤ Pair with siboot in Impostazioni")
    p_trust = phone(grp(row("Apple Development: nuovo@…", "chev"), hd="App sviluppatore"),
                    "VPN e gestione dispositivi", "Generali",
                    overlay=alert("Autorizzare «Apple Development: nuovo@…»?", "Le app di questo sviluppatore potranno essere usate.",
                                  ["Annulla", "Autorizza"]),
                    caption="⑦ Generali › VPN e gestione dispositivi › Autorizza")
    P.append(page(6, step("4", "Abbina l'iPhone e accedi",
                          "Solo la prima volta: l'iPhone si «abbina con se stesso». È la novità di iOS 27 che rende inutile il computer.") + f"""
<ol class="s" start="4">
 <li>Tocca <b class="k">Start pairing</b>. Compare una finestrella (Picture in Picture) con un <b>codice di 6 cifre</b>. Lasciala aperta.</li>
 <li>Apri <b class="k">Impostazioni</b> › <b class="k">Privacy e sicurezza</b> › <b class="k">Modalità sviluppatore</b>, scorri in fondo e tocca
     <b class="k">Pair with siboot</b>. Inserisci il codice dell'iPhone e poi le 6 cifre. Quando risulta abbinato, torna in a-Shell mini.</li>
 <li>Accedi con l'Apple Account del passo 1: email, password e <b>codice di verifica</b>. Se l'account ha più team, scegli il tuo.</li>
 <li>Solo la prima volta: <b class="k">Impostazioni</b> › <b class="k">Generali</b> › <b class="k">VPN e gestione dispositivi</b>,
     tocca l'account sotto <i>App sviluppatore</i> e poi <b class="k">Autorizza</b>.</li>
 <li>Tieni a-Shell mini <b>in primo piano</b> finché non ha finito: in background iOS lo ferma. Alla fine trovi l'icona di
     <b>SideInstaller</b> nella schermata Home.</li>
</ol>
<div class="shots">{p_pair}{p_trust}</div>
<div class="box tip"><b>La tua rete di sicurezza</b>a-Shell mini viene dall'App Store e non scade mai. Se un giorno SideInstaller non si apre più,
apri a-Shell mini, scrivi <code>siboot</code> e reinstallalo o rinnovalo dalla scheda <i>My apps</i>, sempre senza computer.</div>
"""))

    # 7 · Passo 5 · Installa Alba
    mini_safari = phone('<div style="padding:10px"><div style="background:#fff;border-radius:8px;padding:8px;font-size:8px">'
                        '<b>sideinstaller.net</b><br>Installa da:<br><span style="color:#3B5BDB;word-break:break-all">github.com/…/ultima/Alba.ipa</span>'
                        '<br><br><span class="btn">Open SideInstaller</span></div></div>',
                        overlay=alert("Aprire in «SideInstaller»?", "", ["Annulla", "Apri"]))
    mini_si = phone('<div style="height:300px"></div>', "SideInstaller",
                    overlay=alert("Installare Alba?", "Alba.ipa da github.com", ["Annulla", "Installa"]))
    mini_home = phone('<div class="home">' + "".join(f"<div><i></i>App</div>" for _ in range(7))
                      + '<div><i style="background:#0B1020;outline:2px solid #FFB547">' + LOGO.replace('class="logo"', 'style="width:32px;height:32px"')
                      + '</i>Alba</div></div>', dark=True)
    P.append(page(7, step(5, "Installa Alba",
                          "SideInstaller scarica l'ultima versione di Alba e la installa. Il link è sempre lo stesso: punta sempre all'ultima versione.") + f"""
<ol class="s">
 <li>Con <b>Loopback</b> acceso apri <b>SideInstaller</b> e accedi con lo stesso Apple Account.</li>
 <li>Apri il link <b>Installa Alba con un tocco</b>. La pagina apre SideInstaller: tocca <b class="k">Apri</b>, poi conferma l'installazione.
     SideInstaller chiede sempre conferma prima di installare.</li>
 <li>Aspetta la fine: l'icona di <b>Alba</b> compare nella schermata Home.</li>
</ol>
<div class="shots mini">
 <div style="text-align:center"><div style="width:120px;height:120px;margin:120px auto 0">{segno.make(LINK["alba1tap"][0], error="m").svg_inline(scale=4, border=1, dark="#0B1020", omitsize=True)}</div><p style="font-size:11px;margin-top:6px">Inquadra il QR<br>o tocca il link</p></div>
 <span class="arrow">→</span>{mini_safari}<span class="arrow">→</span>{mini_si}<span class="arrow">→</span>{mini_home}
</div>
<div class="qrs">{qr("alba1tap", "Apre SideInstaller con l'ultima versione di Alba")}</div>
<div class="box info"><b>Se il link non apre SideInstaller</b>scarica il file con il QR qui sotto (finisce in File › Download).
In SideInstaller scegli l'opzione per installare un <b>.ipa personale</b> («Custom .ipa») e seleziona <b>Alba.ipa</b>.</div>
<div class="qrs">{qr("ipa", "Il file di Alba per iPhone, sempre l'ultima versione", small=True)}</div>
<div class="box tip"><b>SideStore non ti serve.</b>SideInstaller offre anche di installare SideStore: per Alba non è necessario,
e così risparmi uno dei 3 posti dell'account gratuito.</div>
"""))

    # 8 · Passo 6 · Configura Alba
    p_tag = phone(grp(row("Nessun tag registrato", "")) + '<span class="amber">+ Aggiungi tag</span>'
                  + grp(row("Codice segreto", "•••• Copia"), hd="Da inserire in ogni automazione NFC"),
                  "Tag", dark=True, caption="② Scheda Tag › Aggiungi tag: Alba mostra il codice segreto")
    p_auto = phone('<div class="act">Quando: <i>NFC · Tag bagno</i><br>Esegui immediatamente</div>'
                   '<div class="act hl"><b>Alba</b> · Spegni sveglia<br>Nome tag: <i>bagno</i><br>Codice segreto: <i>incollato</i></div>',
                   "Automazione", "Comandi Rapidi", caption="③ Comandi Rapidi: automazione NFC con l'azione Spegni sveglia")
    P.append(page(8, step(6, "Configura Alba",
                          "Alba ti guida passo per passo. Ecco cosa fare al primo avvio.") + f"""
<ol class="s">
 <li>Apri Alba e concedi il permesso <b>Sveglie</b> (obbligatorio) e le <b>notifiche</b> (servono anche per l'avviso di scadenza).</li>
 <li>Scheda <b class="k">Tag</b> › <b class="k">Aggiungi tag</b>. Dai un nome al tag: Alba mostra il <b>codice segreto</b> con i pulsanti per copiarlo.</li>
 <li>Crea l'automazione in <b>Comandi Rapidi</b>: <b class="k">Automazione</b> › <b class="k">+</b> › <b class="k">NFC</b> › <b class="k">Scansiona</b>,
     avvicina il tag e dagli lo stesso nome. Scegli <b class="k">Esegui immediatamente</b> › <b class="k">Avanti</b> ›
     <b class="k">Nuova automazione vuota</b> › <b class="k">Aggiungi azione</b>, cerca <b>Alba</b> e scegli <b>Spegni sveglia</b>.
     Compila <b>Nome tag</b> e <b>Codice segreto</b> (incollato da Alba) e tocca <b class="k">Fine</b>.</li>
 <li>Torna in Alba e tocca <b class="k">Prova</b>: avvicinando il tag deve comparire «Funziona!».</li>
 <li>Imposta la <b>posizione di casa</b> e la tua prima sveglia. Poi fai una prova vera: una sveglia tra 5 minuti, spenta con il tag.</li>
</ol>
<div class="shots">{p_tag}{p_auto}</div>
<div class="box warn"><b>Avevi già Alba installata in un altro modo?</b>La nuova Alba può comparire come seconda app.
Configura e prova la nuova, poi nella <b>vecchia</b> spegni tutte le sveglie, elimina la sua automazione in Comandi Rapidi
ed elimina la vecchia app. Altrimenti suonano tutte e due.</div>
"""))

    # 9 · Passo 7 · Rinnovo automatico
    p_sc = phone('<div class="act hl"><b>Imposta VPN</b><br><i>Connetti</i> · <i>Loopback</i></div>'
                 '<div class="act hl"><b>Attendi</b> <i>3</i> secondi</div>'
                 '<div class="act hl"><b>Refresh All Apps</b><br><span style="color:#8E8E93">SideInstaller</span></div>',
                 "Rinnova Alba", "Comandi", short=True, caption="① Il comando «Rinnova Alba» con tre azioni")
    p_au = phone(grp(row("Ora del giorno", "21:00"), row("Ripeti", "Ogni giorno"), row("Esegui immediatamente", "on", hl=True)),
                 "Nuova automazione", "Automazione", short=True, caption="② Automazione: ogni giorno, Esegui immediatamente")
    P.append(page(9, step(7, "Rinnovo automatico ogni giorno",
                          "Con l'account gratuito Alba scade dopo 7 giorni. Questa automazione la rinnova ogni giorno, da sola.") + f"""
<h3>1 · Crea il comando «Rinnova Alba»</h3>
<ol class="s">
 <li>Apri <b>Comandi Rapidi</b> › scheda <b class="k">Comandi</b> › <b class="k">+</b>. Chiamalo «Rinnova Alba».</li>
 <li>Aggiungi l'azione <b class="k">Imposta VPN</b> («Set VPN»): scegli <b>Connetti</b> e <b>Loopback</b>.</li>
 <li>Aggiungi <b class="k">Attendi</b> e imposta <b>3 secondi</b>.</li>
 <li>Aggiungi l'azione di SideInstaller <b class="k">Refresh All Apps</b> (le azioni di SideInstaller hanno il nome in inglese).</li>
</ol>
<h3>2 · Fallo partire ogni giorno</h3>
<ol class="s">
 <li>Scheda <b class="k">Automazione</b> › <b class="k">+</b> › <b class="k">Ora del giorno</b>. Scegli un orario in cui sei a casa sul Wi-Fi,
     per esempio le 21:00, e <b>Ogni giorno</b>.</li>
 <li>Scegli <b class="k">Esegui immediatamente</b>, poi il comando <b>Rinnova Alba</b>.</li>
</ol>
<div class="shots">{p_sc}{p_au}</div>
<div class="box warn"><b>Controllo settimanale</b>Una volta a settimana apri SideInstaller con Loopback acceso e guarda i <b>giorni rimasti</b>
di Alba e di SideInstaller. Anche Alba mostra la scadenza in <i>Impostazioni</i> e ti avvisa 2 giorni prima e il giorno prima
(il messaggio parla di Sideloadly: con questo metodo vuol dire «rinnova da SideInstaller»).
Se SideInstaller stesso sta per scadere, rinnovalo da a-Shell mini con <code>siboot</code> › <i>My apps</i>.</div>
<div class="box info"><b>A mano</b>In qualsiasi momento: Loopback acceso, apri SideInstaller e rinnova. Oppure chiedi a Siri
«Refresh my apps with SideInstaller».</div>
"""))

    # 10 · Aggiornare e problemi comuni
    P.append(page(10, """
<div class="step"><span class="badge">↻</span><div><h2>Aggiornare Alba</h2>
<p class="lead">Quando esce una nuova versione, il link è lo stesso: punta sempre all'ultima.</p></div></div>
<ol class="s">
 <li>Loopback acceso, apri SideInstaller.</li>
 <li>Apri di nuovo <b>Installa Alba con un tocco</b> (pagina 7) e conferma.</li>
 <li>La nuova versione sostituisce la vecchia: <b>sveglie, tag e storico restano</b>, se usi sempre lo stesso Apple Account.</li>
</ol>
<div class="box danger"><b>Non cambiare Apple Account</b>Con un altro account Alba diventa un'app diversa: dati da rifare da zero.</div>
<h3>Problemi comuni</h3>
<table>
<tr><th style="width:38%">Cosa succede</th><th>Cosa fare</th></tr>
<tr><td>Alba o SideInstaller non si aprono</td><td>Sono scaduti. Loopback acceso, apri SideInstaller e rinnova. Se è SideInstaller a non aprirsi,
apri a-Shell mini, scrivi <code>siboot</code> e rinnova o reinstalla dalla scheda <i>My apps</i>.</td></tr>
<tr><td>Errori di connessione o «Loopback» che non risponde</td><td>Wi-Fi acceso, modalità aereo spenta, Loopback acceso in WireGuard, SideInstaller aperto.</td></tr>
<tr><td>«Un'altra app risponde a WireGuard»</td><td>Una sola app alla volta usa il tunnel: chiudi SideStore o siboot dal multitasking.</td></tr>
<tr><td>Bloccato su «Sign in» o «Sign the app»</td><td>Segnalato da diversi utenti a dicembre 2026. Riprova più tardi; se continua, chiedi nel Discord di SideInstaller.</td></tr>
<tr><td>Dopo un aggiornamento o un ripristino di iOS non funziona più</td><td>L'abbinamento può scadere: ripeti il passo 4 dall'abbinamento.</td></tr>
<tr><td>Non trovo «Modalità sviluppatore»</td><td>Compare al passo 4, quando siboot aspetta l'abbinamento (vedi passo 0).</td></tr>
<tr><td>«A certificate already exists»</td><td>L'Apple Account è usato anche da un altro strumento: usa un account dedicato (passo 1).</td></tr>
<tr><td>Il tag non spegne la sveglia</td><td>Il tag funziona solo a telefono <b>sbloccato</b>: premi Stop, sblocca e avvicina il tag entro 60 secondi.
Controlla in Alba con <b>Prova</b>.</td></tr>
</table>
<div class="qrs">""" + qr("discord", "Comunità ufficiale del progetto SideInstaller (in inglese)", small=True) + "</div>"))

    # 11 · Android
    P.append(page(11, """
<div class="step"><span class="badge">A</span><div><h2>Hai un telefono Android?</h2>
<p class="lead">Su Android basta un file: niente Apple Account, niente rinnovi, non scade mai. Serve Android 13 o successivo.</p></div></div>
<div class="qrs">""" + qr("apk", "Il file di Alba per Android, sempre l'ultima versione") + """</div>
<div class="cols"><div><ol class="s">
 <li>Apri il link con il telefono Android: il file <b>Alba.apk</b> si scarica.</li>
 <li>Sui Samsung: <b class="k">Impostazioni</b> › <b class="k">Sicurezza e privacy</b> › <b class="k">Blocco automatico</b> deve essere <b>spento</b>,
     altrimenti l'installazione viene bloccata. Puoi riaccenderlo dopo.</li>
 <li>Apri <b>Alba.apk</b> (dalle notifiche o da <i>Archivio</i> › <i>Download</i>) e consenti <b class="k">Installa app sconosciute</b> per l'app che lo apre.</li>
 <li>Tocca <b class="k">Installa</b>. Se Play Protect avvisa, scegli i dettagli e installa comunque: è normale per le app fuori dal Play Store.</li>
</ol></div>""" + phone(grp(row("Consenti da questa fonte", "on", hl=True, n=3)), "Installa app sconosciute", "Chrome", short=True,
                       caption="③ Consenti l'installazione per l'app che apre il file") + """</div>
<h3>Primo avvio</h3>
<ol class="s">
 <li>Consenti le <b>notifiche</b>. In <b class="k">Impostazioni</b> › <b class="k">Telefono</b> di Alba tutte le righe devono dire «✓ a posto»:
     tocca quelle rosse (notifiche a schermo intero, batteria senza restrizioni, NFC attivo).</li>
 <li>In Android: <i>Batteria › Limiti utilizzo in background › App mai in sospensione</i>, aggiungi Alba.</li>
 <li>Scheda <b class="k">Tag</b> › <b class="k">Aggiungi</b>: dai un nome e appoggia il tag al centro del retro del telefono. Poi <b class="k">Prova</b>.</li>
</ol>
<div class="box tip"><b>Aggiornare</b>Scarica di nuovo il file dallo stesso link e installalo sopra: sveglie, tag e storico restano.</div>
<div class="box warn"><b>Non usare mai «Arresto forzato» su Alba</b>Cancella le sveglie programmate. Chiuderla dal multitasking invece va bene.</div>
"""))

    # 12 · Tutti i link
    P.append(page(12, """
<div class="step"><span class="badge">🔗</span><div><h2>Tutti i link</h2>
<p class="lead">Inquadra il QR oppure scrivi l'indirizzo. Toccando un riquadro nel PDF si apre il link.</p></div></div>
<div class="qrs">""" + "".join(qr(k, small=True) for k in
                                ["alba1tap", "ipa", "apk", "wireguard", "ashell", "loopback", "install", "account", "discord", "guida"])
                  + """</div>
<p class="ill">SideInstaller, siboot, WireGuard e a-Shell sono progetti indipendenti, non collegati ad Alba né ad Apple.
Apple, iPhone e iOS sono marchi di Apple Inc.</p>
"""))

    doc = f'<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><title>Installare Alba senza computer</title><style>{CSS}</style></head><body>{"".join(P)}</body></html>'
    tmp = pathlib.Path(tempfile.gettempdir()) / "alba-guida"
    tmp.mkdir(exist_ok=True)
    src = tmp / "guida.html"
    src.write_text(doc, encoding="utf-8")
    PDF.unlink(missing_ok=True)
    # profilo separato: senza, un Edge già aperto riceve il comando; il lanciatore esce subito, quindi si aspetta il file
    subprocess.run([str(EDGE), "--headless=new", "--disable-gpu", "--no-pdf-header-footer", f"--user-data-dir={tmp / 'profilo'}",
                    f"--print-to-pdf={PDF}", src.as_uri()], check=True, timeout=120)
    for _ in range(120):
        time.sleep(0.5)
        if PDF.exists() and PDF.stat().st_size > 0:
            time.sleep(1)
            break
    else:
        raise SystemExit("Edge non ha scritto il PDF")
    print("Scritto", PDF)


if __name__ == "__main__":
    build()
