"""Gera a música da abertura e os efeitos. É tudo sintetizado aqui: não há samples de ninguém.

    python assets/comum/ferramentas/sons/gerar.py      (precisa de numpy e do ffmpeg)

A música está a 120 bpm e acerta com assets/canais/tribunal/cenarios/abertura/abertura.gd:
0 s prédios · 2 s uma letra por colcheia · 4,5 s personagens · 6 s martelo e subtítulo
"""
import glob
import os
import subprocess
import wave

import numpy as np

SR = 44100
ASSETS = os.path.join(os.path.dirname(__file__), "..", "..", "..")
acaso = np.random.default_rng(7)
NOTAS = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


def destino(nome):
    """Um som que já existe fica onde está, no canal dele. Um novo vai para os comuns."""
    ha = glob.glob(os.path.join(ASSETS, "canais", "*", "sons", nome + ".ogg"))
    return os.path.dirname(ha[0]) if ha else os.path.join(ASSETS, "comum", "sons")


def hz(n):
    return 440.0 * 2 ** ((NOTAS[n[:-1]] + 12 * (int(n[-1]) + 1) - 69) / 12)


def tempo(s):
    return np.arange(int(s * SR)) / SR


def corda(f, s=0.7, brilho=0.5):
    """Pizzicato (Karplus-Strong)."""
    n = int(SR / f)
    b = acaso.uniform(-1, 1, n)
    for _ in range(int(4 * (1 - brilho)) + 1):
        b = 0.5 * (b + np.roll(b, 1))
    blocos = []
    for _ in range(int(s * SR / n) + 1):
        blocos.append(b)
        b = 0.992 * 0.5 * (b + np.roll(b, 1))
    x = np.concatenate(blocos)[: int(s * SR)]
    return x / np.abs(x).max() * np.exp(-tempo(s)[: len(x)] * 4.5)


def palheta(f, s, harm=(1, 0.75, 0.9, 0.5, 0.42, 0.25, 0.16, 0.1)):
    """Fagote de desenho animado."""
    t = tempo(s)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4, 0, 1)
    fase = 2 * np.pi * f * np.cumsum(vib) / SR
    x = sum(a * np.sin((i + 1) * fase + i) for i, a in enumerate(harm) if (i + 1) * f < 9000)
    env = np.clip(t / 0.018, 0, 1) * np.clip((s - t) / 0.05, 0, 1) * (0.72 + 0.28 * np.exp(-t * 7))
    return x / 2.4 * env


def metal(f, s):
    """Tuba e acordes cheios."""
    return palheta(f, s, (1, 0.62, 0.36, 0.2, 0.1, 0.05))


def sino(f, s=0.9):
    t = tempo(s)
    return (np.sin(2 * np.pi * f * t) * np.exp(-t * 5) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 11)) * 0.7


def timbale(f, s=1.3):
    t = tempo(s)
    fase = 2 * np.pi * np.cumsum(f * (1 + 0.35 * np.exp(-t * 30))) / SR
    x = np.sin(fase) * np.exp(-t * 3.6) + 0.4 * np.sin(1.5 * fase) * np.exp(-t * 6)
    return x + 0.25 * acaso.normal(0, 1, len(t)) * np.exp(-t * 70)


def escova(s=0.1):
    t = tempo(s)
    r = acaso.normal(0, 1, len(t))
    return (r - np.roll(r, 1)) * np.exp(-t * 42) * 0.3


def martelo():
    """Pancada seca em madeira."""
    t = tempo(0.45)
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in
            ((172, 1.0, 20), (418, 0.8, 30), (760, 0.55, 42), (1380, 0.35, 60), (2300, 0.2, 90)))
    return x + 0.8 * acaso.normal(0, 1, len(t)) * np.exp(-t * 170)


