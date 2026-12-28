name = "Wendy Reformulada"
description = "A Wendy luta junto com a Abigail: elixires com funções próprias, invocação rápida, perda menor quando a Abigail morre, viagem entre lápides e uma barra de Vínculo que paga três golpes em dupla."
author = "wrongcolor"
version = "0.14.0"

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

-- The configuration screen. There is no ipairs here. World rules are named after
-- the number they replace in main/numbers.lua, and the defaults must match it
-- (the "config" test suite checks both).
local pt = locale == "pt" or locale == "br"
local function T(en, br) return pt and br or en end

configuration_options = {}
local function Add(option)
    configuration_options[#configuration_options + 1] = option
end

-- The game draws an option with a single nameless choice as a title.
local function Section(name, label, hover, client)
    Add({ name = name, label = label, hover = hover, client = client, default = 0, options = { { description = "", data = 0 } } })
end

local LETTERS = { "B", "C", "F", "G", "H", "J", "K", "L", "N", "O", "P", "R", "T", "V", "X", "Z" }
local function Key(name, default, label, hover)
    local keys = { { description = T("Off", "Desligada"), data = false } }
    for i = 1, #LETTERS do
        keys[i + 1] = { description = LETTERS[i], data = "KEY_" .. LETTERS[i] }
    end
    Add({ name = name, label = label, hover = hover, options = keys, client = true, default = default })
end

-- before, after: text around each number. names: a text of its own for some.
local function Rule(name, default, values, label, hover, before, after, names)
    local options = {}
    for i = 1, #values do
        local value = values[i]
        local text = names ~= nil and names[value] or (before or "") .. value .. (after or "")
        options[i] = { description = value == default and text .. T(" (default)", " (padrão)") or text, data = value }
    end
    Add({ name = name, label = label, hover = hover, options = options, default = default })
end

Section("TITLE_KEYS", T("Keys", "Teclas"), T("Each player picks their own.", "Cada jogador escolhe as suas."), true)
Key("KEY_TWIN", "KEY_R", T("Twin Strike", "Golpe Gêmeo"),
    T("Abigail dashes at the target and your next hit deals double damage.", "Abigail avança no alvo, e seu próximo ataque causa o dobro de dano."))
Key("KEY_SWAP", "KEY_T", T("Soul Swap", "Troca de Almas"),
    T("You and Abigail trade places.", "Você e a Abigail trocam de lugar."))
Key("KEY_MOURNING", "KEY_G", T("Shared Mourning", "Luto Compartilhado"),
    T("For 10 s Abigail attacks twice as fast and takes half of your damage.", "Por 10 s, Abigail ataca 2x mais rápido e recebe metade do seu dano."))

local WORLD = T("These rules belong to the world: change them in the world's own Mods tab.", "Estas regras são do mundo: mude na aba Mods do próprio mundo.")
local BOND = T("How much of the bar, which holds 100, each use takes.", "Quanto cada uso tira da barra, que vai até 100.")
Section("TITLE_BOND", T("Bond", "Vínculo"), WORLD)
Rule("TWIN_COST", 10, { 5, 10, 15, 20, 30, 40 }, T("Twin Strike cost", "Custo do Golpe Gêmeo"), BOND)
Rule("SWAP_COST", 20, { 5, 10, 20, 30, 40, 50 }, T("Soul Swap cost", "Custo da Troca de Almas"), BOND)
Rule("MOURNING_COST", 50, { 25, 40, 50, 60, 75, 100 }, T("Shared Mourning cost", "Custo do Luto Compartilhado"), BOND)
Rule("BOND_GAIN", 4, { 2, 3, 4, 6, 8 }, T("Bond per shared hit", "Vínculo por golpe em dupla"),
    T("Gained when Abigail hits what Wendy has just hit.", "Ganho quando a Abigail acerta quem a Wendy acabou de acertar."), "+")

Section("TITLE_ABIGAIL", "Abigail", WORLD)
Rule("DAY_DAMAGE", 20, { 15, 20, 25, 30 }, T("Damage by day", "Dano de dia"),
    T("Dusk (25) and night (40) don't change. The game uses 15.", "O entardecer (25) e a noite (40) não mudam. No jogo, são 15."))

Section("TITLE_ELIXIRS", T("Elixirs", "Elixires"), WORLD)
Rule("MAX_ELIXIRS", 3, { 1, 2, 3 }, T("Elixirs at once", "Elixires ao mesmo tempo"),
    T("On each sister, super elixirs included.", "Em cada irmã, contando os super elixires."))
Rule("DRINK_TWIN_COST", 400, { 200, 300, 400, 600, 800 }, T("Damage for each shadow", "Dano para cada sombra"),
    T("Elixir of darkness: what Wendy must deal to call a shadow of Abigail.", "Elixir da escuridão: quanto a Wendy precisa causar para surgir uma sombra da Abigail."))
Rule("DRINK_TWIN_MAX", 3, { 1, 2, 3 }, T("Shadows at once", "Sombras ao mesmo tempo"),
    T("Wendy takes no damage while one is alive.", "Enquanto uma estiver viva, a Wendy não leva dano."))
Rule("DRINK_MOON_DAMAGE", 100, { 50, 75, 100, 150, 200 }, T("Moon damage", "Dano da lua"),
    T("Elixir of light: to each enemy around Wendy when the moon falls.", "Elixir da luz: em cada inimigo em volta da Wendy quando a lua cai."))
Rule("DRINK_MOON_TIME_TO_FALL", 15, { 5, 10, 15, 20, 30 }, T("Time for the moon to fall", "Tempo para a lua cair"),
    T("In combat, at most.", "Em combate, no máximo."), "", " s")

Section("TITLE_PASSAGE", T("Passage of the Dead", "Passagem dos Mortos"), WORLD)
Rule("PASSAGE_MAX_GRAVES", 6, { 2, 4, 6, 8 }, T("Awake gravestones", "Lápides despertas"), T("At most, for each Wendy.", "No máximo, para cada Wendy."))
Rule("PASSAGE_COOLDOWN", 15, { 0, 15, 30, 60, 120 }, T("Rest between trips", "Recarga da viagem"),
    T("Until Wendy can travel again.", "Até a Wendy poder viajar de novo."), "", " s", { [0] = T("None", "Nenhuma") })
Rule("PASSAGE_SANITY_MULT", 1, { 0, 0.5, 1, 1.5, 2 }, T("Sanity cost", "Custo de sanidade"),
    T("Normally 15 to 40, by distance. Half at night and free on a full moon.", "O normal é de 15 a 40, conforme a distância. Metade à noite e de graça na lua cheia."), "", "",
    { [0] = T("Free", "De graça"), [0.5] = T("Half", "Metade"), [1] = "Normal", [1.5] = T("1.5 times", "1,5 vez"), [2] = T("Double", "Dobro") })

Rule("FRIEND_MAX", 3, { 0, 1, 2, 3, 4, 6 }, T("Ghosts that follow Wendy", "Fantasmas que seguem a Wendy"),
    T("At most. They come from awake, decorated gravestones and join her for a petal.", "No máximo. Vêm de lápides despertas e decoradas, e seguem a Wendy por uma pétala."), "", "", { [0] = T("None", "Nenhum") })

Section("TITLE_SKILLS", T("Skills", "Habilidades"), WORLD)
Add({
    name = "ALL_SKILLS",
    label = T("Wendy's full skill tree", "Árvore da Wendy completa"),
    hover = T("An insight point for every skill, with the paths of light and shadow open together.", "Um ponto de insight para cada habilidade, e os caminhos de luz e sombra abertos juntos."),
    options = {
        { description = T("Unlocked (default)", "Liberada (padrão)"), data = true },
        { description = T("Game rules", "Regras do jogo"), data = false },
    },
    default = true,
})
