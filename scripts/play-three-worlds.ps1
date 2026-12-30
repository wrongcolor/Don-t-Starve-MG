<#
.SYNOPSIS
    Opens a cluster to actually play in: forest + Shipwrecked + Hamlet, linked.

.DESCRIPTION
    Unlike test-multiworld.ps1, it never deletes a world: they are created the
    first time and loaded from then on. The cluster lives next to the game's
    saves, in Documents\Klei\DoNotStarveTogether\TresMundos.

    Hamlet ("Above the Clouds") crashes when loaded together with Island
    Adventures, so each world only loads its own. Travel:
      forest <-> Shipwrecked   Seaworthy (Island Adventures)
      either  -> Hamlet        Seaworthy or Skyworthy
      Hamlet  -> either        the portals by the Florid Postern; the blue one goes
                               to Shipwrecked (test-mods\three_worlds)
    Items of a mod are lost on a world without that mod.

    Join through Browse Games -> LAN. To stop, press ENTER in this window. The
    worlds are saved first, also when the window is simply closed.

    Settings of a world (leveldataoverride/worldgenoverride.lua) and its mods
    (modoverrides.lua) are only written when missing, so they can be edited.

.PARAMETER StorageRoot
    Where the cluster is kept. Default: the game's own folder.

.PARAMETER StopAfterSeconds
    For tests: stops by itself this long after the worlds are connected.
#>
param(
    [string]$ClusterName = 'TresMundos',
    [string]$StorageRoot = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Klei'),
    [int]$MaxPlayers = 4,
    [int]$TimeoutSeconds = 600,
    [int]$StopAfterSeconds = 0
)
$ErrorActionPreference = 'Stop'

# EDIT if Steam ever moves.
$Steam = 'E:\SteamLibrary\steamapps'
$ServerRoot = "$Steam\common\Don't Starve Together Dedicated Server"
$ClientMods = "$Steam\common\Don't Starve Together\mods"
$Workshop = "$Steam\workshop\content\322330"
$Exe = "$ServerRoot\bin64\dontstarve_dedicated_server_nullrenderer_x64.exe"
$GateMod = Join-Path (Split-Path -Parent $PSScriptRoot) 'test-mods\three_worlds'

$IA = @('workshop-3435352667', 'workshop-1467214795')   # Island Adventures: Core, Shipwrecked
$Hamlet = @('workshop-3322803908')                      # Above the Clouds
$Everywhere = @('wendy_reformulada', 'three_worlds')
$Worlds = @(
    @{ Name = 'Master';      Id = '1';    Preset = 'SURVIVAL_TOGETHER';            Mods = $IA + $Everywhere },
    @{ Name = 'Shipwrecked'; Id = '4001'; Preset = 'SURVIVAL_SHIPWRECKED_CLASSIC'; Mods = $IA + $Everywhere },
    @{ Name = 'Hamlet';      Id = '6001'; Preset = 'PORKLAND_DEFAULT';             Mods = $Hamlet + $Everywhere }
)

function Write-Step($text) { Write-Host "== $text" -ForegroundColor Cyan }

if (-not (Test-Path $Exe)) { throw "Dedicated server not found at '$Exe'. Edit `$Steam at the top of this script." }
$running = Get-CimInstance Win32_Process -Filter "Name='dontstarve_dedicated_server_nullrenderer_x64.exe'" |
    Where-Object { ($_.CommandLine -replace '"', '') -match "-cluster\s+$ClusterName\b" }
if ($running) { throw "$ClusterName is already open. Stop it first (ENTER in its window)." }

# The server has its own mods folder. It must hold the same versions as the
# game, or nobody can join.
Write-Step 'Updating the mods of the server'
foreach ($mod in ($Worlds | ForEach-Object { $_.Mods } | Sort-Object -Unique)) {
    $source = if ($mod -eq 'three_worlds') { $GateMod }
        elseif ($mod -like 'workshop-*') { Join-Path $Workshop ($mod -replace '^workshop-', '') }
        else { Join-Path $ClientMods $mod }
    if (-not (Test-Path (Join-Path $source 'modinfo.lua'))) { throw "Mod '$mod' not found at '$source'. Subscribe to it on Steam and open the game once." }
    robocopy $source "$ServerRoot\mods\$mod" /MIR /NFL /NDL /NJH /NJS /NP /R:2 /W:1 | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Could not copy '$mod' to the server." }
}

$Cluster = Join-Path $StorageRoot "DoNotStarveTogether\$ClusterName"
function Write-New($path, $lines) {
    if (-not (Test-Path $path)) { Set-Content -Path $path -Value $lines -Encoding ASCII }
}
New-Item -ItemType Directory -Force -Path $Cluster | Out-Null
Write-New "$Cluster\cluster.ini" @(
    '[GAMEPLAY]', 'game_mode = survival', "max_players = $MaxPlayers", 'pvp = false', 'pause_when_empty = true', '',
    '[NETWORK]', 'lan_only_cluster = true', 'offline_cluster = true', 'cluster_password =',
    "cluster_name = $ClusterName", 'cluster_description = Forest, Shipwrecked and Hamlet', '',
    '[MISC]', 'console_enabled = true', '',
    # 10890: clear of 10888, used by worlds hosted from inside the game.
    '[SHARD]', 'shard_enabled = true', 'bind_ip = 127.0.0.1', 'master_ip = 127.0.0.1', 'master_port = 10890', 'cluster_key = tresmundos')