class Mesa:
    def __init__(self, s):
        self.x = np.zeros((int(s * SR), 2))

    def por(self, som, em, vol=1.0, pan=0.0):
        i = int(em * SR)
        som = som[: max(0, len(self.x) - i)]
        self.x[i:i + len(som), 0] += som * vol * np.cos((pan + 1) * np.pi / 4)
        self.x[i:i + len(som), 1] += som * vol * np.sin((pan + 1) * np.pi / 4)

    def sala(self, quanto=0.16, cauda=0.9):
        n = int(cauda * SR)
        tam = len(self.x) + n
        for c in range(2):
            r = acaso.normal(0, 1, n) * np.exp(-np.arange(n) / SR * 6.5)
            r = np.convolve(r, np.ones(6) / 6, "same")
            r /= np.sqrt((r ** 2).sum())
            eco = np.fft.irfft(np.fft.rfft(self.x[:, c], tam) * np.fft.rfft(r, tam), tam)[: len(self.x)]
            self.x[:, c] += quanto * eco

    def gravar(self, nome, pico=0.8, fim=0.6):
        n = int(fim * SR)
        if n:
            self.x[-n:] *= np.linspace(1, 0, n)[:, None] ** 1.5
        x = np.tanh(self.x / np.abs(self.x).max() * 3.0)
        x = (x / np.abs(x).max() * pico * 32767).astype("<i2")
        wav = os.path.join(destino(nome), nome + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(x.tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                        "-map_metadata", "-1", os.path.join(destino(nome), nome + ".ogg")], check=True)
        os.remove(wav)


def abertura():
    m = Mesa(9.5)
    c = 0.25  # colcheia
    # Baixo e contratempo.
    for i, (b, ac) in enumerate([("C2", "Eb4 G4"), ("G2", "Eb4 G4"), ("Ab2", "C4 Eb4"), ("G2", "B3 F4"),
                                 ("C2", "Eb4 G4"), ("Bb1", "D4 G4"), ("Ab1", "C4 Eb4"), ("G1", "B3 F4")]):
        t = i * 0.5
        m.por(metal(hz(b), 0.22), t, 0.62, -0.15)
        m.por(corda(hz(b) * 2, 0.5, 0.3), t, 0.4, -0.15)
        for n in ac.split():
            m.por(corda(hz(n), 0.35, 0.6), t + c, 0.34, 0.3)
        m.por(escova(), t + c, 0.45, 0.35)
    # Tema: anda em bicos dos pés, muito sério.
    for t, n, s in [(0, "C3", 1), (1, "Eb3", 1), (2, "G3", 1), (3, "F#3", 0.5), (3.5, "G3", 0.5),
                    (4, "Ab3", 1), (5, "G3", 1), (6, "F3", 0.5), (6.5, "Eb3", 0.5), (7, "D3", 1)]:
        m.por(palheta(hz(n), s * c * 0.72), t * c, 0.62, 0.05)
    # Uma nota por letra: C O U R T C I T Y.
    for i, n in enumerate("C4 D4 Eb4 F4 F#4 G4 Ab4 B4 C5".split()):
        t = 2.0 + i * c
        m.por(palheta(hz(n) / 2, c * 0.72), t, 0.55, -0.1)
        m.por(corda(hz(n), 0.5, 0.8), t, 0.6, -0.4 + i * 0.1)
        m.por(sino(hz(n) * 2), t, 0.2 + i * 0.012, -0.4 + i * 0.1)
    # Personagens a espreitar.
    for i, (n, b) in enumerate([("G4", "Eb4"), ("F#4", "D4"), ("G4", "Eb4"), ("B4", "F4")]):
        t = 4.5 + i * c
        for q in (n, b):
            m.por(corda(hz(q), 0.45, 0.8), t, 0.55, -0.45 + i * 0.3)
        m.por(palheta(hz(b) / 2, 0.12), t, 0.4, -0.45 + i * 0.3)
        m.por(escova(), t, 0.5)
    # Rufo a crescer até à sentença.
    for i in range(10):
        m.por(timbale(hz("G2"), 0.4), 5.45 + i * 0.05, 0.05 + i * 0.022)
    # Martelo e acorde final, em maior.
    m.por(martelo(), 6.0, 1.15)
    m.por(timbale(hz("C2"), 1.8), 6.0, 0.8)
    for n, p in (("C2", 0), ("C3", -0.2), ("G3", 0.2), ("C4", -0.35), ("E4", 0.35), ("G4", 0)):
        m.por(metal(hz(n), 0.55), 6.0, 0.36, p)
        m.por(corda(hz(n), 1.6, 0.8), 6.0, 0.42, p)
    # Cauda: duas notas de quem não ficou convencido.
    m.por(palheta(hz("G2"), 0.16), 7.0, 0.6, 0.1)
    m.por(palheta(hz("C2"), 0.42), 7.25, 0.65, 0.1)
    m.por(corda(hz("C3"), 0.9, 0.4), 7.25, 0.45, 0.1)
    m.sala()
    m.gravar("abertura")


