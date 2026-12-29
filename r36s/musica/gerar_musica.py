"""Gera a música de fundo do jogo (composição própria, 8 compassos em loop) -> jogo/musica.ogg.

Melodia em onda quadrada suave, baixo em onda triangular e um chiado leve nos contratempos.
Uso: python3 musica/gerar_musica.py   (precisa do ffmpeg para converter em .ogg)
"""
import math, os, random, struct, subprocess, tempfile, wave

TAXA = 22050
BPM = 132
COLCHEIA = 60 / BPM / 2
NOTAS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

def freq(n):  # "C5" -> Hz
    return 440 * 2 ** ((NOTAS[n[0]] + 12 * (int(n[1]) + 1) - 69) / 12)

MELODIA = [  # 8 colcheias por compasso; "-" segura, "." pausa
    "C5 E5 G5 E5 C5 E5 G5 -", "A5 G5 E5 C5 D5 - - .",
    "F5 A5 G5 F5 E5 G5 C6 -", "D5 E5 F5 E5 D5 - - .",
    "C5 E5 G5 E5 C5 E5 G5 -", "A5 G5 E5 G5 A5 B5 C6 -",
    "B5 A5 G5 F5 E5 D5 E5 F5", "G5 - E5 - C5 - - .",
]
BAIXO = ["C3", "A2", "F2", "G2", "C3", "F2", "G2", "C3"]  # fundamental de cada compasso

def onda_quadrada(f, t, duty=0.25): return 1.0 if (f * t) % 1 < duty else -1.0
def onda_triangular(f, t): x = (f * t) % 1; return 4 * abs(x - 0.5) - 1

def envelope(t, dur, ataque=0.01, solta=0.06):
    if t < ataque: return t / ataque
    if t > dur - solta: return max(0.0, (dur - t) / solta)
    return 1.0 - 0.25 * (t / dur)

def gerar():
    total = int(len(MELODIA) * 8 * COLCHEIA * TAXA)
    buf = [0.0] * total
    # melodia: junta colcheias seguradas
    passos = []
    for c in MELODIA: passos += c.split()
    i = 0
    while i < len(passos):
        n = passos[i]; dur = 1
        while i + dur < len(passos) and passos[i + dur] == "-": dur += 1
        if n not in ("-", "."):
            f, ini, d = freq(n), int(i * COLCHEIA * TAXA), dur * COLCHEIA * 0.95
            for k in range(int(d * TAXA)):
                t = k / TAXA
                if ini + k < total: buf[ini + k] += 0.16 * onda_quadrada(f, t) * envelope(t, d)
        i += dur
    # baixo: fundamental e quinta em semínimas
    for b, nota in enumerate(BAIXO):
        f = freq(nota)
        for q in range(4):
            fq = f * (1.5 if q % 2 else 1)
            ini, d = int((b * 8 + q * 2) * COLCHEIA * TAXA), 2 * COLCHEIA * 0.9
            for k in range(int(d * TAXA)):
                t = k / TAXA
                buf[ini + k] += 0.22 * onda_triangular(fq, t) * envelope(t, d, 0.005, 0.08)
    # chiado nos contratempos
    random.seed(7)
    for c in range(len(MELODIA) * 8):
        if c % 2 == 1:
            ini, d = int(c * COLCHEIA * TAXA), 0.04
            for k in range(int(d * TAXA)):
                buf[ini + k] += 0.05 * (random.random() * 2 - 1) * (1 - k / (d * TAXA))
    return buf

def salvar(buf, destino):
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "m.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(TAXA)
            w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 32000)) for x in buf))
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", destino], check=True)

if __name__ == "__main__":
    aqui = os.path.dirname(os.path.abspath(__file__))
    destino = os.path.join(aqui, "..", "jogo", "musica.ogg")
    salvar(gerar(), destino)
    print("música:", os.path.normpath(destino), os.path.getsize(destino) // 1024, "KB")
