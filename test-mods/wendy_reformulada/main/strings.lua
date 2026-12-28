local STRINGS = GLOBAL.STRINGS

local DESCRIPTIONS = {
    en = {
        GHOSTLYELIXIR_ATTACK = "Abigail hits her hardest at any hour.",
        GHOSTLYELIXIR_RETALIATION = "Her shield stores the blows, then bursts.",
        GHOSTLYELIXIR_SHIELD = "A longer shield that draws enemies to her.",
        GHOSTLYELIXIR_SPEED = "Faster, with a trail that slows enemies.",
        GHOSTLYELIXIR_SLOWREGEN = "Her strikes tear out souls that heal you both.",
        GHOSTLYELIXIR_FASTREGEN = "Three flowers that heal and cheat death.",
        GHOSTLYELIXIR_REVIVE = "She grows with every fight, until she howls.",
        GHOSTLYELIXIR_SHADOW = "Whoever dies cursed passes it on.",
        GHOSTLYELIXIR_LUNAR = "Every few strikes burst with moonlight.",
    },
    pt = {
        GHOSTLYELIXIR_ATTACK = "Abigail bate com tudo a qualquer hora.",
        GHOSTLYELIXIR_RETALIATION = "O escudo guarda os golpes e explode.",
        GHOSTLYELIXIR_SHIELD = "Escudo mais longo, que atrai os inimigos.",
        GHOSTLYELIXIR_SPEED = "Mais rápida, com rastro que atrasa inimigos.",
        GHOSTLYELIXIR_SLOWREGEN = "Os golpes dela arrancam almas que curam.",
        GHOSTLYELIXIR_FASTREGEN = "Três flores que curam e enganam a morte.",
        GHOSTLYELIXIR_REVIVE = "Ela cresce lutando, até soltar um grito.",
        GHOSTLYELIXIR_SHADOW = "Quem morre amaldiçoado passa adiante.",
        GHOSTLYELIXIR_LUNAR = "A cada poucos golpes, explode em luar.",
    },
}

local locale = GLOBAL.LOC.GetLocaleCode()
for name, text in pairs(DESCRIPTIONS[locale] or DESCRIPTIONS.en) do
    STRINGS.RECIPE_DESC[name] = text
end

-- What Wendy says when she examines one: what it does if she drinks it.
local DRINKS = {
    en = {
        GHOSTLYELIXIR_ATTACK = "If I drink it, I'll see in the dark and strike harder beside her.",
        GHOSTLYELIXIR_RETALIATION = "If I drink it, small spirits will hunt whoever hurts me or comes too close.",
        GHOSTLYELIXIR_SHIELD = "If I drink it, the pain only comes later. Unless I kill it first.",
        GHOSTLYELIXIR_SPEED = "If I drink it, my feet get lighter on any ground, even under a heavy burden. Trees and rocks will yield sooner.",
        GHOSTLYELIXIR_SLOWREGEN = "If I drink it, I'll harvest their souls to close our wounds.",
        GHOSTLYELIXIR_FASTREGEN = "If I drink it, three flowers will bloom for us. Death can have them instead.",
        GHOSTLYELIXIR_REVIVE = "If I drink it, I'll feel closer to Abigail.",
        GHOSTLYELIXIR_SHADOW = "If I drink it, Abigail's shadows will fight by my side.",
        GHOSTLYELIXIR_LUNAR = "If I drink it, I'll have a moon of my own. Until it falls.",
    },
    pt = {
        GHOSTLYELIXIR_ATTACK = "Se eu beber, enxergo no escuro e bato mais forte ao lado dela.",
        GHOSTLYELIXIR_RETALIATION = "Se eu beber, espíritos vão caçar quem me ferir ou chegar perto demais.",
        GHOSTLYELIXIR_SHIELD = "Se eu beber, a dor só chega depois. A não ser que eu mate primeiro.",
        GHOSTLYELIXIR_SPEED = "Se eu beber, meus passos ficam leves em qualquer chão, até carregando peso. E árvores e pedras cedem mais rápido.",
        GHOSTLYELIXIR_SLOWREGEN = "Se eu beber, vou colher almas para fechar nossas feridas.",
        GHOSTLYELIXIR_FASTREGEN = "Se eu beber, três flores se abrirão por nós. A morte que fique com elas.",
        GHOSTLYELIXIR_REVIVE = "Se eu beber, me sinto mais perto da Abigail.",
        GHOSTLYELIXIR_SHADOW = "Se eu beber, as sombras da Abigail lutam ao meu lado.",
        GHOSTLYELIXIR_LUNAR = "Se eu beber, terei uma lua só minha. Até ela cair.",
    },
}

for name, text in pairs(DRINKS[locale] or DRINKS.en) do
    STRINGS.CHARACTERS.WENDY.DESCRIBE[name] = text
end

local GHOSTS = {
    en = {
        ACTION = "Offer a Petal",
        NAME = "Ghostly Friend",
        REASONS = {
            NOTBLESSED = "Its grave is still asleep. I must awaken it first.",
            FULL = "Enough of the dead already walk with me.",
        },
    },
    pt = {
        ACTION = "Oferecer pétala",
        NAME = "Fantasma Amigo",
        REASONS = {
            NOTBLESSED = "A lápide dele ainda dorme. Preciso despertá-la primeiro.",
            FULL = "Já há mortos demais andando comigo.",
        },
    },
}

