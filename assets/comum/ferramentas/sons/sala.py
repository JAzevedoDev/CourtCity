"""Sons da sala: burburinho, sussurros, risos, espanto, passos, porta, gente a levantar-se.

    python assets/comum/ferramentas/sons/sala.py      (precisa do mesmo que ferramentas/vozes/guia.py)

O burburinho e os sussurros são frases soltas da voz guia, em várias camadas e tons. O resto é
sintetizado. Não há samples de ninguém.
"""
import os
import sys

import numpy as np

sys.path.append(os.path.join(os.path.dirname(__file__), "..", "..", "..", "..", "ferramentas", "vozes"))
from gerar import SR, Mesa, martelo, tempo  # noqa: E402
from guia import abrir_voz, dizer  # noqa: E402

acaso = np.random.default_rng(21)
CONVERSAS = [
    "Eu cá não digo nada, mas aquilo já vem de longe.", "Pois é, pois é, o que é que se há de fazer.",
    "E depois a minha cunhada disse-me que não ia.", "Já viste as horas? Isto nunca mais começa.",
    "Ele nunca foi pessoa de fiar, digo-lhe eu.", "Olha, olha, cala-te que ele está a olhar.",
    "Havia de ser comigo, havia de ser comigo.", "Trouxe umas sandes, queres uma?",
    "A mim contaram-me outra coisa, mas pronto.", "Não me digas! E ela o que é que respondeu?",
    "Isto está um calor que não se pode.", "Coitada da senhora, também não é fácil.",
]
VOGAIS = {"a": (760, 1250, 2550), "o": (440, 820, 2500), "u": (330, 700, 2300), "e": (520, 1800, 2550)}


def frase(voz, texto, tom, velocidade=1.0):
    x, taxa = dizer(voz, texto, tom, velocidade)
    n = int(len(x) * SR / taxa)
    x = np.interp(np.arange(n) * taxa / SR, np.arange(len(x)), x)
    return x / (np.abs(x).max() + 1e-9)


