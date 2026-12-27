# O motor

Passa e grava episódios de bonecos de cartão a partir de JSON. Não sabe nada do CourtCity:
nomes, cenários, sons e guiões estão todos fora desta pasta.

## Usar noutro projecto

1. Copia o projecto todo e apaga a pasta `assets/`, que é a do conteúdo. O menu passa a mostrar o exemplo.
2. Cria `assets/serie.json`, por exemplo:

```json
{"nome": "A minha série", "lingua": "pt-PT", "episodio": "series/E01", "episodios": "series"}
```

3. Cria `assets/series/E01/guiao.json`. Podes começar por uma cópia de `motor/exemplo/guiao.json`.
4. F5. Os bonecos, objectos, cenários e sons que se repetem vão para `assets/elenco`, `assets/aderecos`,
   `assets/cenarios` e `assets/sons`.

O exemplo é um episódio completo num único ficheiro. Para o ver:

    godot --path . motor/episodio/episodio.tscn -- pasta=res://motor/exemplo

## Um ficheiro ou vários

Um `guiao.json` pode trazer tudo lá dentro:

```json
{
	"titulo": {"pt-PT": "…", "en": "…"},
	"cenario": "jardim",
	"elenco": {"bola": {}, "quadrado": {}},
	"aderecos": {},
	"cenarios": {"jardim": {}},
	"partes": [{"nome": "inicio", "falas": []}]
}
```

O que não estiver no guião procura-se nas pastas da série. Assim, bonecos e salas que se
repetem ficam num ficheiro próprio e servem para todos os episódios. Se existir nos dois
sítios, ganha o do guião. Só os áudios têm de ser sempre ficheiros à parte.

## `serie.json`

Diz onde está o conteúdo. O motor usa o mais próximo da pasta do guião, a subir, ou o de `assets/`.
Os caminhos são relativos à pasta do `serie.json`. É opcional.

| Campo | O que é |
|---|---|
| `lingua`, `episodio` | O que passa quando não se escolhe nada |
| `episodios` | Pasta onde o menu (`motor/menu/menu.tscn`) procura episódios |
| `menu` | Mais botões para o menu: `[{"nome": "Ver os personagens", "cena": "ferramentas/elenco/elenco.tscn"}]` |
| `elenco`, `aderecos`, `sons` | Pastas com um ficheiro por boneco, objecto ou som (`.ogg`) |
| `cenarios` | Pasta com `<nome>/<nome>.json` e, se for preciso luz própria, `<nome>/<nome>.tscn` |
| `volumes` | Em decibéis, para toda a série: `{"vozes": 0, "sons": -7}`. `sons` são os efeitos e a música das passagens; `fundos`, a música e os fundos em contínuo (sem valor, seguem os `sons`). Cada episódio acerta-se depois no ecrã de gravar, que escreve um `volumes.json` na pasta dele |
| `musicas` | Quais dos fundos em contínuo são música: `["muralha_guzheng"]`. A barra do menu inicial só mexe nestes |
| `acabamento` | O estilo de toda a imagem: um nome de `motor/efeitos/estilos/`, ou `{"nome": "cinema", "forca": 0.8}` |
| `camara` | `{"mao": 0.35}`: quanto treme a câmara, como se alguém a segurasse. 0 é parada |
| `planos` | `"auto"` para o motor escolher os planos das falas que não os tragam |
| `enquadramentos` | Altura e desvio dos planos de pessoas, se os bonecos forem mais baixos ou mais altos: `{"perto": [500, -40]}` |
| `reaccoes` | `false` para ninguém reagir sozinho |
| `generico`, `fecho` | Cenas antes e depois do episódio: `{"cena": "…tscn", "comecar_em": 5.9}` |

## Cenário

Medidas em pontos: 100 são 1 metro, `x = 0` é o centro e `y = 0` é o chão.

| Campo | O que é |
|---|---|
| `planos` | Enquadramentos: `{"centro": [x, y], "altura": 560}`. Tem de haver um chamado `geral` |
| … `lado` | Um cenário pode ter vários lados, como os dois sentidos de uma sala. O corte troca de lado |
| … `seguir`, `limites` | A câmara vai atrás de um actor, sem passar dos limites `[x mínimo, x máximo]` |
| … `ao_alto` | O enquadramento num ecrã ao alto, `{"centro", "altura"}`. Sem isto, o motor enquadra quem o plano mostra. Serve para planos de coisas, e não de pessoas |
| … `sem` | Actores que não aparecem neste plano |
| `grupos` | Peças: `nome`, `z` (metros, negativo é atrás), `lado` (ou `todos`), `pecas` ou `adereco` |
| … `pivo` | O ponto à volta do qual o grupo roda |
| … `sombra` | `false` para o grupo não fazer sombra, como um céu, uma nuvem ou um título |
| `actores` | `{"id": "bola", "marcas": {"geral": {"em": [x, y], "z": 0, "escala": 1}}}`, uma marca por lado |
| … `senta`, `figurante` | Quem se senta, e se se levanta e cochicha com os outros |
| `cores`, `chao`, `textos` | Paleta, cor do chão e letreiros em cada língua |
| `luz` | A hora do dia: `{"cor": "#ffd9a0", "forca": 1.1, "ambiente": "#c0c8ff", "ambiente_forca": 0.4}` |

