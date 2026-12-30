name = "Tres Mundos - Portal de Volta"
description = "Portals next to where players arrive in Hamlet, back to the forest and to Shipwrecked. Used by scripts/play-three-worlds.ps1."
author = "wrongcolor"
version = "1.1.0"
api_version = 10
dst_compatible = true
-- The portal is a prefab of the base game, so the players need nothing.
all_clients_require_mod = false
client_only_mod = false
server_only_mod = true
-- Before "Above the Clouds" (-1): see "its own calendar" in modmain.lua.
priority = 1
server_filter_tags = {}