def filtrar(x, ganho):
    """ganho(frequências) aplicado de uma vez."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * ganho(f), len(x))


def abafar(x, corte):
    return filtrar(x, lambda f: 1 / np.sqrt(1 + (f / corte) ** 4))


def sussurrar(x, ordem=22, janela=0.03):
    """Troca as cordas vocais por ar: mantém a forma da boca (LPC) e excita-a com ruído."""
    y = np.append(x[0], x[1:] - 0.95 * x[:-1])
    n = int(janela * SR)
    w = np.hanning(n)
    saida = np.zeros(len(x) + n)
    for i in range(0, len(x) - n, n // 2):
        q = y[i:i + n] * w
        r = np.correlate(q, q, "full")[n - 1:n + ordem]
        if r[0] < 1e-6:
            continue
        r[0] *= 1.0001
        m = np.array([[r[abs(a - b)] for b in range(ordem)] for a in range(ordem)])
        a = np.linalg.solve(m, r[1:])
        erro = max(r[0] - a @ r[1:], 0) / n
        ruido = acaso.normal(0, 1, n) * w
        boca = np.fft.rfft(np.concatenate([[1], -a]), n)
        saida[i:i + n] += np.fft.irfft(np.fft.rfft(ruido) / boca, n) * np.sqrt(erro)
    return filtrar(saida[:len(x)], lambda f: np.clip(f / 350, 0, 1))


def voz_cantada(f0, vogal, env, ar=0.12):
    """Garganta (impulsos) e boca (três ressonâncias). f0 e env são curvas, uma amostra cada."""
    fase = np.cumsum(f0) / SR
    x = np.zeros(len(f0))
    for h in range(1, 28):
        x += np.where(f0 * h < 7000, np.sin(2 * np.pi * h * fase) / h, 0)
    x = x + ar * acaso.normal(0, 1, len(x)) * 1.6
    formas = VOGAIS[vogal]
    desvio = acaso.uniform(0.92, 1.12)

    def boca(f):
        return sum(a / (1 + ((f - c * desvio) / b) ** 2) for c, a, b in zip(formas, (1.0, 0.6, 0.25), (90, 120, 180))) + 0.01
    return filtrar(x, boca) * env


def riso(s=1.7):
    """Ah ah ah: sílabas que descem de tom e perdem força."""
    base = acaso.choice([acaso.uniform(120, 190), acaso.uniform(210, 330)])
    ritmo = acaso.uniform(4.3, 5.8)
    t = tempo(s)
    silaba = (t * ritmo) % 1.0
    f0 = base * (1.35 - 0.4 * t / s) * (1.08 - 0.2 * silaba)
    env = np.clip(silaba / 0.12, 0, 1) * np.exp(-silaba * 3.6) * np.clip((s - t) / (0.6 * s), 0, 1)
    x = voz_cantada(f0, str(acaso.choice(["a", "a", "e"])), env, 0.3)
    return x / np.abs(x).max()


def coro(vogal, s, curva, graves=(110, 200), agudos=(200, 330)):
    t = tempo(s)
    base = acaso.uniform(*(graves if acaso.random() < 0.5 else agudos))
    f0 = base * curva(t / s) * (1 + 0.01 * np.sin(2 * np.pi * acaso.uniform(4, 6) * t))
    env = np.clip(t / 0.12, 0, 1) * np.clip((s - t) / (0.5 * s), 0, 1)
    x = voz_cantada(f0, vogal, env, 0.22)
    return x / np.abs(x).max()


def em_volta(x, dura):
    """Junta o fim ao princípio, para tocar em contínuo sem se notar."""
    n = int(dura * SR)
    y = x[:n].copy()
    sobra = x[n:]
    k = len(sobra)
    rampa = np.linspace(0, 1, k)[:, None]
    y[:k] = y[:k] * np.sqrt(rampa) + sobra * np.sqrt(1 - rampa)
    return y


def continuo(m, nome, dura, pico):
    m.x = em_volta(m.x, dura)
    m.gravar(nome, pico, 0.0)


def madeira(f, s=0.16):
    t = tempo(s)
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 38) + 0.5 * acaso.normal(0, 1, len(t)) * np.exp(-t * 120)


def roupa(s, corte=1500):
    t = tempo(s)
    return abafar(acaso.normal(0, 1, len(t)), corte) * np.sin(np.pi * t / s) ** 2


def main():
    voz = abrir_voz()
    tons = [0.82, 0.9, 0.98, 1.08, 1.2, 1.3, 1.4, 1.5]

    dura = 18.0
    m = Mesa(dura + 3)
    for camada in range(9):
        t = acaso.uniform(-1, 1.5)
        while t < dura + 3:
            x = frase(voz, str(acaso.choice(CONVERSAS)), float(acaso.choice(tons)), acaso.uniform(0.9, 1.15))
            if t >= 0:
                m.por(abafar(x, 1500), t, acaso.uniform(0.4, 1.0), acaso.uniform(-0.9, 0.9))
            t += len(x) / SR + acaso.uniform(0.2, 1.8)
    m.sala(0.5, 1.2)
    continuo(m, "burburinho", dura, 0.3)

    dura = 14.0
    m = Mesa(dura + 2)
    for camada in range(4):
        t = acaso.uniform(0, 1.5)
        while t < dura + 2:
            x = sussurrar(frase(voz, str(acaso.choice(CONVERSAS)), float(acaso.choice(tons[2:])), 1.1))
            m.por(x / np.abs(x).max(), t, acaso.uniform(0.5, 1.0), acaso.uniform(-0.8, 0.8))
            t += len(x) / SR + acaso.uniform(0.4, 2.2)
    m.sala(0.2, 0.7)
    continuo(m, "sussurros", dura, 0.3)

    dura = 12.0
    m = Mesa(dura + 1)  # quintal: vento e pássaros
    vento = abafar(acaso.normal(0, 1, len(m.x)), 320) * (1 + 0.5 * np.sin(2 * np.pi * np.arange(len(m.x)) / SR / 6))
    m.por(vento / np.abs(vento).max(), 0, 0.35)
    for _ in range(9):
        t0, f, lado = acaso.uniform(0, dura), acaso.uniform(2600, 4300), acaso.uniform(-0.9, 0.9)
        for k in range(acaso.integers(2, 6)):
            t = tempo(acaso.uniform(0.05, 0.11))
            pio = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.22 * np.sin(np.pi * t / t[-1]))) / SR) * np.sin(np.pi * t / t[-1]) ** 2
            m.por(pio, t0 + k * 0.14, 0.4, lado)
    m.sala(0.12, 0.6)
    continuo(m, "quintal", dura, 0.2)

    for nome, quantos, pico in (("risos", 13, 0.5), ("risinhos", 4, 0.25)):
        m = Mesa(3.2)
        for _ in range(quantos):
            m.por(riso(acaso.uniform(1.0, 2.1)), acaso.uniform(0, 0.45), acaso.uniform(0.3, 1), acaso.uniform(-0.9, 0.9))
        m.sala(0.35, 1.0)
        m.gravar(nome, pico, 0.8)

    m = Mesa(2.4)
    for _ in range(12):
        m.por(coro("o", acaso.uniform(0.9, 1.4), lambda q: 1.25 - 0.35 * q), acaso.uniform(0, 0.18), acaso.uniform(0.4, 1), acaso.uniform(-0.9, 0.9))
    m.sala(0.35, 1.0)
    m.gravar("espanto", 0.45, 0.6)

    m = Mesa(3.0)
    for _ in range(12):
        m.por(coro("u", acaso.uniform(1.3, 1.9), lambda q: 0.9 + 0.5 * np.sin(np.pi * q)), acaso.uniform(0, 0.3), acaso.uniform(0.4, 1), acaso.uniform(-0.9, 0.9))
    m.sala(0.35, 1.0)
    m.gravar("uuuh", 0.45, 0.7)

    m = Mesa(1.9)  # toda a gente a levantar-se, ou a sentar-se
    for _ in range(12):
        t0, lado = acaso.uniform(0, 0.7), acaso.uniform(-0.9, 0.9)
        m.por(roupa(acaso.uniform(0.25, 0.5)), t0, 1.0, lado)
        m.por(madeira(acaso.uniform(120, 260)), t0 + acaso.uniform(0, 0.4), acaso.uniform(0.15, 0.5), lado)
    m.sala(0.3, 0.8)
    m.gravar("levantar", 0.45, 0.4)

    m = Mesa(2.6)  # passos em madeira
    for i in range(6):
        m.por(madeira(150 if i % 2 else 175), 0.05 + i * 0.36, 0.8, -0.1 + 0.2 * (i % 2))
        m.por(madeira(420, 0.06), 0.09 + i * 0.36, 0.25)
    m.sala(0.25, 0.8)
    m.gravar("passos", 0.4, 0.3)

    m = Mesa(1.9)  # porta: range e bate
    t = tempo(0.9)
    f = 260 + 130 * np.sin(np.pi * t / 0.9) + 14 * np.sin(2 * np.pi * 23 * t)
    dentes = (np.cumsum(f * 0.22) / SR % 1.0) < 0.2
    m.por(abafar(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * dentes, 2200) * np.sin(np.pi * t / 0.9), 0, 0.35, 0.3)
    m.por(madeira(82, 0.4), 1.05, 1.3, 0.3)
    m.por(madeira(190, 0.2), 1.07, 0.6, 0.3)
    m.sala(0.35, 0.8)
    m.gravar("porta", 0.5, 0.3)

    m = Mesa(0.7)  # pinha no chão
    m.por(madeira(240), 0, 1.0)
    m.por(madeira(330, 0.09), 0.16, 0.45)
    m.por(madeira(380, 0.07), 0.25, 0.2)
    m.gravar("pinha", 0.6, 0.2)

    m = Mesa(1.3)  # tosse
    for t0, s, v in ((0.0, 0.16, 0.8), (0.32, 0.22, 1.0)):
        t = tempo(s)
        m.por(voz_cantada(np.full(len(t), 150.0) * (1.2 - t), "a", np.exp(-t * 16), 1.4), t0, v, -0.5)
    m.sala(0.4, 0.9)
    m.gravar("tosse", 0.3, 0.4)

    dura = 12.0
    m = Mesa(dura + 1)  # rua: trânsito ao longe
    n = len(m.x)
    ronco = abafar(acaso.normal(0, 1, n), 170) * (1 + 0.6 * np.sin(2 * np.pi * np.arange(n) / SR / 4))
    m.por(ronco / np.abs(ronco).max(), 0, 0.9)
    chiado = abafar(acaso.normal(0, 1, n), 1200)
    m.por(chiado / np.abs(chiado).max(), 0, 0.1)
    for t0, f in ((3.2, 392), (3.55, 392), (8.9, 311)):
        t = tempo(0.22)
        m.por(sum(np.sin(2 * np.pi * f * h * t) / h for h in range(1, 6)) * np.sin(np.pi * t / 0.22) ** 0.5, t0, 0.05, 0.7)
    m.sala(0.2, 0.8)
    continuo(m, "rua", dura, 0.25)

    m = Mesa(2.2)  # cabeça num poste de metal
    t = tempo(2.0)
    m.por(sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in
              ((212, 1.0, 3.2), (563, 0.8, 4.0), (1094, 0.6, 5.5), (1790, 0.4, 7.5), (2670, 0.25, 11))), 0, 0.8, 0.4)
    m.por(madeira(140, 0.2), 0, 1.0, 0.4)
    for k in range(5):  # peças da bicicleta no chão
        t = tempo(0.12)
        m.por(np.sin(2 * np.pi * acaso.uniform(1800, 3600) * t) * np.exp(-t * 45), 0.35 + k * 0.13 + acaso.uniform(0, 0.06), 0.25, 0.5)
    m.gravar("poste", 0.7, 0.5)

    m = Mesa(1.0)  # campainha de bicicleta
    for k in range(9):
        t = tempo(0.4)
        m.por(np.sin(2 * np.pi * 2350 * t) * np.exp(-t * 14) + 0.5 * np.sin(2 * np.pi * 3710 * t) * np.exp(-t * 18), k * 0.055, 0.5, -0.6)
    m.gravar("campainha", 0.4, 0.3)

    m = Mesa(1.0)  # pombo a levantar voo
    for k in range(9):
        m.por(roupa(0.07, 2600), k * 0.085, 0.9 * 0.88 ** k, 0.5)
    m.gravar("asas", 0.35, 0.2)

    m = Mesa(1.2)  # cartão de aviso: madeira seca, sem comentário
    m.por(martelo(), 0, 0.7)
    m.sala(0.5, 1.0)
    m.gravar("cartao", 0.5, 0.4)

    m = Mesa(dura + 1)  # chuva: um chiado largo e pingos soltos
    for lado in (-0.8, 0.8):
        x = acaso.normal(0, 1, n)
        x = abafar(x, 5200) - abafar(x, 700)
        m.por(x / np.abs(x).max(), 0, 0.5, lado)
    for t0 in acaso.uniform(0, dura, 420):
        t = tempo(0.03)
        m.por(np.sin(2 * np.pi * acaso.uniform(900, 2600) * t) * np.exp(-t * 160), t0, acaso.uniform(0.03, 0.16), acaso.uniform(-0.9, 0.9))
    continuo(m, "chuva", dura, 0.22)


if __name__ == "__main__":
    main()