As formas das peças são as dos bonecos.

Um título escreve-se com `"cabe": true`: `{"texto": "TITULO", "em": [0, 650], "tamanho": 150, "cabe": true}`.
Parte-se em linhas ou diminui a letra para caber em qualquer ecrã, e o que estiver por baixo desce.

Numa lista de peças também pode haver fumo, que sobe sempre a direito e fica para trás quando a
peça anda: `{"efeito": "fumo", "em": [x, y], "tamanho": [150, 280]}`. `forca` e `cor` são opcionais.

## Boneco

Cada boneco tem `pernas`, `corpo`, `cabeca`, `cara` e `bracos`, feitos de peças. Também pode ter:

| Campo | O que é |
|---|---|
| `pose` | Onde está cada mão ao entrar em cena |
| `gestos` | Gestos só dele, que se juntam aos de `motor/personagens/gestos.json` |
| `accoes` | Sequências: `[{"gesto": "…", "som": "…", "abana": 0.05, "dura": 0.1}]` |
| `segura_esq`, `segura_dir` | Adereços nas mãos. Com `"pendura": 1` no adereço, abana como uma mala |
| `andar` | O andar dele: `passada`, `pe` (altura do pé), `salto`, `ginga`, `inclina`, `bracos`, `rodar`. O que faltar é o normal, em `personagens/pernas.gd` |
| `reage` | De 0 a 1: quanto liga ao que os outros dizem. O juiz tem 0.4 |
| `reaccoes` | As reacções dele em cada caso, em vez das de `personagens/reaccoes.json` |

Para andar com joelhos, cada peça de `pernas` tem duas `vezes`, uma por perna.

`traco` dá a todas as peças do boneco um contorno e uma sombra, como nos desenhos animados:
`{"contorno": 11, "sombra": [0.2, 0.15], "tremor": 0, "lados": 36}`. A sombra diz para onde vem a
luz, em partes da largura da peça. Uma peça pode trocar ou tirar qualquer um deles, com
`"contorno": 0` ou `"sombra": null`.

Na `cara`, `olhos` são quantos se quiser, `[[x, y, raio_x, raio_y], …]`; `"branco": false` faz deles
dois pontos, `pupila` é a medida das pupilas, `boca_medida` a da boca, e `"nariz": false` tira-o.
`"amendoados": true` faz os olhos em bico, com o canto de fora mais alto. `"veias": true` raia-os de sangue. `aro` é a grossura do contorno deles.
Nos `bracos`, `mao` é `{"raio": 25, "cor": "pele"}` ou `{"pecas": […]}` (a mão direita; a outra sai ao espelho), e `"soltos": true` deixa só as mãos, no ar.
Quem só tiver uma mão leva `"lados": ["dir"]`.

Uma peça da cabeça ou do corpo com `"mole": {"pivo": [x, y], "forca": 1}` fica solta: abana atrás
do movimento à volta desse ponto. Serve para cabelos, laços e pompons.

### Gestos

Um gesto é a posição de cada mão a partir do ombro, `[para fora, para cima]`. Para chegar à cara,
que em cada boneco está num sítio, mede-se a partir do meio dela: `{"na": "cabeca", "em": [26, -92]}`
(ou `"na": "peito"`), e `"frente": true` põe os braços à frente da cabeça. Com `passos` é uma
sequência: cada um tem `dura` e pode ter `mola` (estica ou encolhe o corpo), `som` e `abana`.

`apontar_raiva`, `bater_na_mesa`, `cruzar_bracos`, `cocar_cabeca`, `mao_na_cara`, `limpar_testa`,
`pensar`, `bater_palmas`, `esfregar_maos`, `dizer_adeus`, `negar_com_dedo`, `dar_de_ombros`,
`murro_no_ar`, `tapar_ouvidos`, `mao_no_peito`, `maos_na_anca`, `mao_na_anca`, `apontar`,
`apontar_esq`, `encolher`, `bracos_no_ar`, `erguer_objecto`, `esconder`, `repouso`.
Vêem-se todos a mexer com `-- pasta=res://assets/testes/gestos`, e os andares com `assets/testes/andar`.

### De lado e de costas

O motor arruma as mesmas peças: de lado vê-se um olho, o nariz sai da cara e os braços ficam um à
frente do outro; de costas vê-se o que está atrás. Se uma peça de `cabeca.frente` ficar mal de lado,
`"na_cara": true` fá-la andar com a cara (óculos, bigodes) e `false` deixa-a na cabeça (chapéus).
`perfil_x`, em `cara`, é onde fica o nariz de lado (94 se faltar).

Um adereço pode ter `"na_mao": 0.36`, o tamanho com que se segura. `assets/testes/objectos` mostra tudo.

### O que fazem sozinhos

Piscam os olhos, respiram, mexem a mão livre enquanto falam, assustam-se com um grito, bufam numa
fala comprida e desconfiam de quem mente. Quem tiver ordens do guião nessa fala só faz o que ele diz.
Desliga-se numa fala com `"reaccoes": false`, ou em toda a série no `serie.json`.

Expressões: `neutro`, `zangado`, `berros`, `desconfiado`, `farto`, `espantado`, `triste`,
`contente`, `gozao`, `mentir`, `nojo`, `dormir`.

## Guião

Todos os campos: [episodio/LEIAME.md](episodio/LEIAME.md).
