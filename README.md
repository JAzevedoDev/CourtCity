# CourtCity

Uma cidade de cartão onde toda a gente se processa.
**PT:** Casos reais. Disparates nossos. · **EN:** Real cases. Our nonsense.

Godot 4.8, Forward+, GDScript.

## Ver a funcionar

Carrega em **F5**: abre o menu inicial (`motor/menu/menu.tscn`), com botões para ver o episódio
do princípio ou a partir de uma cena, editá-lo, gravá-lo e ver os personagens. **Esc** volta sempre
ao menu.

A ver o episódio: **→** e **←** passam à fala seguinte ou à anterior, **espaço** pára e continua,
e mexer o rato mostra uma barra em baixo para ir para qualquer ponto.

O episódio que aparece escolhido é o `episodio` do `serie.json`.

Para ver só a sala do tribunal, abre `cenarios/tribunal/tribunal.tscn` e carrega em **F6**.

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
`cenarios/abertura/abertura.tscn`.

**Editar.** `motor/editor/editor.tscn` (F6) mostra o episódio com uma linha do tempo, onde se
mudam falas, caras, planos e tempos com o rato ([como](motor/editor/LEIAME.md)).

**Gravar.** `motor/gravar/gravar.tscn` (F6) grava tudo com um botão: cada língua, deitado e ao
alto, com legendas e miniatura ([como](motor/episodio/LEIAME.md#gravar-tudo)).

## Pastas

O `motor/` é independente da série e pode ir para outro projecto ([como](motor/LEIAME.md)).
O `serie.json` diz-lhe onde está o conteúdo do CourtCity.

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
| `motor/exemplo/` | Um episódio mínimo num só ficheiro |
| `elenco/` | Um JSON por personagem ([como criar um novo](elenco/LEIAME.md)) |
| `aderecos/` | Um JSON por objecto |
| `cenarios/` | Um cenário por pasta |
| `recursos/sons/` | Música, efeitos e ambientes, feitos por `ferramentas/sons/` |
| `ferramentas/` | Cenas e scripts de apoio |
| `series/S01/E01_…/` | Só conteúdo: guião, fonte, vozes, vídeo |

**Regra:** um episódio só tem conteúdo, nunca código.

## Git LFS

Vídeos e `.wav` vão por Git LFS. Uma vez por computador: `git lfs install`. As falas (`.mp3`) e os
sons (`.ogg`) são pequenos e vão no Git normal.

As vozes que lá estão são só guias, de um sintetizador livre (Piper, voz "tugão", CC0), para
acertar o ritmo. As definitivas entram com os mesmos nomes: ver
`series/S01/E01_guerra_das_pinhas/vozes/pt-PT/LEIAME.md`.
