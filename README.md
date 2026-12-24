# CourtCity

Uma cidade de cartão onde toda a gente se processa.
**PT:** Casos reais. Disparates nossos. · **EN:** Real cases. Our nonsense.

Godot 4.8, Forward+, GDScript.

## Ver a funcionar

Abre `cenarios/tribunal/tribunal.tscn` e carrega em **F6**.

| Tecla | O que faz |
|---|---|
| 1 a 5 | Planos: geral, Graça, Artur, juiz, jornalista |
| ← → | Muda a expressão de quem está em plano |
| F | Essa pessoa fala e os outros olham para ela |
| M | O juiz bate o martelo |
| L | Troca os letreiros entre português e inglês |

`ferramentas/elenco/elenco.tscn` mostra os 14 personagens lado a lado.

## Pastas

| Pasta | Conteúdo |
|---|---|
| `motor/papel/` | Cartolina: transforma medidas em JSON em peças 3D |
| `motor/caras/` | Olhos, pálpebras, bocas e as 12 expressões |
| `motor/personagens/` | Montagem dos bonecos, gestos, piscar, olhar e falar |
| `motor/camara/` | Planos, cortes e aproximações |
| `motor/cenario/` | Monta um cenário a partir do seu JSON |
| `elenco/` | Um JSON por personagem ([como criar um novo](elenco/LEIAME.md)) |
| `aderecos/` | Um JSON por objecto |
| `cenarios/` | Um cenário por pasta |
| `ferramentas/` | Cenas de apoio |
| `series/S01/E01_…/` | Só conteúdo: guião, fonte, vozes, vídeo |

**Regra:** um episódio só tem conteúdo, nunca código.

## Git LFS

Vídeos e áudios vão por Git LFS. Uma vez por computador: `git lfs install`.
