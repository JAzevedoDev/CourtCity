"""Vozes definitivas: gera no ElevenLabs as falas de um guião, com os nomes de ficheiro que ele já tem.

    python ferramentas/vozes/elevenlabs.py assets/canais/lendas/episodios/L01_meng_jiangnu en
    python ferramentas/vozes/elevenlabs.py <episódio> pt-PT so=meng        (um personagem)
    python ferramentas/vozes/elevenlabs.py <episódio> en so=02_01,04_02    (algumas falas)
    python ferramentas/vozes/elevenlabs.py <episódio> en max=1700          (pára antes de passar destes créditos)

Gasta créditos: cada corrida gera tudo o que se pede, mesmo que o ficheiro já exista, e diz quanto custou.
A voz de cada personagem está em elevenlabs.json, na pasta do canal. Um "x_luto" usa a voz de "x".
As etiquetas de tom, como [whispers], seguem no texto: o modelo v4 cumpre-as e não as lê. Mudam a altura da voz:
num narrador, que tem de soar sempre à mesma pessoa, só se usa [pause]. Para a voz variar menos, cada personagem
pode ter "estabilidade" (de 0 a 1) e "como": a fala que serve de exemplo às outras.

A chave lê-se da variável ELEVENLABS_API_KEY e nunca se escreve em lado nenhum. Não precisa de mais nada instalado.
"""
import json
import os
import sys
import urllib.error
import urllib.request

VOZES = "elevenlabs.json"
LINGUAS = {"pt-PT": "pt", "en": "en"}  # O ElevenLabs só tem "pt": o sotaque de Portugal vem da voz.


def chave():
    valor = os.environ.get("ELEVENLABS_API_KEY", "")
    if not valor and sys.platform == "win32":
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
            valor = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0]
    return valor.strip()


def pedir(caminho, corpo):
    """Devolve o áudio e os créditos que custou."""
    pedido = urllib.request.Request("https://api.elevenlabs.io/v1/" + caminho, json.dumps(corpo).encode(),
                                    {"xi-api-key": chave(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(pedido, timeout=600) as r:
            return r.read(), int(r.headers.get("character-cost") or 0)
    except urllib.error.HTTPError as e:
        sys.exit("O ElevenLabs recusou (%d): %s" % (e.code, e.read().decode("utf-8", "replace")[:600]))


def ler_vozes(pasta):
    """O elevenlabs.json mais próximo, a subir a partir da pasta do episódio."""
    pasta = os.path.abspath(pasta)
    while not os.path.exists(os.path.join(pasta, VOZES)):
        if os.path.dirname(pasta) == pasta:
            sys.exit("Falta o %s na pasta do canal." % VOZES)
        pasta = os.path.dirname(pasta)
    with open(os.path.join(pasta, VOZES), encoding="utf-8") as f:
        return json.load(f)


def texto_de(guiao, lingua, numero):
    """O texto da fala cujo ficheiro começa por este número, como "02_01"."""
    for parte in guiao["partes"]:
        for fala in parte["falas"]:
            dito = fala.get("vozes", {}).get(lingua, {})
            if os.path.basename(dito.get("audio", "")).startswith(numero + "_"):
                return dito["fala"]
    sys.exit("Não há fala %s em %s." % (numero, lingua))


def main():
    pasta, lingua = sys.argv[1:3]
    so = [s for a in sys.argv[3:] if a.startswith("so=") for s in a[3:].split(",")]
    maximo = min([int(a[4:]) for a in sys.argv[3:] if a.startswith("max=")] or [10 ** 9])
    with open(os.path.join(pasta, "guiao.json"), encoding="utf-8") as f:
        guiao = json.load(f)
    vozes = ler_vozes(pasta)
    total = 0
    for parte in guiao["partes"]:
        for fala in parte["falas"]:
            dito = fala.get("vozes", {}).get(lingua, {})
            if "audio" not in dito:
                continue
            nome = os.path.basename(dito["audio"])
            quem = fala["personagem"].removesuffix("_luto")
            if so and quem not in so and not any(nome.startswith(s + "_") for s in so):
                continue
            voz = vozes[lingua][quem]
            # Uma letra custa 0,4 créditos, contando as etiquetas.
            if total + len(dito["fala"]) * 0.41 > maximo:
                print("Parei antes de %s, para não passar de %d créditos." % (nome, maximo))
                print("Total: %d créditos" % total)
                return
            corpo = {"model_id": vozes["modelo"], "language_code": LINGUAS[lingua], "text": dito["fala"]}
            if "estabilidade" in voz:
                corpo["voice_settings"] = {"stability": voz["estabilidade"], "similarity_boost": 0.75}
            if "como" in voz and not nome.startswith(voz["como"] + "_"):
                corpo["previous_text"] = texto_de(guiao, lingua, voz["como"])
            audio, custo = pedir("text-to-speech/%s?output_format=mp3_44100_128" % voz["id"], corpo)
            destino = os.path.join(pasta, dito["audio"])
            os.makedirs(os.path.dirname(destino), exist_ok=True)
            with open(destino, "wb") as f:
                f.write(audio)
            total += custo
            print("%s  %s  %d créditos" % (nome, voz["voz"], custo), flush=True)
    print("Total: %d créditos" % total)


if __name__ == "__main__":
    main()
