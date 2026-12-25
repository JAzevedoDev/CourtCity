# Bonecos de imagens

Um boneco pode ser montado com imagens PNG recortadas, em vez de formas. O motor corta cada
imagem pelo contorno e dá-lhe espessura e sombra de cartolina. No guião usa-se como os outros:
fala, olha, gesticula, anda e tem as mesmas 12 expressões.

É boneco de imagens quem tiver `imagens` no seu JSON. Exemplo completo: `testes/pack_rgsdev/`.

## O boneco

| Campo | O que é |
|---|---|
| `imagens` | O JSON do pack: `res://…` ou relativo ao `serie.json` |
| `pele`, `cores` | As cores. Multiplicam a imagem, por isso as peças brancas são as que mais mudam |
| `pecas` | Por parte (`cabeca`, `corpo`, `mao_esq`, `mao_dir`, `pe_esq`, `pe_dir`, `asa_esq`, `asa_dir`), uma lista de `{"imagem", "cor", "z"}`. Só a `cabeca` é obrigatória |
| `cara.olhos`, `cara.boca` | Imagens dos olhos e da boca em repouso. A boca é opcional |
| `cara.vivos` | `true`: pupilas e pálpebras do motor sobre os olhos da imagem. Sem isto, os olhos não mudam |
| `cara.sobrancelha` | Cor das sobrancelhas. Sem isto, não tem |
| `pista` | O movimento de quem está parado, em vez do que estiver no pack (o morcego usa `voar`) |
| `accoes` | Como nos outros bonecos, e um passo pode ser `{"pista": "cair"}` |

`"gesto": "pose"` levanta quem caiu.

## O pack

Medidas em píxeis das imagens originais, com o `y` a crescer para baixo.

| Campo | O que é |
|---|---|
| `pasta`, `escala` | Onde estão os PNG e quantos pontos vale um píxel |
| `chao` | O ponto do chão, ao meio do boneco |
| `centros`, `imagens` | O centro de cada parte, à volta do qual roda, e o de cada imagem |
| `cara` | Olhos `[x, y, raio_x, raio_y]`, raio da pupila e sítio e medida da boca |
| `pistas` | Movimentos: `passos` por quadro (12 por segundo) e, por parte, `[x, y, graus]` em relação ao boneco parado, com o `y` para cima. `fica` pára no último quadro |

Ao importar os PNG no Godot: `Mipmaps > Generate` ligado e `Detect 3D > Compress To` desligado.
