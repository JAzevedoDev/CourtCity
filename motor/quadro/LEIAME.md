# O ecrã das frases

À esquerda a fotografia de uma pessoa, com o nome e quem foi. À direita, em grande, o que ela disse.
Num vídeo ao alto, a fotografia fica em cima.

## Fazer outra pessoa

1. Copia a pasta `assets/canais/word_by_word/episodios/W01_churchill` com outro nome.
2. Troca as imagens de `fotos/`.
3. No `guiao.json`, muda a pessoa, a cor, as fotos e as frases. E em `fonte.md`, de onde vêm.

## A pessoa: `quadro`, no princípio do `guiao.json`

| Campo | O que é |
|---|---|
| `segundos` | Quanto tempo fica cada frase no ecrã. Sem ele vale o do canal e, sem esse, 8 |
| `pensar` | Quanto tempo a frase fica, no mínimo, depois de a voz acabar. Também pode estar no canal |
| `nome`, `anos`, `descricao` | O que se lê por baixo da fotografia. Cada um é um texto, ou um por língua |
| `cor`, `cor_realce`, `cor_anos` | O fundo da frase, as palavras em destaque e as datas |
| `fotos` | `{"gabinete": {"ficheiro": "fotos/gabinete.jpg", "cara": [0.64, 0.28, 0.28]}}` |

`cara` diz onde está a cara na imagem, para ficar sempre no mesmo sítio e quase do mesmo tamanho: o meio dela
e a altura, da testa ao queixo, em partes da imagem (0 é à esquerda e em cima, 1 é à direita e em baixo).
Uma altura mais pequena aproxima mais.

## Cada frase

```json
{"personagem": "narrador", "tipo": "facto", "fonte": "Hansard, …",
	"quadro": {
		"foto": "gabinete",
		"realce": {"en": "to so few."},
		"quando": {"en": "20 August 1940, House of Commons"},
		"ocasiao": {"en": "On the airmen fighting the Battle of Britain"}
	},
	"vozes": {"en": {"fala": "Never in the field of…", "audio": "vozes/en/06_narrador.mp3"}}}
```

- A frase que se vê é a da fala. O tamanho da letra acerta-se sozinho.
- `foto` é opcional: sem ela, fica a da frase anterior. A passagem de uma para a outra é suave.
- `realce` é o bocado que fica na cor de destaque, escrito tal como está na frase.
- Sem o ficheiro de `audio`, passa em silêncio. Quando o ficheiro existir, ouve-se; se a voz for mais comprida
  do que os `segundos`, a frase espera por ela.
- Num momento sem voz, a frase vem em `texto`: `{"momento": "abertura", "dura": 5, "quadro": {"texto": {"en": "…"}}}`.

As legendas não se escrevem por cima deste ecrã, mas saem no ficheiro `.srt`.

## O canal: `quadro`, no `serie.json`

`letra` é a das frases e do nome, `letra_texto` a do resto (caminhos a partir da pasta do canal), `pensar` o tempo depois da voz, `segundos` o
tempo de cada frase em todos os episódios que não digam outro, e `pensar` o que ela fica depois de a voz acabar.
