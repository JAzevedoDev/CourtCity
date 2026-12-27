"""Vozes guia: lê um guião em voz alta para ensaiar tempos, interrupções e bocas.

    python ferramentas/vozes/guia.py series/S01/E01_guerra_das_pinhas [--tudo]

Só cria os áudios que faltam; com --tudo refaz todos. São vozes de ensaio: as definitivas têm
os mesmos nomes de ficheiro e o episódio acerta-se sozinho.

Precisa de ffmpeg e de: pip install "sherpa-onnx<2" numpy. A voz é a "tugão" (Piper, pt-PT, CC0):
https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-pt_PT-tugao-medium.tar.bz2
Descompactar e indicar a pasta em VOZ_GUIA.
"""
import glob
import json
import os
import subprocess
import sys

import numpy as np
import sherpa_onnx

# Uma só voz, mais aguda ou mais grave: [tom, velocidade].
TONS = {
    "apresentadora": (1.24, 1.2), "juiz": (0.93, 1.18), "graca": (1.36, 1.24), "artur": (0.98, 1.14),
    "lurdes": (1.44, 1.16), "hugo": (1.12, 1.0), "piedade": (1.5, 0.92), "rui": (1.05, 1.22),
    "joaquim": (0.9, 1.0), "ivo": (1.08, 0.9), "nelson": (0.8, 0.98), "carla": (1.3, 1.02),
    "americo": (0.93, 0.92), "sonia": (1.4, 1.2),
    "reporter": (1.1, 1.2), "alzira": (1.42, 0.98), "fernando": (0.88, 0.94), "ciclista": (1.18, 1.12),
    "regua": (1.3, 1.16), "xico": (1.16, 1.2), "kika": (1.52, 1.26), "palpite": (0.98, 1.12), "multa": (0.8, 1.08),
    "maozinhas": (1.08, 1.02),
    "narrador": (0.96, 0.78), "velho": (0.84, 0.74), "meng": (1.34, 0.82),
}


def abrir_voz():
    pasta = os.environ.get("VOZ_GUIA", "vits-piper-pt_PT-tugao-medium")
    cfg = sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(
        vits=sherpa_onnx.OfflineTtsVitsModelConfig(
            model=glob.glob(os.path.join(pasta, "*.onnx"))[0], tokens=os.path.join(pasta, "tokens.txt"),
            data_dir=os.path.join(pasta, "espeak-ng-data")), num_threads=4))
    return sherpa_onnx.OfflineTts(cfg)


def dizer(voz, texto, tom=1.0, velocidade=1.0):
    """Fala mais devagar e depois acelera a gravação: sobe o tom sem mudar o ritmo."""
    a = voz.generate(texto, sid=0, speed=velocidade / tom)
    x = np.asarray(a.samples, dtype=np.float32)
    n = int(len(x) / tom)
    return np.interp(np.arange(n) * tom, np.arange(len(x)), x), a.sample_rate


def main():
    pasta = sys.argv[1]
    with open(os.path.join(pasta, "guiao.json"), encoding="utf-8") as f:
        guiao = json.load(f)
    voz = abrir_voz()
    for parte in guiao["partes"]:
        for fala in parte["falas"]:
            dito = fala.get("vozes", {}).get("pt-PT")
            if not dito or "audio" not in dito:
                continue
            destino = os.path.join(pasta, dito["audio"])
            if os.path.exists(destino) and "--tudo" not in sys.argv:
                continue
            os.makedirs(os.path.dirname(destino), exist_ok=True)
            x, taxa = dizer(voz, dito["fala"], *TONS.get(fala["personagem"], (1.0, 1.0)))
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(taxa), "-ac", "1", "-i", "-",
                            "-af", "loudnorm=I=-19:TP=-2:LRA=11", "-ar", "44100", "-b:a", "96k", "-map_metadata", "-1", destino],
                           input=x.astype("<f4").tobytes(), check=True)
            print(dito["audio"])


if __name__ == "__main__":
    main()
