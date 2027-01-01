# Episódios

`motor/episodio/episodio.tscn` (F6) passa um episódio inteiro: genérico, partes e fecho.
A pasta, a língua e as partes escolhem-se no Inspector, no nó `Episodio`.

Gravar em vídeo:

    godot --path . --write-movie saida.avi --fixed-fps 24 motor/episodio/episodio.tscn

No fim do comando, depois de `--`, pode vir:

| Opção | O que faz |
|---|---|
| `lingua=en` | Muda falas, áudios, legendas e letreiros |
| `pasta=res://assets/canais/…` | Outro episódio |
| `partes=juri,rua` | Só estas partes, para ensaiar depressa |
| `acabamento=noir` | Outro estilo de imagem. `acabamento=` tira-o |
| `sem_generico` | Salta o genérico e o fecho |

| `sem_legendas` | Não escreve as legendas na imagem |
| `srt=saida.srt` | Escreve também as legendas num ficheiro, para o YouTube |
| `foto=saida.png` | Em vez de passar o episódio, tira a miniatura e fecha |

O vídeo sai com o tamanho da janela do projecto (Project Settings > Display > Window).

Antes de começar, o guião é todo verificado. Se um nome estiver trocado, o episódio não
arranca e o erro diz onde: `Guião (rua, 7): o cenário rua não tem o plano "poste"`.
O número é a posição na lista `falas` dessa parte. Um áudio que falta é só um aviso: a fala
passa sem som.

## Gravar tudo

Abre `motor/gravar/gravar.tscn` e carrega em F6. Escolhe-se o episódio, as línguas e o
tamanho, e um botão grava cada língua deitada e ao alto, com as legendas em `.srt` e a
miniatura. Fica tudo em `gravacoes/<canal>/<língua>/<episódio>/`, que não vai para o Git.

- Os volumes (total, vozes, música e fundos, efeitos) acertam-se antes de gravar, a ouvir um excerto.
  100 % é o volume com que o episódio foi feito. Sem se mexer, a música e os fundos ficam a 20 % e o
  resto a 100 %, e «Repor» volta a isso. Ficam em `volumes.json`, na pasta do episódio, e valem
  também a ver.
- Uma língua a que faltem falas aparece, mas não se pode escolher.
- Ao alto, cada plano escrito diz quem entra, e o motor enquadra essas pessoas inteiras. Se não
  couberem todas, fica o maior grupo, com quem fala. O fundo do ecrã fica livre para os botões
  das aplicações. As legendas vão na imagem e o genérico não passa. Sem `shorts` no guião, vai o episódio inteiro.
- Com o `ffmpeg` instalado, os vídeos saem em MP4 e com melhor imagem. Enquanto grava, precisa de espaço
  no disco: para 6 minutos, uns 6 GB a 1080p e 9 GB a 1440p, que se libertam no fim de cada vídeo.
- Sem `ffmpeg`, ficam em AVI, muito maiores e com mais compressão, para caberem nos 4 GB que o AVI do
  Godot aguenta. Se um passar disso, ou se o disco encher, o ecrã de gravar diz que falhou e porquê.
- Enquanto grava, existe um `override.cfg` na raiz, com o tamanho e a qualidade. Sai sozinho no fim.

Sem janela, para deixar a gravar:

    godot --path . motor/gravar/gravar.tscn -- ja altura=1080

`pasta=res://…` escolhe outro episódio, `linguas=en,pt-PT` as línguas e `so=short,miniatura` grava só isso.

## `guiao.json`

| Campo | O que é |
|---|---|
| `titulo`, `creditos` | Um texto por língua |
| `cenario` | O cenário por omissão |
| `partes` | `{"nome", "titulo", "cenario", "falas"}`, por ordem |
| `acabamento` | Só para este episódio, em vez do que está no `serie.json` |
| `shorts` | Os bocados que dão Shorts: `{"nome", "de": "audiencia:35", "ate": "audiencia:42"}` |
| `miniatura` | `{"fala": "audiencia:37", "em": 1.0, "plano", "texto": {"pt-PT": …}}`. `em` são os segundos depois de a fala começar. Com um molde no canal, também `etiqueta`, `figura` e `imagem` ([como](../miniatura/LEIAME.md)) |
| `quadro` | A pessoa e as fotografias do ecrã das frases ([como](../quadro/LEIAME.md)) |
| `elenco`, `aderecos`, `cenarios` | Conteúdo escrito dentro do guião ([como](../LEIAME.md)) |

