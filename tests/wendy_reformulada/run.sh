#!/usr/bin/env bash
# Runs the mod inside real, headless DST servers. See README.md.
#   bash tests/wendy_reformulada/run.sh [suite[:caves] ...]
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(cd "$HERE/../../test-mods/wendy_reformulada" && pwd)" || exit 2
DEFAULT="/e/SteamLibrary/steamapps/common/Don't Starve Together Dedicated Server"
SERVER="${DST_SERVER:-$DEFAULT}"
WORK="${WR_TEST_DIR:-${TMPDIR:-/tmp}/wr_dst_tests}"
JOBS="${JOBS:-3}"      # servers at the same time
LIMIT="${LIMIT:-150}"  # seconds per server
EXE=dontstarve_dedicated_server_nullrenderer_x64.exe

ALL="passage passage:caves passage_scene passage_scene:caves bond1 bond2 drinks superdrinks1 superdrinks2 elixir_fx slots skilltree config healing experience graves abigail shadows orders map_effects minimap restart"
[ $# -gt 0 ] || set -- $ALL

[ -f "$SERVER/bin64/$EXE" ] || { echo "Dedicated server not found. Set DST_SERVER."; exit 2; }
mkdir -p "$WORK" && WORK="$(cd "$WORK" && pwd)"

# Only folders created here are ever removed from the server.
MADE=()
cleanup() { for d in "${MADE[@]}"; do rm -rf "$d"; done; }
trap cleanup EXIT
trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
install() { # source folder, name
    local to="$SERVER/mods/$2"
    [ -e "$to" ] && { echo "$to already exists. Move it away first."; exit 2; }
    MADE+=("$to"); cp -r "$1" "$to"
}
install "$MOD" wendy_reformulada
for part in abigail shadows orders passage passage_scene restart bond1 bond2 map_effects drinks superdrinks1 superdrinks2 elixir_fx slots skilltree config healing experience graves minimap; do
    rm -rf "$WORK/mod"; mkdir -p "$WORK/mod"; cp "$HERE/modinfo.lua" "$WORK/mod/"
    case $part in
        bond?) sed "1s/.*/local PART = ${part#bond}/" "$HERE/suites/bond.lua" > "$WORK/mod/modmain.lua" ;;
        superdrinks?) sed "1s/.*/local PART = ${part#superdrinks}/" "$HERE/suites/superdrinks.lua" > "$WORK/mod/modmain.lua" ;;
        *) cp "$HERE/suites/$part.lua" "$WORK/mod/modmain.lua" ;;
    esac
    install "$WORK/mod" "wr_test_$part"
done

serve() { # suite, world folder, port
    local suite=$1 root="$WORK/$2" port=$3 log pid i age
    local c="$root/DST/T"; log="$c/Master/server_log.txt"
    mkdir -p "$c/Master"
    printf '[GAMEPLAY]\ngame_mode = survival\nmax_players = 1\npause_when_empty = false\n[NETWORK]\nlan_only_cluster = true\noffline_cluster = true\ncluster_name = T\n[SHARD]\nshard_enabled = false\n' > "$c/cluster.ini"
    # LAN servers only accept ports 10998-11018. Any other becomes 10999, and
    # two servers on the same port never finish starting.
    printf '[NETWORK]\nserver_port = %s\n[SHARD]\nis_master = true\n[STEAM]\nmaster_server_port = %s\nauthentication_port = %s\n' "$port" $((port + 1000)) $((port + 2000)) > "$c/Master/server.ini"
    local options=""
    [ "$suite" = config ] && options=", configuration_options = { FUSION_TIME = 10, FUSION_BURST_DAMAGE = 300, SKILL_POINTS = 5, SKILL_PATHS = 0, BOND_GAIN = 8, DAY_DAMAGE = 30, MAX_ELIXIRS = 1, PASSAGE_COOLDOWN = 0, PASSAGE_SANITY_MULT = 2 }"
    echo "return { wendy_reformulada = { enabled = true$options }, wr_test_$suite = { enabled = true } }" > "$c/Master/modoverrides.lua"
    case $2 in *_caves) echo 'return { override_enabled = true, preset = "DST_CAVE", location = "cave", overrides = { world_size = "small" } }' > "$c/Master/worldgenoverride.lua" ;; esac
    for _ in 1 2; do
        rm -f "$log"
        ( cd "$SERVER/bin64" && exec "./$EXE" -console -persistent_storage_root "$(cygpath -m "$root" 2>/dev/null || echo "$root")" -conf_dir DST -cluster T -shard Master ) </dev/null >/dev/null 2>&1 &
        pid=$!; age=0
        for i in $(seq "$LIMIT"); do
            sleep 1
            kill -0 $pid 2>/dev/null || break
            grep -qE 'WRTEST DONE|LUA ERROR|SCRIPT ERROR|MOD ERROR|Server failed to start' "$log" 2>/dev/null && { sleep 1; break; }
        done
        kill $pid 2>/dev/null; wait $pid 2>/dev/null
        grep -q WRTEST "$log" 2>/dev/null && break
    done
    grep -h 'Server failed to start' -A1 "$log"
    grep 'WRTEST' "$log" | sed 's/.*WRTEST/WRTEST/'
    grep -E 'LUA ERROR|SCRIPT ERROR|MOD ERROR|stack traceback' -A12 "$log"
}

run() { # suite[:caves], port
    local suite=${1%%:*} world="${1/:/_}"
    if [ "$suite" = restart ]; then # the same world, opened twice
        rm -rf "$WORK/$world"; serve restart "$world" "$2"
    fi
    serve "$suite" "$world" "$2"
}

port=11000
for name in "$@"; do
    [ -d "$SERVER/mods/wr_test_${name%%:*}" ] || { echo "Unknown suite: $name"; exit 2; }
    while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 1; done
    run "$name" $port > "$WORK/${name/:/_}.txt" 2>&1 &
    port=$((port + 1)); [ $port -gt 11018 ] && port=10998 # the first ones are long done
done
wait

bad=0
for name in "$@"; do
    out="$WORK/${name/:/_}.txt"; want=1; [ "${name%%:*}" = restart ] && want=2
    pass=$(grep -c 'WRTEST PASS' "$out")
    if grep -qE 'WRTEST FAIL|ERROR' "$out" || [ "$(grep -c 'WRTEST DONE' "$out")" -ne $want ]; then
        bad=1; echo "FAIL $name ($pass passed)"; grep -vE 'WRTEST (PASS|DONE)' "$out" | sed 's/^/     /'
    else
        echo "ok   $name ($pass passed)"
    fi
done
exit $bad