STRINGS.WR_GHOSTS = GHOSTS[locale] or GHOSTS.en
STRINGS.NAMES.WR_GHOSTFRIEND = STRINGS.WR_GHOSTS.NAME

STRINGS.NAMES.WR_TWIN = locale == "pt" and "Sombra da Abigail" or "Abigail's Shadow"

local PASSAGE = {
    en = {
        ACTION_WAKE = "Awaken",
        ACTION_TRAVEL = "Travel",
        TITLE = "Passage of the Dead",
        CHOOSE = "Where to?  Each trip costs 1 Mourning Glory.",
        COST = "sanity: {cost}",
        COST_NIGHT = "sanity: {cost}, half price at night",
        COST_FULLMOON = "free on a full moon",
        COOLDOWN_TIME = "The passage needs to rest: {time} s.",
        EMPTY = "No other gravestone is awake.",
        SLEEP = "Put this one to sleep",
        LIST = "Show as a list",
        CANCEL = "Cancel",
        INVITE = "{name} wants to take you along. It costs {cost} sanity.",
        ACCEPT = "Go",
        DECLINE = "Stay",
        REASONS = {
            NOTYOURS = "This grave does not answer to me.",
            FULL = "Too many graves are awake. One must sleep first.",
            DEAD = "I can't do that now.",
            RIDING = "I have to dismount first.",
            HEAVY = "I'm carrying too much weight.",
            COMBAT = "Not while I'm being hurt.",
            COOLDOWN = "The passage needs to rest.",
            NOFLOWER = "I need a Mourning Glory.",
            NOSANITY = "My mind wouldn't endure the trip.",
            TOOFAR = "I'm too far from the grave.",
            DESTROYED = "The other side is gone.",
            WAITING = "Who is coming with us?",
        },
    },
    pt = {
        ACTION_WAKE = "Despertar",
        ACTION_TRAVEL = "Viajar",
        TITLE = "Passagem dos Mortos",
        CHOOSE = "Para onde?  Cada viagem custa 1 Mourning Glory.",
        COST = "sanidade: {cost}",
        COST_NIGHT = "sanidade: {cost}, metade por ser noite",
        COST_FULLMOON = "de graça na lua cheia",
        COOLDOWN_TIME = "A passagem precisa descansar: {time} s.",
        EMPTY = "Nenhuma outra lápide está desperta.",
        SLEEP = "Adormecer esta",
        LIST = "Ver em lista",
        CANCEL = "Cancelar",
        INVITE = "{name} quer levar você junto. Custa {cost} de sanidade.",
        ACCEPT = "Ir",
        DECLINE = "Ficar",
        REASONS = {
            NOTYOURS = "Esta lápide não responde a mim.",
            FULL = "Há lápides demais despertas. Uma precisa dormir.",
            DEAD = "Não posso fazer isso agora.",
            RIDING = "Preciso desmontar primeiro.",
            HEAVY = "Estou carregando peso demais.",
            COMBAT = "Não enquanto estão me ferindo.",
            COOLDOWN = "A passagem precisa descansar.",
            NOFLOWER = "Preciso de uma Mourning Glory.",
            NOSANITY = "Minha mente não aguentaria a viagem.",
            TOOFAR = "Estou longe demais da lápide.",
            DESTROYED = "O outro lado se foi.",
            WAITING = "Quem vem com a gente?",
        },
    },
}

STRINGS.WR_PASSAGE = PASSAGE[locale] or PASSAGE.en

local BOND = {
    en = {
        REASONS = {
            NOABIGAIL = "I need Abigail by my side.",
            NOBOND = "Our bond isn't strong enough yet.",
            NOTARGET = "There is nothing for us to strike.",
            NOGROUND = "There is no ground beneath her.",
            BUSY = "Not now.",
            ALREADY = "We already share this pain.",
            MOURNING = "We share this pain, Abigail.",
        },
    },
    pt = {
        REASONS = {
            NOABIGAIL = "Preciso da Abigail ao meu lado.",
            NOBOND = "Nosso vínculo ainda está fraco.",
            NOTARGET = "Não há nada para golpearmos.",
            NOGROUND = "Não há chão embaixo dela.",
            BUSY = "Agora não.",
            ALREADY = "Já dividimos esta dor.",
            MOURNING = "Dividimos esta dor, Abigail.",
        },
    },
}

STRINGS.WR_BOND = BOND[locale] or BOND.en

-- Characters with their own speech table never fall back to GENERIC here.
for _, character in ipairs({ "GENERIC", "WENDY" }) do
    local ACTIONFAIL = STRINGS.CHARACTERS[character].ACTIONFAIL
    ACTIONFAIL.WR_WAKE_GRAVE = STRINGS.WR_PASSAGE.REASONS
    ACTIONFAIL.WR_TRAVEL = STRINGS.WR_PASSAGE.REASONS
    ACTIONFAIL.WR_BEFRIEND = STRINGS.WR_GHOSTS.REASONS
end
