"""Genera i suoni di Alba (WAV PCM 16 bit mono, 22.050 Hz) usando solo la libreria standard.

File brevi: AlarmKit li ripete in loop finche' la sveglia non viene fermata (verificato col prototipo),
cosi' l'IPA resta leggera. La progressiva la fa l'app alzando il volume del player (Guardiano),
quindi non servono file a volumi diversi.

Uso: python genera_suoni.py <cartella_destinazione>
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 22050  # basta per suonerie, dimezza il peso rispetto a 44.1 kHz
PICCO = 0.95  # margine per non saturare


def scrivi(path, campioni, guadagno=1.0):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s * guadagno)) * 32767)) for s in campioni))


def normalizza(campioni):
    picco = max(abs(s) for s in campioni)
    return [PICCO * s / picco for s in campioni]


def dolce(secondi=4.0):
    """Carillon morbido: due note che sfumano, ripetute ogni 2 s."""
    note = [(0.0, 1046.5), (0.5, 1318.5), (2.0, 1046.5), (2.5, 1568.0)]
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        s = 0.0
        for inizio, f in note:
            dt = t - inizio
            if 0 <= dt < 1.5:
                attacco = min(1.0, dt / 0.01)  # niente click all'inizio della nota
                s += attacco * math.exp(-3.0 * dt) * (math.sin(2 * math.pi * f * dt) + 0.3 * math.sin(4 * math.pi * f * dt))
        out.append(s)
    return normalizza(out)


def normale(secondi=4.0):
    """Bip-bip doppio a 880 Hz con armonica (la suoneria del prototipo, in loop da 4 s)."""
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        fase = t % 1.0
        acceso = fase < 0.15 or 0.25 <= fase < 0.40
        out.append(0.7 * math.sin(2 * math.pi * 880 * t) + 0.2 * math.sin(2 * math.pi * 1760 * t) if acceso else 0.0)
    return normalizza(out)


def energica(secondi=3.0):
    """Tre bip rapidi e acuti ogni 0,75 s."""
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        fase = t % 0.75
        acceso = any(a <= fase < a + 0.08 for a in (0.0, 0.12, 0.24))
        out.append(0.6 * math.sin(2 * math.pi * 1320 * t) + 0.3 * math.sin(2 * math.pi * 2640 * t) if acceso else 0.0)
    return normalizza(out)


def suona_note(secondi, note, timbro):
    """Somma di note (inizio s, frequenza Hz) col timbro dato, normalizzata."""
    out = [0.0] * int(secondi * RATE)
    for inizio, f in note:
        for n in range(int(inizio * RATE), len(out)):
            dt = n / RATE - inizio
            v = timbro(f, dt)
            if v is None:
                break
            out[n] += v
    return normalizza(out)


def marimba(f, dt):
    if dt > 1.2:
        return None
    attacco = min(1.0, dt / 0.004)
    return attacco * math.exp(-5.0 * dt) * (math.sin(2 * math.pi * f * dt) + 0.35 * math.exp(-20 * dt) * math.sin(2 * math.pi * 4 * f * dt))


def campana(f, dt):
    if dt > 2.5:
        return None
    attacco = min(1.0, dt / 0.003)
    parziali = ((1.0, 1.0), (2.76, 0.5), (5.40, 0.25), (8.93, 0.12))
    return attacco * sum(a * math.exp(-(1.6 + r) * dt) * math.sin(2 * math.pi * f * r * dt) for r, a in parziali)


def chiaro(secondi=4.8):
    """Mattino chiaro: arpeggio di marimba in do maggiore che sale e scende."""
    scala = [523.3, 659.3, 784.0, 1046.5, 784.0, 659.3]
    return suona_note(secondi, [(i * 0.4, f) for i, f in enumerate(scala * 2)], marimba)


def brezza(secondi=6.0):
    """Brezza: accordi morbidi (do maggiore 7, la minore 7) con attacco lento."""
    accordi = [(0.0, [261.6, 329.6, 392.0, 493.9]), (3.0, [220.0, 261.6, 329.6, 392.0])]
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        s = 0.0
        for inizio, freq in accordi:
            dt = t - inizio
            if 0 <= dt < 3.0:
                inviluppo = math.sin(math.pi * dt / 3.0) ** 2  # sale e scende, il loop resta morbido
                s += inviluppo * sum(math.sin(2 * math.pi * f * t) + 0.5 * math.sin(2 * math.pi * f * 1.003 * t) for f in freq)
        out.append(s)
    return normalizza(out)


def campanelli(secondi=4.0):
    """Campanelli: due rintocchi doppi ogni 2 s."""
    note = [(0.0, 784.0), (0.25, 1174.7), (2.0, 784.0), (2.25, 1174.7)]
    return suona_note(secondi, note, campana)


def allegro(secondi=3.2):
    """Allegro: motivo veloce di marimba in sedicesimi, acuto e insistente."""
    motivo = [1046.5, 1318.5, 1568.0, 1318.5, 1046.5, 1568.0, 2093.0, 1568.0]
    return suona_note(secondi, [(i * 0.1, f) for i, f in enumerate(motivo * 4)], marimba)


def pizzico(f, dt):
    """Corda pizzicata: le armoniche alte si spengono prima della fondamentale."""
    if dt > 2.5:
        return None
    attacco = min(1.0, dt / 0.002)
    return attacco * sum(math.exp(-(1.2 + k) * dt) / k * math.sin(2 * math.pi * k * f * dt) for k in range(1, 6))


def vibrafono(f, dt):
    if dt > 3.0:
        return None
    attacco = min(1.0, dt / 0.005)
    tremolo = 0.85 + 0.15 * math.sin(2 * math.pi * 5.5 * dt)
    return attacco * math.exp(-1.5 * dt) * tremolo * (math.sin(2 * math.pi * f * dt) + 0.15 * math.exp(-6 * dt) * math.sin(2 * math.pi * 4 * f * dt))


def piano(f, dt):
    """Piano elettrico: fondamentale con seconda e terza armonica che sfumano in fretta."""
    if dt > 1.1:
        return None
    attacco = min(1.0, dt / 0.003)
    return attacco * math.exp(-4.0 * dt) * (math.sin(2 * math.pi * f * dt) + 0.4 * math.exp(-8 * dt) * math.sin(4 * math.pi * f * dt)
                                            + 0.1 * math.exp(-12 * dt) * math.sin(6 * math.pi * f * dt))


def rintocco(f, dt):
    """Colpo breve su una campanella di metallo (sveglia meccanica)."""
    if dt > 0.2:
        return None
    attacco = min(1.0, dt / 0.001)
    return attacco * math.exp(-25 * dt) * sum(a * math.sin(2 * math.pi * f * r * dt) for r, a in ((1.0, 1.0), (2.76, 0.4), (5.4, 0.2)))


def arpa(secondi=6.0):
    """Arpa: arpeggio lento pentatonico (do maggiore, poi la minore) di corde pizzicate."""
    note = [(0.0, 523.3), (0.3, 659.3), (0.6, 784.0), (0.9, 1046.5),
            (2.4, 440.0), (2.7, 523.3), (3.0, 659.3), (3.3, 784.0)]
    return suona_note(secondi, note, pizzico)


def rugiada(secondi=6.0):
    """Rugiada: vibrafono con tremolo, due frasi lente di tre note e una lunga pausa."""
    note = [(0.0, 698.5), (0.5, 880.0), (1.0, 1046.5), (2.0, 659.3), (2.5, 784.0), (3.0, 1046.5)]
    return suona_note(secondi, note, vibrafono)


def digitale(secondi=4.0):
    """Digitale: quattro bip da orologio digitale (1600 Hz) ogni secondo."""
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        fase = t % 1.0
        p = fase % 0.125
        if fase < 0.5 and p < 0.07:
            rampa = min(1.0, p / 0.003, (0.07 - p) / 0.003)  # niente click ai bordi del bip
            out.append(rampa * (math.sin(2 * math.pi * 1600 * t) + 0.3 * math.sin(2 * math.pi * 4800 * t)))
        else:
            out.append(0.0)
    return normalizza(out)


def melodia(secondi=4.8):
    """Melodia: due frasi di piano elettrico (do maggiore, re minore) a passo tranquillo."""
    frasi = [(0.0, [392.0, 523.3, 659.3, 784.0, 659.3, 523.3]), (2.4, [440.0, 587.3, 698.5, 880.0, 698.5, 587.3])]
    return suona_note(secondi, [(inizio + i * 0.25, f) for inizio, freq in frasi for i, f in enumerate(freq)], piano)


def meccanica(secondi=4.0):
    """Meccanica: martelletto su due campanelle, 18 colpi al secondo per 1,6 s, poi pausa."""
    colpi = [(raffica + i / 18, 1500.0 if i % 2 == 0 else 1650.0) for raffica in (0.0, 2.0) for i in range(int(1.6 * 18))]
    return suona_note(secondi, colpi, rintocco)


def ritmo(secondi=3.2):
    """Ritmo: tamburo su ogni battito (150 al minuto), charleston in levare e due bip acuti."""
    rumore = random.Random(7)  # stesso rumore a ogni build
    out = []
    for n in range(int(secondi * RATE)):
        t = n / RATE
        b = t % 0.4  # tempo dentro il battito
        # frequenza che scende da 280 a 120 Hz: si sente anche dall'altoparlante del telefono
        tamburo = math.exp(-12 * b) * math.sin(2 * math.pi * (120 * b + 160 / 15 * (1 - math.exp(-15 * b))))
        h = (t - 0.2) % 0.4
        charleston = 0.25 * math.exp(-40 * h) * rumore.uniform(-1, 1) if h < 0.08 else 0.0
        battito = int(t / 0.4)
        bip = 0.0
        if battito % 2 == 1 and b < 0.06:
            f = 1568.0 if battito % 4 == 3 else 1318.5
            bip = 0.5 * min(1.0, b / 0.003, (0.06 - b) / 0.003) * math.sin(2 * math.pi * f * t)
        out.append(tamburo + charleston + bip)
    return normalizza(out)


def punizione(secondi=4.2):
    """Sirena acuta a spazzata veloce (700-1600 Hz ogni 0,35 s) con onda quadra: martellante.
    Diversa dall'IT-alert (tono fisso modulato). 4,2 s = multiplo di 0,35 e 0,12, cosi' il loop non si sente."""
    out = []
    fase = 0.0
    for n in range(int(secondi * RATE)):
        t = n / RATE
        p = (t % 0.35) / 0.35
        f = 700 + 900 * (p * 2 if p < 0.5 else (1 - p) * 2)
        fase += 2 * math.pi * f / RATE
        quadra = 1.0 if math.sin(fase) >= 0 else -1.0
        martello = 1.0 if (t % 0.12) < 0.09 else 0.3
        out.append(martello * (0.6 * quadra + 0.4 * math.sin(fase)))
    return normalizza(out)


if __name__ == "__main__":
    dest = sys.argv[1] if len(sys.argv) > 1 else "Sounds"
    os.makedirs(dest, exist_ok=True)

    # i nomi dei file sono i rawValue di Suoneria in Alba/Modello.swift
    suoni = {"dolce.wav": dolce(), "chiaro.wav": chiaro(), "brezza.wav": brezza(),
             "normale.wav": normale(), "campanelli.wav": campanelli(),
             "energica.wav": energica(), "allegro.wav": allegro(), "punizione.wav": punizione(),
             "arpa.wav": arpa(), "rugiada.wav": rugiada(), "digitale.wav": digitale(),
             "melodia.wav": melodia(), "meccanica.wav": meccanica(), "ritmo.wav": ritmo()}
    for nome, campioni in suoni.items():
        scrivi(os.path.join(dest, nome), campioni)

    # Auto-verifica: formato e durata
    totale = 0
    for nome in sorted(os.listdir(dest)):
        path = os.path.join(dest, nome)
        with wave.open(path) as w:
            assert w.getframerate() == RATE and w.getnchannels() == 1 and w.getsampwidth() == 2, nome
            assert 2.9 < w.getnframes() / RATE < 6.1, nome
        totale += os.path.getsize(path)
    assert len(os.listdir(dest)) == len(suoni), os.listdir(dest)
    print(f"{len(os.listdir(dest))} suoni, {totale // 1024} KB in tutto")