Write-New "$Cluster\adminlist.txt" 'OU_76561198431532652' # same as the other test clusters

for ($i = 0; $i -lt $Worlds.Count; $i++) {
    $w = $Worlds[$i]
    $dir = Join-Path $Cluster $w.Name
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $shard = if ($i -eq 0) { @('is_master = true') } else { @('is_master = false', "name = $($w.Name)", "id = $($w.Id)") }
    # LAN games only accept ports 10998 to 11018.
    Write-New "$dir\server.ini" (@('[NETWORK]', "server_port = $(11010 + $i)", '', '[SHARD]') + $shard + @(
        '', '[ACCOUNT]', 'encode_user_path = true', '', '[STEAM]', "master_server_port = $(27020 + $i)", "authentication_port = $(8770 + $i)"))
    Write-New "$dir\worldgenoverride.lua" "return { override_enabled = true, preset = `"$($w.Preset)`" }"
    Write-New "$dir\modoverrides.lua" (@('return {') + @($w.Mods | ForEach-Object { "  [`"$_`"] = { enabled = true, configuration_options = {} }," }) + '}')
}

$procs = @{}
$stopped = $false
function Stop-Worlds {
    # c_shutdown(true) saves. The others first, so nobody is left without a master.
    foreach ($w in @($Worlds[2], $Worlds[1], $Worlds[0])) {
        $p = $procs[$w.Name]
        if ($p -and -not $p.HasExited) { $p.StandardInput.WriteLine('c_shutdown(true)'); $p.StandardInput.Flush() }
    }
    foreach ($w in $Worlds) {
        $p = $procs[$w.Name]
        if ($p -and -not $p.WaitForExit(60000)) {
            Write-Host "WARNING: $($w.Name) did not close by itself in a minute and was forced to." -ForegroundColor Yellow
            $p.Kill()
        }
    }
}

try {
    foreach ($w in $Worlds) {
        Write-Step "Opening $($w.Name)"
        $log = "$Cluster\$($w.Name)\server_log.txt"
        if (Test-Path $log) { Remove-Item $log } # only the log: it would look like this run's
        $info = New-Object System.Diagnostics.ProcessStartInfo
        $info.FileName = $Exe
        $info.WorkingDirectory = Split-Path $Exe
        $info.Arguments = "-persistent_storage_root `"$($StorageRoot -replace '\\', '/')`" -conf_dir DoNotStarveTogether -cluster $ClusterName -shard $($w.Name) -monitor_parent_process $PID"
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardInput = $true
        $info.RedirectStandardOutput = $true
        $procs[$w.Name] = [System.Diagnostics.Process]::Start($info)
        $procs[$w.Name].BeginOutputReadLine() # thrown away: it is all in server_log.txt
    }

    Write-Step 'Waiting for the worlds (the first time they are created, which takes a few minutes)'
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $problem = 'The worlds took too long to connect'
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        $bad = $null
        foreach ($w in $Worlds) {
            $log = "$Cluster\$($w.Name)\server_log.txt"
            if ($procs[$w.Name].HasExited) { $bad = "$($w.Name) closed by itself" }
            elseif ((Test-Path $log) -and (Select-String -Path $log -Pattern 'LUA ERROR|MOD ERROR' -Quiet)) { $bad = "$($w.Name) has a mod error" }
            if ($bad) { break }
        }
        if ($bad) { $problem = $bad; break }
        $master = "$Cluster\Master\server_log.txt"
        if ((Test-Path $master) -and -not ($Worlds | Select-Object -Skip 1 | Where-Object {
            -not (Select-String -Path $master -Pattern "($($_.Name)) is now connected" -SimpleMatch -Quiet) })) { $problem = $null; break }
    }
    if ($problem) { throw "$problem. See server_log.txt inside '$Cluster'." }

    # test-mods\three_worlds\modmain.lua gives every world the same shared packet.
    Start-Sleep -Seconds 3
    if ($Worlds | Where-Object { Select-String -Path "$Cluster\$($_.Name)\server_log.txt" -Pattern 'Error deserializing lua state for entity shard_network' -SimpleMatch -Quiet }) {
        Write-Host 'WARNING: the worlds do not understand each other (clock, votes, saving). One of the mods was probably updated, and the lists in test-mods\three_worlds\modmain.lua need the same change.' -ForegroundColor Yellow
    }

    Write-Host "`nREADY. In the game: Browse Games -> LAN -> $ClusterName" -ForegroundColor Green
    if ($StopAfterSeconds -gt 0) { Start-Sleep -Seconds $StopAfterSeconds }
    else { Read-Host 'Press ENTER here to save and close the worlds' | Out-Null }
}
finally {
    Write-Step 'Saving and closing the worlds'
    Stop-Worlds
    # The mod's own tests need this folder free (tests\wendy_reformulada\run.sh).
    Remove-Item -Recurse -Force "$ServerRoot\mods\wendy_reformulada" -ErrorAction SilentlyContinue
    Write-Host 'Closed.'
}