def efeitos():
    m = Mesa(1.1)
    m.por(martelo(), 0.0)
    m.sala(0.25, 0.8)
    m.gravar("martelo", 0.75, 0.4)

    m = Mesa(2.4)  # grilos, para os silêncios do juiz
    for t0 in (0.1, 0.85, 1.6):
        for k in range(4):
            t = tempo(0.045)
            m.por(np.sin(2 * np.pi * 4300 * t) * np.sin(np.pi * t / 0.045) ** 2, t0 + k * 0.065, 1.0, 0.4)
    m.sala(0.1, 0.5)
    m.gravar("grilos", 0.16, 0.2)


def baixo(f, s=0.55):
    """Baixo tocado com o polegar, com o amplificador a queixar-se."""
    x = corda(f, s, 0.75) + 0.6 * np.sin(2 * np.pi * f * tempo(s)[: int(s * SR)]) * np.exp(-tempo(s) * 6)
    return np.tanh(x * 2.2) * 0.8


def guitarra(m, notas, em, vol):
    """Um acorde rasgado de cima para baixo, com as cordas um nada fora do tom."""
    for i, n in enumerate(notas.split()):
        x = np.tanh(corda(hz(n) * acaso.uniform(0.996, 1.004), 0.75, 0.95) * 1.8)
        m.por(x, em + i * 0.016, vol, 0.25)


