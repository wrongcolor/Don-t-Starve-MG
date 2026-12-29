name = "Wendy Reformulada"
local pt = locale == "pt" or locale == "br"
local function T(en, br) return pt and br or en end

description = T(
    "Wendy fights side by side with Abigail: elixirs with a role on each sister, quick summoning, a gentler loss when Abigail dies, travel between gravestones and a Bond bar that, once full, fuses the two sisters.",
    "A Wendy luta junto com a Abigail: elixires com funções próprias, invocação rápida, perda menor quando a Abigail morre, viagem entre lápides e uma barra de Vínculo que, cheia, funde as duas irmãs.")
author = "wrongcolor"
version = "0.16.0"

api_version = 10

dont_starve_compatible = false
dst_compatible = true
reign_of_giants_compatible = false
shipwrecked_compatible = false
hamlet_compatible = false

all_clients_require_mod = true
client_only_mod = false

icon_atlas = "modicon.xml"
icon = "modicon.tex"

server_filter_tags = { "wendy", "abigail" }

forumthread = ""
priority = 0

-- The configuration screen. There is no ipairs here. World rules are named after
-- the number they replace in main/numbers.lua, and the defaults must match it
-- (the "config" test suite checks both).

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
Key("KEY_FUSION", "KEY_R", T("Fusion", "Fusão"),
    T("With the bond full, Abigail goes into you. Press again to let her out early.", "Com o Vínculo cheio, a Abigail entra em você. Aperte de novo para soltá-la antes."))

local WORLD = T("These rules belong to the world: change them in the world's own Mods tab.", "Estas regras são do mundo: mude na aba Mods do próprio mundo.")
Section("TITLE_BOND", T("Bond", "Vínculo"), WORLD)
Rule("BOND_GAIN", 4, { 2, 3, 4, 6, 8 }, T("Bond per shared hit", "Vínculo por golpe em dupla"),
    T("Gained when Abigail hits what Wendy has just hit. The bar holds 100.", "Ganho quando a Abigail acerta quem a Wendy acabou de acertar. A barra vai até 100."), "+")
Rule("FUSION_TIME", 15, { 10, 15, 20, 30 }, T("Fusion time", "Duração da Fusão"),
    T("How long a full bar lasts.", "Quanto dura uma barra cheia."), "", " s")
Rule("FUSION_BURST_DAMAGE", 150, { 50, 100, 150, 200, 300 }, T("Fusion burst damage", "Dano da explosão da Fusão"),
    T("To each enemy around, when Abigail comes out.", "Em cada inimigo em volta, quando a Abigail sai."))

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
    T("Normally 4 to 10, by distance. Half at night and free on a full moon.", "O normal é de 4 a 10, conforme a distância. Metade à noite e de graça na lua cheia."), "", "",
    { [0] = T("Free", "De graça"), [0.5] = T("Half", "Metade"), [1] = "Normal", [1.5] = T("1.5 times", "1,5 vez"), [2] = T("Double", "Dobro") })

Rule("FRIEND_MAX", 3, { 0, 1, 2, 3, 4, 6 }, T("Ghosts that follow Wendy", "Fantasmas que seguem a Wendy"),
    T("At most. They come from awake, decorated gravestones and join her for a petal.", "No máximo. Vêm de lápides despertas e decoradas, e seguem a Wendy por uma pétala."), "", "", { [0] = T("None", "Nenhum") })

Section("TITLE_SKILLS", T("Skills", "Habilidades"), WORLD)
Rule("SKILL_POINTS", 99, { 0, 5, 10, 99 }, T("Wendy's insight points", "Pontos de insight da Wendy"),
    T("Extra points come on top of the ones she earns, which stop at 15.", "Os pontos extras se somam aos que ela ganha jogando, que vão até 15."), "+", "",
    { [0] = T("Game rules", "Regras do jogo"), [99] = T("All skills", "Todas") })
Rule("SKILL_PATHS", 1, { 0, 1 }, T("Paths of light and shadow", "Caminhos de luz e sombra"),
    T("Open: both together, with no boss to beat first.", "Abertos: os dois juntos, sem precisar vencer chefes."), "", "",
    { [0] = T("Game rules", "Regras do jogo"), [1] = T("Open", "Abertos") })