`falas` mistura falas, que têm `personagem`, e momentos sem voz, que têm `momento` (uma nota
para quem lê) e `dura`, em segundos.

```json
{"personagem": "juiz", "expressao": "farto", "plano": "juiz_mesa", "entra": -0.6, "interrompe": true,
	"vozes": {
		"pt-PT": {"fala": "Quantas telhas?", "audio": "vozes/pt-PT/5_08_juiz.mp3"},
		"en": {"fala": "How many tiles?", "audio": "vozes/en/5_08_juiz.mp3"}
	}}
```

### Só nas falas

| Campo | O que faz |
|---|---|
| `vozes` | Texto e áudio em cada língua |
| `expressao`, `gesto`, `olha` | De quem fala. Sem `olha`, olha em frente |
| `tipo` | `facto` (obriga a ter `fonte`), `piada` ou `por_confirmar` |
| `reaccoes` | `false`: nesta fala os ouvintes não reagem sozinhos |
| `voz_off` | A voz ouve-se, mas o boneco não mexe a boca |
| `volume` | Em decibéis, por cima do nível comum. As vozes são todas igualadas sozinhas |

### Ritmo

| Campo | O que faz |
|---|---|
| `entra` | Negativo: começa esses segundos antes de a anterior acabar, e ouvem-se as duas |
| `interrompe` | Quem estava a falar cala-se |
| `antes`, `depois` | Pausas em segundos |
| `cortes` | O que muda a meio. `"em": 0.6` é a 60 % da fala; `"em": "fim"` vem depois dela e fica `dura` segundos |

### Em falas, momentos e cortes

| Campo | O que faz |
|---|---|
| `plano`, `zoom` | Corte de câmara. `zoom: 0.9` aproxima devagar até 90 % da altura (só fora de cortes) |
| `leva` | Com `plano`: em vez de cortar, a câmara vai até lá nesses segundos |
| `cenario` | Muda de cenário. A fala seguinte volta sozinha ao da parte |
| `transicao` | `sonho`, `rasgao`, `folha`, `mistura` ou `{"nome": "adereco", "adereco": "pinha"}`. Aceita `dura`, e `cor` na folha |
| `filtro` | `memoria` ou `preto_e_branco`. A fala seguinte tira-o |
| `efeitos` | O tempo que faz: `{"chuva": 0.8}` ou `{"neve": 0.6}`, de 0 a 1. Fica até mudar |
| `actores` | O que fazem os outros (abaixo) |
| `som` | Um nome, `{"nome": "risos", "volume": -4}` ou uma lista |
| `ambiente` | Fundos em contínuo, de 0 a 1: `{"burburinho": 0.4}`. Ficam até mudarem |
| `ambiente_em` | Em quantos segundos, sem saltos, os fundos passam para o volume novo (0.8 sem isto) |
| `agitacao` | De 0 a 1: quanto cochicham os figurantes |
| `levantar` | `true` ou `false`: todos os figurantes de pé, ou sentados |
| `mover` | Desloca um grupo do cenário, ou uma lista deles: `{"grupo", "de", "para", "dura", "cai", "rodar", "espera"}` |
| `quadro` | Mostra a frase em grande ao lado da fotografia ([como](../quadro/LEIAME.md)). Sai na primeira fala que não o traga |
| `oraculo`, `cartao`, `marca` | Nome em rodapé, cartão de ecrã inteiro e etiqueta no canto, por língua |

### `actores`

`{"artur": {"expressao": "mentir", "gesto": "esconder"}}`

