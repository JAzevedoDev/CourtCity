"""Vozes guia: lê um guião em voz alta para ensaiar tempos, interrupções e bocas.

    python ferramentas/vozes/guia.py series/S01/E01_guerra_das_pinhas [--tudo]

Faz todas as línguas do guião para as quais há voz. Só cria os áudios que faltam; com --tudo refaz
todos. São vozes de ensaio: as definitivas têm os mesmos nomes de ficheiro e o episódio acerta-se
sozinho. As etiquetas de tom entre parênteses rectos, como [whispers], não se lêem.

Precisa de ffmpeg e de: pip install "sherpa-onnx<2" numpy. As vozes, de
https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models, descompactam-se e indica-se a pasta:
  pt-PT  vits-piper-pt_PT-tugao-medium.tar.bz2 (Piper "tugão", CC0), em VOZ_GUIA
  en     kokoro-multi-lang-v1_0.tar.bz2 (Kokoro-82M, Apache 2.0), em VOZ_GUIA_EN
"""
import glob
import json
import os
import re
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
    "narrador": (0.96, 0.78), "velho": (0.84, 0.74), "meng": (1.34, 0.82), "marido": (1.08, 0.84),
    "soldado": (0.92, 1.0), "imperador": (0.8, 0.84), "meng_luto": (1.34, 0.8), "imperador_luto": (0.8, 0.84),
}
# Em inglês há várias vozes: (número da voz no Kokoro, tom, velocidade).
TONS_EN = {
    "narrador": (26, 0.95, 0.84), "meng": (21, 1.0, 0.84), "meng_luto": (21, 1.0, 0.8), "marido": (25, 1.04, 0.92),
    "velho": (24, 0.86, 0.78), "soldado": (24, 1.0, 1.0), "imperador": (27, 0.96, 0.88), "imperador_luto": (27, 0.96, 0.84),
}
# Nomes que a voz inglesa lê mal, escritos como soam.
SOAM = {"Xiliang": "Sheeleeahng"}
ETIQUETA = re.compile(r"\s*\[[^\]]*\]\s*")


def abrir_voz(lingua="pt-PT"):
    if lingua == "en":
        pasta = os.environ.get("VOZ_GUIA_EN", "kokoro-multi-lang-v1_0")
        modelo = sherpa_onnx.OfflineTtsModelConfig(num_threads=4, kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
            model=os.path.join(pasta, "model.onnx"), voices=os.path.join(pasta, "voices.bin"),
            tokens=os.path.join(pasta, "tokens.txt"), data_dir=os.path.join(pasta, "espeak-ng-data"),
            dict_dir=os.path.join(pasta, "dict"), lang="en-gb-x-rp",
            lexicon=",".join(os.path.join(pasta, f) for f in ("lexicon-gb-en.txt", "lexicon-zh.txt"))))
    else:
        pasta = os.environ.get("VOZ_GUIA", "vits-piper-pt_PT-tugao-medium")
        modelo = sherpa_onnx.OfflineTtsModelConfig(num_threads=4, vits=sherpa_onnx.OfflineTtsVitsModelConfig(
            model=glob.glob(os.path.join(pasta, "*.onnx"))[0], tokens=os.path.join(pasta, "tokens.txt"),
            data_dir=os.path.join(pasta, "espeak-ng-data")))
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=modelo))


def dizer(voz, texto, tom=1.0, velocidade=1.0, qual=0):
    """Fala mais devagar e depois acelera a gravação: sobe o tom sem mudar o ritmo."""
    a = voz.generate(ETIQUETA.sub(" ", texto).strip(), sid=qual, speed=velocidade / tom)
    x = np.asarray(a.samples, dtype=np.float32)
    n = int(len(x) / tom)
    return np.interp(np.arange(n) * tom, np.arange(len(x)), x), a.sample_rate


def main():
    pasta = sys.argv[1]
    with open(os.path.join(pasta, "guiao.json"), encoding="utf-8") as f:
        guiao = json.load(f)
    vozes = {}
    for parte in guiao["partes"]:
        for fala in parte["falas"]:
            for lingua, dito in fala.get("vozes", {}).items():
                if lingua not in ("pt-PT", "en") or "audio" not in dito:
                    continue
                destino = os.path.join(pasta, dito["audio"])
                if os.path.exists(destino) and "--tudo" not in sys.argv:
                    continue
                if lingua not in vozes:
                    vozes[lingua] = abrir_voz(lingua)
                os.makedirs(os.path.dirname(destino), exist_ok=True)
                quem, texto = fala["personagem"], dito["fala"]
                if lingua == "en":
                    qual, tom, velocidade = TONS_EN.get(quem, (26, 1.0, 1.0))
                    for nome, som in SOAM.items():
                        texto = texto.replace(nome, som)
                else:
                    qual, (tom, velocidade) = 0, TONS.get(quem, (1.0, 1.0))
                x, taxa = dizer(vozes[lingua], texto, tom, velocidade, qual)
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(taxa), "-ac", "1", "-i", "-",
                                "-af", "loudnorm=I=-19:TP=-2:LRA=11", "-ar", "44100", "-b:a", "96k", "-map_metadata", "-1", destino],
                               input=x.astype("<f4").tobytes(), check=True)
                print(dito["audio"])


if __name__ == "__main__":
    main()
