# O motor

Passa e grava episódios de bonecos de cartão a partir de JSON. Não sabe nada do CourtCity:
nomes, cenários, sons e guiões estão todos fora desta pasta.

## Usar noutro projecto

1. Copia a pasta `motor/` para a raiz de um projecto Godot 4.8 (Forward+).
2. Cria um `guiao.json`. Podes começar por uma cópia de `motor/exemplo/guiao.json`.
3. Abre `motor/episodio/episodio.tscn`, escolhe a pasta do guião no nó `Episodio` e carrega em F6.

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

Diz onde está o conteúdo. O motor usa o mais próximo da pasta do guião, a subir até à raiz.
Os caminhos são relativos à pasta do `serie.json`. É opcional.

| Campo | O que é |
|---|---|
| `lingua`, `episodio` | O que passa quando não se escolhe nada |
| `elenco`, `aderecos`, `sons` | Pastas com um ficheiro por boneco, objecto ou som (`.ogg`) |
| `cenarios` | Pasta com `<nome>/<nome>.json` e, se for preciso luz própria, `<nome>/<nome>.tscn` |
| `volumes` | Em decibéis, para toda a série: `{"vozes": 0, "sons": -7}`. `sons` são os efeitos, os fundos e a música das passagens |
| `acabamento` | O estilo de toda a imagem: um nome de `motor/efeitos/estilos/`, ou `{"nome": "cinema", "forca": 0.8}` |
| `generico`, `fecho` | Cenas antes e depois do episódio: `{"cena": "…tscn", "comecar_em": 5.9}` |

## Cenário

Medidas em pontos: 100 são 1 metro, `x = 0` é o centro e `y = 0` é o chão.

| Campo | O que é |
|---|---|
| `planos` | Enquadramentos: `{"centro": [x, y], "altura": 560}`. Tem de haver um chamado `geral` |
| … `lado` | Um cenário pode ter vários lados, como os dois sentidos de uma sala. O corte troca de lado |
| … `seguir`, `limites` | A câmara vai atrás de um actor, sem passar dos limites `[x mínimo, x máximo]` |
| … `sem` | Actores que não aparecem neste plano |
| `grupos` | Peças: `nome`, `z` (metros, negativo é atrás), `lado` (ou `todos`), `pecas` ou `adereco` |
| … `pivo` | O ponto à volta do qual o grupo roda |
| `actores` | `{"id": "bola", "marcas": {"geral": {"em": [x, y], "z": 0, "escala": 1}}}`, uma marca por lado |
| … `senta`, `figurante` | Quem se senta, e se se levanta e cochicha com os outros |
| `cores`, `chao`, `textos` | Paleta, cor do chão e letreiros em cada língua |

As formas das peças são as dos bonecos.

Numa lista de peças também pode haver fumo, que sobe sempre a direito e fica para trás quando a
peça anda: `{"efeito": "fumo", "em": [x, y], "tamanho": [150, 280]}`. `forca` e `cor` são opcionais.

## Boneco

Cada boneco tem `pernas`, `corpo`, `cabeca`, `cara` e `bracos`, feitos de peças. Também pode ter:

| Campo | O que é |
|---|---|
| `pose` | Onde está cada mão ao entrar em cena |
| `gestos` | Gestos só dele, que se juntam aos de `motor/personagens/gestos.json` |
| `accoes` | Sequências: `[{"gesto": "…", "som": "…", "abana": 0.05, "dura": 0.1}]` |
| `segura_esq`, `segura_dir` | Adereços nas mãos |

Um boneco também pode ser feito de imagens PNG: [imagens/LEIAME.md](imagens/LEIAME.md).

Expressões: `neutro`, `zangado`, `berros`, `desconfiado`, `farto`, `espantado`, `triste`,
`contente`, `gozao`, `mentir`, `nojo`, `dormir`.

## Guião

Todos os campos: [episodio/LEIAME.md](episodio/LEIAME.md).
