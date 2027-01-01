# Miniaturas

Cada canal tem um molde, igual em todos os vídeos. Cada episódio só diz a imagem e os textos.
Sai no ecrã de gravar, com «Miniatura» marcada, em 1280x720 e uma por língua. Só a miniatura, sem janela:

    godot --path . motor/gravar/gravar.tscn -- ja so=miniatura pasta=res://assets/canais/…

Sem molde no canal, a miniatura é a cena do episódio com o texto em baixo.

## O que muda em cada episódio

Em `miniatura`, no `guiao.json`:

```json
"miniatura": {
	"fala": "choro:5", "em": 3.4, "plano": "miniatura",
	"figura": {"quem": "meng", "expressao": "triste", "altura": 372, "centro": [0, 232]},
	"etiqueta": {"en": "CHINESE LEGEND", "pt-PT": "LENDA CHINESA"},
	"texto": {"en": "She cried.\n*The wall*\n*fell.*", "pt-PT": "Ela chorou.\n*A muralha*\n*caiu.*"}
}
```

| Campo | O que é |
|---|---|
| `fala`, `em`, `plano` | A cena que fica ao fundo: a fala, os segundos depois de ela começar e o plano |
| `imagem` | Em vez da cena, uma imagem da pasta do episódio: `"fundo.png"` |
| `figura` | Quem aparece em grande: um boneco do elenco (abaixo), ou uma imagem com fundo transparente: `"heroi.png"` |
| `texto` | `\n` muda de linha e o que estiver entre `*` fica com a cor forte. Três linhas de uma a três palavras lêem-se bem no telemóvel. Sem `texto`, vai o título |
| `etiqueta` | O texto curto da faixa. Sem ele, não há faixa |

Na `figura`: `quem`, `expressao`, `gesto`, `segura`, `vira` e `tomba` são como nos actores. `altura` é quanto se vê
de alto a baixo, em pontos (menos é mais perto), e `centro` o ponto do boneco que fica no meio. `"maos": false` esconde os
braços. `cara` muda a expressão só para a miniatura, com os campos de `motor/caras/expressoes.json`.

## O molde

Em `miniatura`, no `serie.json` do canal: `{"camadas": [...]}`, da de trás para a da frente, por cima da cena. As medidas são
para 1280x720, e `caixa` é `[x, y, largura, altura]`. As cores podem ter transparência: `#rrggbbaa`.
O canto inferior direito fica tapado pela duração do vídeo.

| `tipo` | Campos |
|---|---|
| `imagem` | A imagem que o episódio trouxer |
| `degrade` | `cores`, `pontos` (de 0 a 1), `angulo` (0 é da esquerda para a direita, 90 de cima para baixo) ou `centro` e `raio`, `mistura` (`multiplicar` ou `somar`) |
| `raios` | `centro`, `cor`, `quantos` |
| `figura` | `caixa`, `contorno`, `cor_contorno`, `brilho`, `cor_brilho` |
| `faixa` | `em`, `tamanho`, `cor`, `cor_faixa`, `inclina`, `folga` |
| `texto` | `caixa`, `cor`, `cor_forte`, `contorno`, `cor_contorno`, `sombra`, `cor_sombra`, `entre` (espaço entre linhas), `maximo` (a letra maior), `linhas` (quantas, se o texto não as trouxer), `encosta` (0 em cima, 1 em baixo), `maiusculas` |
| `moldura` | `largura`, `cor` |

`faixa` e `texto` têm `campo`, o nome do texto no episódio, e `letra`, um `.ttf` ou `.otf` com o caminho a partir da
pasta do `serie.json`. Com outro `campo` podem juntar-se mais textos ao molde.