def vinhetas():
    """Passagens curtas entre cenários, com o tema da abertura. Só tocam onde ninguém fala."""
    c = 0.25
    m = Mesa(3.2)  # passagem: baixo e guitarra, meio desafinados
    for t0, n in ((0, "C2"), (1, "C2"), (1.5, "Eb2"), (2, "G2"), (3, "F#2"), (3.5, "G2"), (4, "Ab2"), (5, "G2"), (6, "C2")):
        m.por(baixo(hz(n)), t0 * c + acaso.uniform(0, 0.012), 0.9, -0.1)
    for t0, ns in ((1, "C3 G3 C4 Eb4"), (3, "C3 G3 C4 Eb4"), (5, "G2 D3 G3 B3"), (6, "C3 G3 C4 Eb4")):
        guitarra(m, ns, t0 * c, 0.5 if t0 < 6 else 0.7)
    for t0 in (0, 2, 4, 6):
        m.por(escova(0.14), t0 * c, 0.6, 0.3)
    m.sala(0.1)
    m.gravar("passagem", 0.6)

    m = Mesa(4.2)  # o juiz entra: solene, e um bocadinho cansado
    p = 0.42
    for i, (n, q) in enumerate((("C3", "G2"), ("C3", "G2"), ("Eb3", "C3"), ("G3", "Eb3"), ("F3", "D3"), ("G3", "Eb3"))):
        for x, lado in ((n, 0.2), (q, -0.2)):
            m.por(metal(hz(x), p * (0.9 if i < 5 else 2.0)), i * p, 0.6, lado)
        m.por(timbale(hz("C2") if i % 2 == 0 else hz("G2") / 2, 0.9), i * p, 0.5)
    m.por(palheta(hz("C2"), 0.3), 7.6 * p, 0.6)
    m.por(corda(hz("C3"), 0.7, 0.4), 7.6 * p, 0.4)
    m.sala(0.25, 1.1)
    m.gravar("juiz_entra", 0.6)

    m = Mesa(3.2)  # para a rua: a mesma guitarra, em maior e com pressa
    for i, n in enumerate("C2 C2 G2 E2 F2 F#2 G2 C2".split()):
        m.por(baixo(hz(n)), i * 0.21 + acaso.uniform(0, 0.012), 0.9, -0.1)
    for i, ns in ((1, "C3 G3 C4 E4"), (3, "C3 G3 C4 E4"), (5, "F3 A3 C4 F4"), (6, "G2 D3 G3 B3"), (7, "C3 G3 C4 E4")):
        guitarra(m, ns, i * 0.21, 0.5 if i < 7 else 0.75)
    for i in range(8):
        m.por(escova(0.1), i * 0.21 + 0.105, 0.5, 0.4)
    m.sala(0.1)
    m.gravar("para_a_rua", 0.6)

    m = Mesa(3.0)  # de volta à sala: desce, tropeça e pára
    for t0, n in ((0, "C3"), (1, "Bb2"), (2, "Ab2"), (3, "G2"), (3.6, "F#2"), (5, "C2")):
        m.por(baixo(hz(n)), t0 * 0.23, 0.9, -0.1)
    guitarra(m, "C3 G3 C4 Eb4", 0, 0.6)
    guitarra(m, "Ab2 Eb3 Ab3 C4", 2 * 0.23, 0.6)
    guitarra(m, "C3 G3 C4 Eb4", 5 * 0.23, 0.8)
    m.sala(0.1)
    m.gravar("volta_a_sala", 0.6)

    m = Mesa(2.4)  # harpa: entrar numa memória
    for i, n in enumerate("C4 D4 E4 F#4 Ab4 Bb4 C5 D5 E5 F#5 Ab5 Bb5 C6 Bb5 Ab5 F#5 E5 D5".split()):
        m.por(corda(hz(n), 0.8, 0.9), 0.05 + i * 0.065, 0.45, -0.5 + i * 0.055)
        m.por(sino(hz(n), 0.6), 0.05 + i * 0.065, 0.12, -0.5 + i * 0.055)
    m.sala(0.35, 1.2)
    m.gravar("harpa", 0.5, 0.6)

    m = Mesa(1.3)  # rasgar papel
    t = tempo(0.7)
    fibras = np.repeat(acaso.uniform(0.2, 1, 90), len(t) // 90 + 1)[: len(t)]
    m.por(acaso.normal(0, 1, len(t)) * fibras * np.clip(t / 0.05, 0, 1) * np.exp(-t * 2.2), 0, 0.6)
    m.gravar("rasgao", 0.35, 0.3)

    m = Mesa(2.0)  # assobio de bomba e estouro
    t = tempo(0.95)
    m.por(np.sin(2 * np.pi * np.cumsum(1500 - 900 * t / 0.95) / SR) * np.clip(t / 0.1, 0, 1), 0, 0.3)
    t = tempo(0.9)
    x = np.cumsum(acaso.normal(0, 1, len(t)))
    x -= np.convolve(x, np.ones(600) / 600, "same")
    m.por(x / np.abs(x).max() * np.exp(-t * 5), 0.95, 1.2)
    m.por(timbale(55, 0.9), 0.95, 0.9)
    m.sala(0.2)
    m.gravar("bomba", 0.6, 0.3)

    m = Mesa(1.8)  # dinossauro com azia
    t = tempo(1.4)
    f = 74 + 26 * np.sin(np.pi * t / 1.4)
    x = np.tanh(3 * sum(np.sin(2 * np.pi * np.cumsum(f * h) / SR + h) / h for h in range(1, 9)) * (1 + 0.5 * np.sin(2 * np.pi * 23 * t)))
    m.por(x * np.sin(np.pi * t / 1.4), 0, 0.8)
    m.sala(0.4)
    m.gravar("dinossauro", 0.5, 0.4)

    m = Mesa(5.4)  # suspense: relógio, timbales a crescer e uma nota que não resolve
    for i in range(18):
        m.por(corda(hz("G5" if i % 2 else "C6"), 0.12, 0.95), i * c, 0.22 + i * 0.012, 0.3)
    for i in range(44):
        m.por(timbale(hz("C2"), 0.4), 0.6 + i * 0.085, 0.04 + i * 0.009)
    for i, n in enumerate("C3 C#3 D3 Eb3".split()):
        t = tempo(1.15)
        m.por(palheta(hz(n), 1.15) * (0.75 + 0.25 * np.sin(2 * np.pi * 9 * t)), i * 1.0, 0.25 + i * 0.09, -0.2)
    for n in "F#3 C4 Eb4".split():
        m.por(palheta(hz(n), 0.35), 4.2, 0.4)
    m.sala(0.25, 1.1)
    m.gravar("suspense", 0.6, 0.5)


if __name__ == "__main__":
    abertura()
    efeitos()
    vinhetas()
