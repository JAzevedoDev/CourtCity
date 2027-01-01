"""Vozes guia: lê um guião em voz alta para ensaiar tempos, interrupções e bocas.

    python ferramentas/vozes/guia.py assets/canais/tribunal/episodios/S01/E01_guerra_das_pinhas [--tudo]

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

# A voz de cada personagem está em vozes_guia.json, na pasta do canal.
VOZES = "vozes_guia.json"
ETIQUETA = re.compile(r"(?:\s*\[[^\]]*\])+\s*")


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


def ler_vozes(pasta):
    """O vozes_guia.json mais próximo, a subir a partir da pasta do episódio."""
    pasta = os.path.abspath(pasta)
    while True:
        ficheiro = os.path.join(pasta, VOZES)
        if os.path.exists(ficheiro):
            with open(ficheiro, encoding="utf-8") as f:
                return json.load(f)
        if os.path.dirname(pasta) == pasta:
            return {}
        pasta = os.path.dirname(pasta)


def main():
    pasta = sys.argv[1]
    with open(os.path.join(pasta, "guiao.json"), encoding="utf-8") as f:
        guiao = json.load(f)
    vozes = {}
    tons = ler_vozes(pasta)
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
                    qual, tom, velocidade = tons.get("en", {}).get(quem, (26, 1.0, 1.0))
                    for nome, som in tons.get("soa", {}).get("en", {}).items():
                        texto = texto.replace(nome, som)
                else:
                    qual, (tom, velocidade) = 0, tons.get("pt-PT", {}).get(quem, (1.0, 1.0))
                x, taxa = dizer(vozes[lingua], texto, tom, velocidade, qual)
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(taxa), "-ac", "1", "-i", "-",
                                "-af", "loudnorm=I=-19:TP=-2:LRA=11", "-ar", "44100", "-b:a", "96k", "-map_metadata", "-1", destino],
                               input=x.astype("<f4").tobytes(), check=True)
                print(dito["audio"])


if __name__ == "__main__":
    main()
