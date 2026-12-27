# Criar um personagem

Copia um JSON desta pasta, muda o nome do ficheiro (é o `id`) e abre
`ferramentas/elenco/elenco.tscn` para o ver.

Medidas em pontos (100 = 1 metro). `x = 0` é o centro e `y = 0` é o chão. Na cabeça, os
valores são a partir do centro dela (`cabeca.y`). Cada peça da lista fica à frente da
anterior; `"z"` muda isso.

## Formas

| Forma | Exemplo |
|---|---|
| Polígono | `"pontos": [[0,10],[20,0]]`, com `"curva": true` para arredondar |
| Metade espelhada | `"espelho": true`: desenha só o lado direito, de cima para baixo |
| Elipse | `"elipse": [x, y, raio_x, raio_y]` |
| Rectângulo | `"ret": [x, y, largura, altura]`, `"canto": 5` |
| Muitos rectângulos numa peça só | `"rets": [[x, y, largura, altura], …]`, como os tijolos de um muro |
| Linha | `"linha": [[x,y],[x,y]], "largura": 8` |
| Aro, flor, gota | `"anel": [x,y,rx,ry,grossura]`, `"flor": [x,y,raio]`, `"gota": [x,y,raio]` |

`"vezes": [[0,0],[40,0]]` repete a peça. `"cor"` é um nome de `"cores"`, `"pele"` ou `#rrggbb`.

## Cara e braços

Olhos, pálpebras e bocas são iguais em todos. Só se escolhe a altura (`olhos_y`, `boca_y`)
e as sobrancelhas. O que for posto em `cabeca.frente` tapa a cara: chapéus, franjas, óculos.

`pose` diz onde está cada mão a partir do ombro, `[para fora, para cima]`. O cotovelo dobra
sozinho. `segura_esq` e `segura_dir` são nomes de ficheiros de `aderecos/`.
`esq` e `dir` são os lados da imagem, não os do boneco.

`andar` dá-lhe um andar próprio, e `"mole"` numa peça deixa-a a abanar.

`gestos` junta gestos só deste boneco, e `accoes` são sequências com sons, como o martelo do
juiz. Os campos todos estão em [motor/LEIAME.md](../motor/LEIAME.md).
