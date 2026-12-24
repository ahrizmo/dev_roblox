"""Génère les effets sonores originaux du jeu (synthèse, bibliothèque standard uniquement).

Usage : py -I tools/generate_sounds.py assets/sounds
Produit des .wav mono 16 bits 44,1 kHz, à importer dans Roblox (Asset Manager > Import),
puis à référencer dans src/shared/Config/SoundConfig.luau.
"""

import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 44100
random.seed(7)  # sons reproductibles


def tone(freq_start, freq_end, duration, wave_shape="sine"):
    """Oscillateur avec balayage de fréquence linéaire."""
    samples = []
    phase = 0.0
    count = int(duration * RATE)
    for i in range(count):
        t = i / count
        freq = freq_start + (freq_end - freq_start) * t
        phase += 2 * math.pi * freq / RATE
        if wave_shape == "sine":
            value = math.sin(phase)
        elif wave_shape == "square":
            value = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_shape == "triangle":
            value = 2 / math.pi * math.asin(math.sin(phase))
        else:
            raise ValueError(wave_shape)
        samples.append(value)
    return samples


def noise(duration, smoothing=0.0):
    """Bruit blanc, éventuellement adouci (filtre passe-bas à un pôle)."""
    samples = []
    previous = 0.0
    for _ in range(int(duration * RATE)):
        value = random.uniform(-1, 1)
        previous = previous * smoothing + value * (1 - smoothing)
        samples.append(previous)
    return samples


def envelope(samples, attack=0.005, decay_rate=0.0, release=0.01):
    """Attaque, décroissance exponentielle et relâchement (évite les clics)."""
    count = len(samples)
    out = []
    for i, value in enumerate(samples):
        t = i / RATE
        gain = min(1.0, t / attack) if attack > 0 else 1.0
        if decay_rate > 0:
            gain *= math.exp(-decay_rate * t)
        remaining = (count - i) / RATE
        if remaining < release:
            gain *= remaining / release
        out.append(value * gain)
    return out


def mix(*tracks):
    length = max(len(track) for track in tracks)
    return [sum(track[i] for track in tracks if i < len(track)) for i in range(length)]


def concat(*parts):
    out = []
    for part in parts:
        out.extend(part)
    return out


def silence(duration):
    return [0.0] * int(duration * RATE)


def scale(samples, factor):
    return [value * factor for value in samples]


def save(samples, path, peak=0.85):
    top = max(abs(value) for value in samples) or 1.0
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        frames = b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, value / top * peak)) * 32767)) for value in samples
        )
        file.writeframes(frames)


def grapple_launch():
    # Souffle qui monte : bruit adouci + balayage aigu
    whoosh = envelope(noise(0.35, smoothing=0.85), attack=0.12, release=0.15)
    zip_tone = envelope(scale(tone(300, 1100, 0.3, "sine"), 0.35), attack=0.02, decay_rate=6)
    return mix(whoosh, zip_tone)


def grapple_hit():
    # Impact sourd + claquement
    thump = envelope(tone(140, 70, 0.25, "sine"), attack=0.002, decay_rate=14)
    snap = envelope(scale(noise(0.05), 0.6), attack=0.001, decay_rate=60)
    return mix(thump, snap)


def capture_click():
    return envelope(tone(1700, 1500, 0.04, "sine"), attack=0.001, decay_rate=90)


def qte_prompt():
    beep1 = envelope(scale(tone(880, 880, 0.08, "square"), 0.5), release=0.01)
    beep2 = envelope(scale(tone(1320, 1320, 0.1, "square"), 0.5), release=0.02)
    return concat(beep1, silence(0.04), beep2)


def qte_success():
    return envelope(
        mix(tone(1046, 1046, 0.35), scale(tone(1568, 1568, 0.35), 0.5)), attack=0.002, decay_rate=9
    )


def qte_fail():
    return envelope(scale(tone(160, 110, 0.3, "square"), 0.6), attack=0.005, release=0.05)


def capture_success():
    notes = [523.25, 659.25, 783.99]
    parts = [envelope(tone(f, f, 0.1, "triangle"), attack=0.003, decay_rate=8, release=0.01) for f in notes]
    final = envelope(
        mix(tone(1046.5, 1046.5, 0.5, "triangle"), scale(tone(1568, 1568, 0.5, "sine"), 0.3)),
        attack=0.003,
        decay_rate=4,
        release=0.08,
    )
    return concat(*parts, final)


def capture_escape():
    sweep = tone(600, 150, 0.6, "triangle")
    tremolo = [value * (0.6 + 0.4 * math.sin(2 * math.pi * 12 * i / RATE)) for i, value in enumerate(sweep)]
    return envelope(tremolo, attack=0.01, release=0.15)


def qte_perfect():
    # Arpège brillant rapide (combo)
    notes = [880, 1108.73, 1318.51, 1760]
    parts = [envelope(tone(f, f, 0.07, "triangle"), attack=0.002, decay_rate=10, release=0.01) for f in notes]
    sparkle = envelope(scale(tone(2637, 2637, 0.3, "sine"), 0.4), attack=0.002, decay_rate=10, release=0.05)
    return concat(*parts, sparkle)


def qte_final():
    # Alerte montante en trois temps (QTE final)
    beeps = []
    for f in (660, 880, 1175):
        beeps.append(envelope(scale(tone(f, f * 1.05, 0.09, "square"), 0.5), release=0.015))
        beeps.append(silence(0.03))
    return concat(*beeps)


