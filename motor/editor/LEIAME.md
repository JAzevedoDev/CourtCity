# Editor

Abre `motor/editor/editor.tscn` e carrega em F6. À esquerda está a imagem, à direita os campos da
fala escolhida e em baixo a linha do tempo. Cada mudança volta a passar essa fala.

O editor escreve no `guiao.json`, e só no que mudou: o resto do ficheiro fica letra por letra
como estava. Continua a poder editar-se o JSON à mão. Se o ficheiro mudar por fora, o editor
lê-o outra vez; se houver mudanças por guardar, não escreve por cima e avisa.

## Bonecos na imagem

Escolher uma fala ou um corte na linha do tempo mostra logo como fica a imagem nesse ponto, sem som.

| Gesto | O que faz |
|---|---|
| Arrastar um boneco | Muda-o de sítio |
| Arrastar «início» ou «fim» | Muda de onde parte e onde chega quem anda nesta fala |
| Para a frente, Para trás | Põe-no à frente ou atrás de quem estiver ao pé. Quem anda vai todo |
| Outro clique no mesmo sítio | Escolhe quem está tapado por ele |

- Vale a partir da fala escolhida, e até outra fala o mudar de sítio. Com um corte escolhido, vale a partir do corte.
- Arrastar para cima ou para baixo só o tira do chão se for bastante, para não ficar no ar sem querer.
- Se a fala já o põe num sítio ou o faz andar, muda esses números (`em` e `anda`). Se não, acrescenta um `em`.
- Se vier a andar de uma fala anterior e o mudares nesta, pára onde o puseres.
- Se o início ou o fim ficarem fora da imagem, aparecem na borda.
- Com o episódio a correr, carregar num boneco pára a imagem e escolhe a fala que se está a ver.

## Linha do tempo

| Gesto | O que faz |
|---|---|
| Carregar numa fala | Escolhe-a |
| Dois cliques | Vê a partir dali |
| Arrastar uma fala | Entra mais cedo, por cima da anterior (`entra`), ou espera mais (`antes`) |
| Arrastar o fim de um momento | Muda a duração |
| Arrastar um losango | Muda o instante de um corte |
| Roda / Ctrl + roda | Anda para os lados / aproxima |

As falas seguintes vão sempre atrás, porque cada uma começa quando a anterior acaba.

## Teclas

| Tecla | O que faz |
|---|---|
| Espaço | Vê a partir da fala escolhida, pára e continua |
| R | Só esta fala |
| ← → | Fala anterior ou seguinte |
| Delete | Apaga a fala ou o corte |
| Ctrl + D | Duplica |
| Ctrl + Z, Ctrl + Y | Desfaz, refaz |
| Ctrl + S | Guarda |

## Bom saber

- O que não tiver campo próprio, como os gestos em `actores`, `mover` ou `cartao`, muda-se na caixa do JSON da fala.
- Mudar o texto de uma fala não muda o áudio dela, que tem de se gravar outra vez.
- «Ao alto» mostra como a cena fica num Short, com as pessoas de cada plano enquadradas para um ecrã estreito.
- Os `shorts` e a `miniatura` continuam a apontar para as mesmas falas quando se juntam, apagam ou trocam outras.
- O editor não cria bonecos nem cenários, nem partes novas. Isso faz-se nos JSON.
