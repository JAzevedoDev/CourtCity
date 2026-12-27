# Editor

Abre `motor/editor/editor.tscn` e carrega em F6. À esquerda está a imagem, à direita os campos da
fala escolhida e em baixo a linha do tempo. Cada mudança volta a passar essa fala.

O editor escreve no `guiao.json`, e só no que mudou: o resto do ficheiro fica letra por letra
como estava. Continua a poder editar-se o JSON à mão. Se o ficheiro mudar por fora, o editor
lê-o outra vez; se houver mudanças por guardar, não escreve por cima e avisa.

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

- O que não tiver campo próprio, como `actores`, `mover` ou `cartao`, muda-se na caixa do JSON da fala.
- Mudar o texto de uma fala não muda o áudio dela, que tem de se gravar outra vez.
- «Ao alto» mostra como a cena fica num Short, com as pessoas de cada plano enquadradas para um ecrã estreito.
- Os `shorts` e a `miniatura` continuam a apontar para as mesmas falas quando se juntam, apagam ou trocam outras.
- O editor não cria bonecos nem cenários, nem partes novas. Isso faz-se nos JSON.
