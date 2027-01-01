# CourtCity

Uma cidade de cartão onde toda a gente se processa.
**PT:** Casos reais. Disparates nossos. · **EN:** Real cases. Our nonsense.

Godot 4.8, Forward+, GDScript.

## Ver a funcionar

Carrega em **F5**: abre o menu inicial (`motor/menu/menu.tscn`), com botões para ver o episódio
do princípio ou a partir de uma cena, editá-lo, gravá-lo e ver os personagens. Escolhe-se primeiro o canal. A barra da música é
só para ver o episódio neste computador: não mexe nas vozes nem no vídeo gravado. **Esc** volta sempre
ao menu.

A ver o episódio: **→** e **←** passam à fala seguinte ou à anterior, **espaço** pára e continua,
e mexer o rato mostra uma barra em baixo para ir para qualquer ponto.

O canal que aparece escolhido é o `canal` do `assets/serie.json`.

Para ver só a sala do tribunal, abre `assets/canais/tribunal/cenarios/tribunal/tribunal.tscn` e carrega em **F6**.

| Tecla | O que faz |
|---|---|
| 1 a 5 | Todos juntos: geral, Graça, Artur, juiz, apresentadora |
| 6 a 8 | As partes com a plateia por trás: os dois, Graça, Artur |
| 9 | O júri |
| 0 | O juiz na sua mesa, visto pelas partes |
| J | A apresentadora à frente do júri |
| ← → | Muda a expressão de quem está em plano |
| F | Essa pessoa fala e os outros olham para ela |
| A | A apresentadora vai de uma parte à outra, com a câmara atrás |
| P | Toda a gente de pé, ou sentada |
| M | O juiz bate o martelo |
| L | Troca os letreiros entre português e inglês |

**Testes.** `godot --headless --path . --fixed-fps 24 ferramentas/testes/testes.tscn` passa todos os
guiões sem imagem, em segundos, e diz o que ficou diferente de antes: tempos, planos, lugares e
caras. Se a mudança for de propósito, junta-se `-- aceitar`. No GitHub correm sozinhos em cada
pull request.

`ferramentas/elenco/elenco.tscn` mostra os personagens lado a lado: os do episódio ou os de qualquer
pasta `elenco`.

Para ver o episódio sem passar pelo menu, abre `motor/episodio/episodio.tscn` e carrega em F6. O genérico está em
`assets/canais/tribunal/cenarios/abertura/abertura.tscn`.

**Editar.** `motor/editor/editor.tscn` (F6) mostra o episódio com uma linha do tempo, onde se
mudam falas, caras, planos e tempos com o rato ([como](motor/editor/LEIAME.md)).

**Gravar.** `motor/gravar/gravar.tscn` (F6) grava tudo com um botão: cada língua, deitado e ao
alto, com legendas e miniatura ([como](motor/episodio/LEIAME.md#gravar-tudo)).

## Pastas

O `motor/` é comum a todos os canais, não sabe nada de nenhum e pode ir para outro projecto ([como](motor/LEIAME.md)).
Cada canal é uma pasta em `assets/canais/`.

| Pasta | Conteúdo |
|---|---|
| `motor/papel/` | Cartolina: transforma medidas em JSON em peças 3D |
| `motor/caras/` | Olhos, pálpebras, bocas e as 12 expressões |
| `motor/personagens/` | Montagem dos bonecos, gestos, piscar, olhar e falar |
| `motor/camara/` | Planos, cortes e aproximações |
| `motor/cenario/` | Monta um cenário a partir do seu JSON |
| `motor/episodio/` | Passa e grava um episódio a partir do guião ([campos](motor/episodio/LEIAME.md)) |
| `motor/menu/` | O menu inicial |
| `motor/editor/` | Editor visual do guião, com linha do tempo |
| `motor/gravar/` | Grava tudo o que é preciso para publicar, com um botão |
| `motor/miniatura/` | A miniatura do vídeo, com o molde de cada canal ([como](motor/miniatura/LEIAME.md)) |
| `motor/quadro/` | O ecrã das frases: fotografia à esquerda e frase à direita ([como](motor/quadro/LEIAME.md)) |
| `motor/exemplo/` | Um episódio mínimo num só ficheiro |
| `ferramentas/` | Cenas e scripts de apoio ao motor: testes, vozes de ensaio, ver bonecos |
| **`assets/`** | **Todo o conteúdo. O resto do projecto é só motor** |
| `assets/serie.json` | O que é comum a todos os canais, e com qual o menu abre |
| `assets/comum/` | Sons e objectos que servem a qualquer canal. Os sons fazem-se em `assets/comum/ferramentas/sons/` |
| `assets/canais/lendas/` | O canal das lendas |
| `assets/canais/tribunal/` | O canal do CourtCity |
| `assets/canais/word_by_word/` | O canal History Word by Word: frases de gente conhecida |
| … `serie.json` | O nome, a língua e o estilo desse canal |
| … `episodios/` | Uma pasta por episódio: guião, fonte, vozes |
| … `elenco/` | Um JSON por personagem ([como criar um novo](assets/canais/tribunal/elenco/LEIAME.md)) |
| … `aderecos/`, `cenarios/`, `sons/` | Objectos, cenários e sons só desse canal |
| … `testes/` | Experiências com os bonecos do canal, e o que se espera de cada guião |
| `assets/testes/` | Experiências que não são de nenhum canal |

**Regra:** um episódio só tem conteúdo, nunca código.

## Criar um canal

1. Cria `assets/canais/<nome>/episodios/<episódio>/guiao.json`. Podes começar por uma cópia de
   `motor/exemplo/guiao.json`. O canal aparece logo no menu.
2. Se quiseres nome, língua ou estilo próprios, junta um `assets/canais/<nome>/serie.json`
   ([campos](motor/LEIAME.md#seriejson)). Podes começar por uma cópia do das lendas.

O que o canal não tiver procura-se em `assets/comum/`. Os vídeos ficam em `gravacoes/<canal>/<língua>/`.
Para juntar uma língua a um canal: [Várias línguas](motor/LEIAME.md#várias-línguas).
Para levar um canal para outro projecto, leva a pasta dele, a `assets/comum/` e o `assets/serie.json`.

## Usar o motor noutro projecto

1. Copia a pasta do projecto toda, sem a `.git` nem a `.godot`.
2. Apaga a pasta `assets/`. O que fica abre sem erros, e o menu mostra o exemplo do motor.
3. Cria uma `assets/` nova com o teu conteúdo: ver [motor/LEIAME.md](motor/LEIAME.md).

O nome e o ícone do projecto mudam-se em Project Settings > Application > Config.

## Git LFS

Vídeos e `.wav` vão por Git LFS. Uma vez por computador: `git lfs install`. As falas (`.mp3`) e os
sons (`.ogg`) são pequenos e vão no Git normal.

A lenda da Muralha já tem as vozes do ElevenLabs, feitas com `ferramentas/vozes/elevenlabs.py`.

As do tribunal são só guias, de um sintetizador livre (Piper, voz "tugão", CC0), para
acertar o ritmo. As definitivas entram com os mesmos nomes: ver
`assets/canais/tribunal/episodios/S01/E01_guerra_das_pinhas/vozes/pt-PT/LEIAME.md`.
