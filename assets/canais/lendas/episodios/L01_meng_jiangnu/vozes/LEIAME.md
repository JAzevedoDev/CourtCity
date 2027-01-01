Vozes do ElevenLabs, modelo v4, feitas por `ferramentas/vozes/elevenlabs.py`. A voz de cada personagem está no
`elevenlabs.json`, na pasta do canal. Para trocar uma, muda-se lá o nome e o `id` e refazem-se só as falas dela:

    python ferramentas/vozes/elevenlabs.py assets/canais/lendas/episodios/L01_meng_jiangnu en so=meng

Cada `.mp3` pode ser trocado por outro com o mesmo nome. As durações podem ser diferentes: imagens, cortes,
legendas e bocas acertam-se sozinhos.

O inglês (`en`) é a língua principal; o português está em `pt-PT`, com os mesmos nomes. O texto de cada ficheiro
está no `guiao.json`.
