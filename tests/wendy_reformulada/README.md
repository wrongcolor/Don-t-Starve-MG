# Testes do mod Wendy Reformulada

Rodam o mod dentro de servidores dedicados reais de Don't Starve Together, sem tela.

```bash
bash tests/wendy_reformulada/run.sh                       # tudo, uns 3 a 5 minutos
bash tests/wendy_reformulada/run.sh drinks bond1          # só algumas suítes
bash tests/wendy_reformulada/run.sh passage:caves         # em um mundo de cavernas
```

Precisa do Git Bash no Windows e do **Don't Starve Together Dedicated Server**, instalado pela Steam em Ferramentas.

| Suíte | O que confere |
|---|---|
| `abigail` | Invocação, dano, morte e elixires na Abigail |
| `bond1`, `bond2` | Barra de Vínculo e a Fusão das irmãs (partes de `bond.lua`) |
| `drinks` | Elixires que a Wendy bebe |
| `superdrinks1`, `superdrinks2` | Elixires da escuridão (1) e da luz (2), na Wendy e na Abigail (partes de `superdrinks.lua`) |
| `elixir_fx` | Desenho dos espíritos, das sombras e da lua, que um servidor sem tela não executa |
| `healing` | Os dois elixires de cura, nas duas irmãs |
| `experience` | Ghastly Experience na Abigail: níveis, tamanho e o grito |
| `graves` | Mourning Glory das lápides decoradas, pilha sem limite e fantasmas que seguem a Wendy |
| `slots` | Até três elixires juntos em cada irmã, os ícones deles e o peso com o Vigor Mortis |
| `skilltree` | Árvore de habilidades completa, sem estragar o perfil do jogador |
| `config` | Tela de configuração, pontos de habilidade, e um mundo com as regras mudadas nela |
| `passage` | Lápides, custo, convites, lua cheia e urna |
| `passage_scene` | Abigail na flor, viagem interrompida e preço mostrado |
| `map_effects` | Mapa de destinos, efeitos e a cena da viagem |
| `minimap` | O mapa de viagem devolve o minimapa do mod "Minimap HUD" (tela e minimapa simulados) |
| `restart` | A rede de lápides sobrevive a reabrir o mundo |

## Opções

| Variável | Para quê | Padrão |
|---|---|---|
| `DST_SERVER` | Pasta do servidor dedicado | a da Steam em `E:` |
| `JOBS` | Servidores ao mesmo tempo | 3 |
| `LIMIT` | Segundos por servidor | 150 |
| `WR_TEST_DIR` | Onde ficam os mundos e logs dos testes | pasta temporária |

O script copia o mod e as suítes para a pasta `mods` do servidor dedicado e remove só o que ele mesmo copiou. O jogo e os seus mundos não são tocados.

## O que os testes não veem

O servidor não tem imagem, som nem fim de animação. O mapa é testado com uma tela simulada. O visual, uma partida com duas pessoas e lutas contra bosses precisam ser vistos no jogo.