| Campo | O que faz |
|---|---|
| `expressao`, `gesto`, `olha` | `"gesto": "pose"` volta à pose inicial |
| `accao` | Uma sequência do próprio boneco, como `martelo` no juiz |
| `acena` | `sim` ou `nao` |
| `cochicha` | Segreda a outro actor |
| `anda`, `dura` | Vai a pé até `[x]` ou `[x, y, z]` |
| `ao_chegar` | O que acontece quando chega, com os campos todos de um corte |
| `em` | Aparece logo num sítio: `{"rua": [300]}`. `null` devolve-o à marca |
| `vira`, `tomba`, `de_pe` | Espelha, inclina em graus, levanta |
| `vista` | `frente`, `costas`, `esquerda` ou `direita`. Dá a volta como um cartão. As peças são as mesmas |
| `de_lado` | Com `anda`: vai de perfil e volta a virar-se quando chega |
| `segura` | O que tem em cada mão: `{"dir": "pinha", "esq": null}`. Ou `{"dir": {"nome": "pinha", "tamanho": 0.5}}` |
| `da` | Passa o que tem na mão a outro: `"graca"`. Com as duas mãos ocupadas, `{"a": "graca", "coisa": "chaves"}` diz qual |
| `atira` | `"artur"`, ou `{"a", "dura", "arco", "gira", "apanha", "ao_chegar"}`. Sem `apanha`, leva com ela na cabeça e a coisa cai. `{"em": [x, y]}` atira para um sítio |
| `larga`, `agarra` | `true` deixa cair. `"agarra": "pinha"` baixa-se e apanha a que estiver no chão |
| `usa` | Um adereço na cabeça. `null` tira-o |

## Planos sem fazer contas

Em vez do nome de um plano do cenário, pode pedir-se quem se quer ver, e o motor enquadra:

`"plano": {"quem": ["graca", "artur"], "como": "perto"}`

`como` é `rosto`, `perto`, `meio` ou `inteiro`. Com `"seguir": true` a câmara vai atrás, e com
`"limpo": true` sai da frente quem tapar essa pessoa. `"quem": "todos"` é o plano geral.

**Deixar o motor escolher.** `"planos": "auto"` no guião, numa parte ou no `serie.json`: mostra quem
fala, junta os dois nas respostas curtas, abre de vez em quando para a sala toda e, a meio de uma fala
comprida, corta para a cara de quem ouve. Uma fala que tenha `plano` fica com o dela, por isso só se
corrige o que não estiver bem. `lado`, na parte ou na fala, diz de que lado da sala se vê.
Para experimentar num episódio que já tem planos: `-- planos=auto`.

**Tom das vozes.** Uma fala pode ter indicações entre parênteses rectos, como `[whispers]`, `[sighs]`,
`[crying]` ou `[shouts]`. São para o ElevenLabs, nos modelos v3 e v4. As legendas, as bocas e as vozes de
ensaio não as usam.

## Ensaiar

Para mudar o guião com o rato, há o [editor](../editor/LEIAME.md).

Enquanto se vê o episódio, mexer o rato mostra uma barra em baixo: recua, pára, avança, e carregando
na linha vai-se para esse ponto. Salta-se de fala em fala. Nunca aparece num vídeo gravado.

Com o episódio a correr (pelo menu, ou F6 em `motor/episodio/episodio.tscn`), guardar um JSON faz recomeçar na
fala em que se ia, já com a mudança. Um erro fica escrito no ecrã até se corrigir.

| Tecla | O que faz |
|---|---|
| → ← | Fala seguinte ou anterior |
| R | Repete a fala |
| Espaço | Pára e continua |
| Home | Volta ao princípio |
| Esc | Volta ao menu, se se veio de lá |

Para abrir logo numa fala, escreve-a em `fala` no Inspector, por exemplo `audiencia:12`. Na linha
de comandos é `-- fala=audiencia:12 ate=audiencia:20`, que também serve para gravar só um bocado.

## Uma memória

A voz continua e a imagem muda para o que se conta:

```json
"cortes": [
	{"em": 0.1, "transicao": "sonho", "cenario": "quintal", "filtro": "memoria", "plano": "sonho"},
	{"em": 0.8, "transicao": "sonho", "cenario": "tribunal", "filtro": "", "plano": "graca_plateia"}
]
```

## Áudios

Uma pasta por língua, com os mesmos nomes em todas: parte, número da fala e personagem. Cada
áudio é medido: corta-se o silêncio das pontas e tiram-se dele as bocas e os tempos. Trocar
uma voz é só trocar o ficheiro.