def coin_gain():
    # Deux « ting » de pièce
    ping1 = envelope(mix(tone(1975, 1975, 0.12), scale(tone(3950, 3950, 0.12), 0.3)), attack=0.001, decay_rate=25)
    ping2 = envelope(mix(tone(2637, 2637, 0.3), scale(tone(5274, 5274, 0.3), 0.3)), attack=0.001, decay_rate=12)
    return concat(ping1, ping2)


def upgrade():
    # Montée brillante
    rise = envelope(scale(tone(400, 1600, 0.35, "triangle"), 0.7), attack=0.01, release=0.05)
    shine = envelope(mix(tone(1568, 1568, 0.4), scale(tone(2093, 2093, 0.4), 0.6)), attack=0.002, decay_rate=7)
    return concat(rise, shine)


def gacha_roll():
    # Roulement : clics qui accélèrent
    parts = []
    gap = 0.12
    while gap > 0.025:
        parts.append(envelope(tone(1200, 1100, 0.025, "square"), attack=0.001, decay_rate=120))
        parts.append(silence(gap))
        gap *= 0.85
    return concat(*parts)


def gacha_reveal():
    # Accord éclatant + scintillement
    chord = envelope(
        mix(tone(523.25, 523.25, 1.0, "triangle"), tone(659.25, 659.25, 1.0, "triangle"), tone(783.99, 783.99, 1.0, "triangle"),
            scale(tone(1046.5, 1046.5, 1.0), 0.5)),
        attack=0.005, decay_rate=3, release=0.1,
    )
    sparkle = envelope(scale(noise(0.6, smoothing=0.2), 0.15), attack=0.01, decay_rate=5)
    return mix(chord, sparkle)


def ui_click():
    return envelope(tone(900, 700, 0.03, "sine"), attack=0.001, decay_rate=100)


def lowpass(samples, smoothing):
    """Filtre passe-bas à un pôle (adoucit un son déjà produit)."""
    out = []
    previous = 0.0
    for value in samples:
        previous = previous * smoothing + value * (1 - smoothing)
        out.append(previous)
    return out


def tremolo(samples, rate, depth):
    """Variation d'amplitude (grain d'un grognement)."""
    return [value * (1 - depth + depth * (0.5 + 0.5 * math.sin(2 * math.pi * rate * i / RATE)))
            for i, value in enumerate(samples)]


def monster_roar():
    # Grognement grave qui enfle puis retombe : bruit filtré granuleux + deux tons graves descendants
    growl = envelope(tremolo(lowpass(noise(1.1), 0.93), 28, 0.55), attack=0.18, decay_rate=1.6, release=0.25)
    body = envelope(scale(mix(tone(150, 95, 1.1, "triangle"), scale(tone(225, 140, 1.1, "square"), 0.25)), 0.7),
                    attack=0.15, decay_rate=1.8, release=0.25)
    return mix(scale(growl, 1.4), tremolo(body, 18, 0.35))


def monster_slam():
    # Coup sourd au sol : choc très grave + craquement + grondement qui s'éteint
    thump = envelope(tone(90, 38, 0.6, "sine"), attack=0.002, decay_rate=7)
    crack = envelope(scale(noise(0.08), 0.7), attack=0.001, decay_rate=45)
    rumble = envelope(scale(lowpass(noise(1.0), 0.97), 2.5), attack=0.01, decay_rate=3.5, release=0.2)
    return mix(scale(thump, 1.3), crack, rumble)


def monster_cast():
    # Sort étrange : accord dissonant qui ondule + souffle aigu (corbeaux, runes sombres)
    chord = envelope(
        tremolo(mix(tone(311, 294, 1.0, "triangle"), tone(466, 440, 1.0, "triangle"), scale(tone(622, 587, 1.0), 0.4)),
                7, 0.6),
        attack=0.05, decay_rate=2.2, release=0.2,
    )
    hiss = envelope(scale(noise(0.9, smoothing=0.5), 0.25), attack=0.2, decay_rate=3, release=0.2)
    return mix(chord, hiss)


def geyser_rumble():
    # Pression qui monte sous la roche (0,9 s = GEYSER_WARNING) : grondement grave de plus en plus fort, puis souffle bref
    count = int(0.9 * RATE)
    swell = [0.15 + 0.85 * (i / count) ** 1.6 for i in range(count)]
    rumble = tremolo(lowpass(noise(0.9), 0.975), 17, 0.5)
    body = scale(tone(42, 74, 0.9, "triangle"), 0.16)
    rising = [(r * 3 + b) * g for r, b, g in zip(rumble, body, swell)]
    whoosh = envelope(scale(noise(0.55, smoothing=0.7), 0.55), attack=0.03, decay_rate=6, release=0.15)
    return concat(rising, whoosh)


SOUNDS = {
    "grapple_launch.wav": grapple_launch,
    "grapple_hit.wav": grapple_hit,
    "capture_click.wav": capture_click,
    "qte_prompt.wav": qte_prompt,
    "qte_success.wav": qte_success,
    "qte_fail.wav": qte_fail,
    "qte_perfect.wav": qte_perfect,
    "qte_final.wav": qte_final,
    "capture_success.wav": capture_success,
    "capture_escape.wav": capture_escape,
    "coin_gain.wav": coin_gain,
    "upgrade.wav": upgrade,
    "gacha_roll.wav": gacha_roll,
    "gacha_reveal.wav": gacha_reveal,
    "ui_click.wav": ui_click,
    "monster_roar.wav": monster_roar,
    "monster_slam.wav": monster_slam,
    "monster_cast.wav": monster_cast,
    "geyser_rumble.wav": geyser_rumble,
}


def main():
    out_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/sounds")
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, build in SOUNDS.items():
        samples = build()
        save(samples, out_dir / name)
        print(f"{name}: {len(samples) / RATE:.2f} s")


if __name__ == "__main__":
    main()
