name = "Wendy Reformulada"
description = "A Wendy luta junto com a Abigail: elixires com funções próprias, invocação rápida, perda menor quando a Abigail morre, viagem entre as lápides que você construir e uma barra de Vínculo que paga três golpes em dupla."
author = "wrongcolor"
version = "0.10.0"

api_version = 10

dont_starve_compatible = false
dst_compatible = true
reign_of_giants_compatible = false
shipwrecked_compatible = false
hamlet_compatible = false

all_clients_require_mod = true
client_only_mod = false

forumthread = ""
priority = 0

-- Each player's own keys. There is no ipairs here.
local pt = locale == "pt" or locale == "br"
local LETTERS = { "B", "C", "F", "G", "H", "J", "K", "L", "N", "O", "P", "R", "T", "V", "X", "Z" }
local keys = { { description = pt and "Desligada" or "Off", data = false } }
for i = 1, #LETTERS do
    keys[i + 1] = { description = LETTERS[i], data = "KEY_" .. LETTERS[i] }
end

configuration_options = {
    {
        name = "ALL_SKILLS",
        label = pt and "Árvore da Wendy completa" or "Wendy's full skill tree",
        hover = pt and "Um ponto de insight para cada habilidade, e os caminhos de luz e sombra abertos juntos." or "An insight point for every skill, with the paths of light and shadow open together.",
        options = {
            { description = pt and "Liberada" or "Unlocked", data = true },
            { description = pt and "Regras do jogo" or "Game rules", data = false },
        },
        default = true,
    },
    {
        name = "KEY_TWIN",
        label = pt and "Golpe Gêmeo (30)" or "Twin Strike (30)",
        hover = pt and "Abigail avança no alvo, e seu próximo ataque causa o dobro de dano." or "Abigail dashes at the target and your next hit deals double damage.",
        options = keys,
        client = true,
        default = "KEY_R",
    },
    {
        name = "KEY_SWAP",
        label = pt and "Troca de Almas (40)" or "Soul Swap (40)",
        hover = pt and "Você e a Abigail trocam de lugar." or "You and Abigail trade places.",
        options = keys,
        client = true,
        default = "KEY_T",
    },
    {
        name = "KEY_MOURNING",
        label = pt and "Luto Compartilhado (100)" or "Shared Mourning (100)",
        hover = pt and "Por 10 s, Abigail ataca 2x mais rápido e recebe metade do seu dano." or "For 10 s Abigail attacks twice as fast and takes half of your damage.",
        options = keys,
        client = true,
        default = "KEY_G",
    },
}
