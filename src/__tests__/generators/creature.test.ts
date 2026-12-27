import { describe, it, expect } from 'vitest'
import { parse } from 'luaparse'
import { generateCreatureFiles, generateCreaturePrefab } from '../../generators/creature'
import { generateStategraph } from '../../generators/stategraph'
import { sampleProject } from '../fixtures'
import type { CreatureDef } from '../../types/modProject'

describe('generateCreatureFiles', () => {
  const [creature, spiderMob, hound] = sampleProject.creatures

  it('produces prefab, stategraph and brain files with matching require paths', () => {
    const files = generateCreatureFiles(creature)
    expect(Object.keys(files).sort()).toEqual(
      ['scripts/prefabs/testmob.lua', 'scripts/stategraphs/SGtestmob.lua', 'scripts/brains/testmobbrain.lua'].sort(),
    )
    const prefab = files['scripts/prefabs/testmob.lua']
    expect(prefab).toContain('inst:SetStateGraph("SGtestmob")')
    expect(prefab).toContain('inst:SetBrain(require("brains/testmobbrain"))')
  })

  it('checks TheWorld.ismastersim before adding server components', () => {
    const code = generateCreaturePrefab(creature)
    const ismastersimIdx = code.indexOf('if not TheWorld.ismastersim then')
    const healthIdx = code.indexOf('inst:AddComponent("health")')
    expect(ismastersimIdx).toBeGreaterThan(-1)
    expect(healthIdx).toBeGreaterThan(ismastersimIdx)
  })

  it('tags hostile creatures as monster+hostile', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).toContain('inst:AddTag("monster")')
    expect(code).toContain('inst:AddTag("hostile")')
  })

  it('adds chanced loot drops', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).toContain('inst.components.lootdropper:AddChancedLoot("monstermeat", 1)')
  })

  it('escapes quotes in loot prefabs and tags so they cannot break out of the Lua string', () => {
    const malicious = {
      ...creature,
      tags: ['a" ) end -- '],
      loot: [{ prefab: 'x") end --', chance: 1 }],
    }
    const code = generateCreaturePrefab(malicious)
    expect(code).toContain('inst:AddTag("a\\" ) end -- ")')
    expect(code).toContain('inst.components.lootdropper:AddChancedLoot("x\\") end --", 1)')
    expect(code).not.toContain('inst:AddTag("a" ) end -- ")')
  })

  it('builds a custom build named after the creature id when animation is explicitly custom', () => {
    const customBuildCreature: CreatureDef = { ...creature, animation: { source: 'custom' } }
    const code = generateCreaturePrefab(customBuildCreature)
    expect(code).toContain('Asset("ANIM", "anim/testmob.zip")')
    expect(code).toContain('inst.AnimState:SetBank("testmob")')
    expect(code).toContain('inst.AnimState:SetBuild("testmob")')
    expect(code).toContain('inst.AnimState:PlayAnimation("idle")')
  })

  it('defaults to the vanilla pigman build (no Asset needed) when no animation is chosen at all', () => {
    const noAnimation: CreatureDef = { ...creature, animation: undefined }
    const code = generateCreaturePrefab(noAnimation)
    expect(code).not.toContain('Asset("ANIM"')
    expect(code).toContain('inst.AnimState:SetBank("pigman")')
    expect(code).toContain('inst.AnimState:SetBuild("pigman")')
  })

  it('reuses a vanilla build without declaring an ANIM asset when animation.source is vanilla', () => {
    const code = generateCreaturePrefab(spiderMob)
    expect(code).not.toContain('Asset("ANIM"')
    expect(code).toContain('inst.AnimState:SetBank("spider")')
    expect(code).toContain('inst.AnimState:SetBuild("spider")')
  })

  it('reuses an Island Adventures - Shipwrecked build without declaring an ANIM asset, and labels it correctly in a comment', () => {
    const withIslandAdventures: CreatureDef = {
      ...spiderMob,
      animation: {
        source: 'islandAdventuresShipwrecked',
        build: 'wildbore_build',
        clips: { idle: 'idle_loop', walk: 'walk_loop', atk: 'atk', hit: 'hit', death: 'death' },
      },
    }
    const code = generateCreaturePrefab(withIslandAdventures)
    expect(code).not.toContain('Asset("ANIM"')
    expect(code).toContain('inst.AnimState:SetBank("wildbore_build")')
    expect(code).toContain('inst.AnimState:SetBuild("wildbore_build")')
    expect(code).toContain('Build "wildbore_build" reaproveitado do mod "Island Adventures - Shipwrecked"')
  })

  it('uses a separate bank (animation skeleton) from the build (visual skin) when bank is set', () => {
    const withSeparateBank: CreatureDef = {
      ...spiderMob,
      animation: {
        source: 'islandAdventuresShipwrecked',
        build: 'wildbore_build',
        bank: 'pigman',
        clips: { idle: 'idle', walk: 'walk', atk: 'atk', hit: 'hit', death: 'death' },
      },
    }
    const code = generateCreaturePrefab(withSeparateBank)
    expect(code).toContain('inst.AnimState:SetBank("pigman")')
    expect(code).toContain('inst.AnimState:SetBuild("wildbore_build")')
  })

  it('threads the same vanilla clip names into the generated stategraph', () => {
    const withCustomClips = {
      ...spiderMob,
      animation: {
        source: 'vanilla' as const,
        build: 'spider',
        clips: { idle: 'idle', walk: 'walk', atk: 'atk_pre', hit: 'hit', death: 'death' },
      },
    }
    const sg = generateStategraph(withCustomClips)
    expect(sg).toContain('inst.AnimState:PlayAnimation("atk_pre")')
    expect(sg).not.toContain('inst.AnimState:PlayAnimation("atk")')
  })

  it('escapes quotes in custom animation clip names', () => {
    const malicious = {
      ...spiderMob,
      animation: {
        source: 'vanilla' as const,
        build: 'spider',
        clips: { idle: 'idle" ) end -- ', walk: 'walk', atk: 'atk', hit: 'hit', death: 'death' },
      },
    }
    const code = generateCreaturePrefab(malicious)
    expect(code).toContain('inst.AnimState:PlayAnimation("idle\\" ) end -- ")')
  })

  it('defaults attack range to 2 unless attackRange is set', () => {
    expect(generateCreaturePrefab(creature)).toContain('inst.components.combat:SetRange(2)')

    const code = generateCreaturePrefab(hound)
    expect(code).toContain('inst.components.combat:SetRange(TUNING.TESTHOUND_ATTACK_RANGE)')
    expect(code).not.toContain('SetRange(2)')
  })

  it('wires a sanity aura when sanityAura is set', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('sanityaura')

    const code = generateCreaturePrefab(hound)
    expect(code).toContain('inst:AddComponent("sanityaura")')
    expect(code).toContain('inst.components.sanityaura.aura = TUNING.TESTHOUND_SANITYAURA')
  })

  it('wires flammable/freezable susceptibility when set', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('MakeMediumBurnableCharacter')

    const code = generateCreaturePrefab(hound)
    expect(code).toContain('MakeMediumBurnableCharacter(inst, "body")')
    expect(code).toContain('MakeMediumFreezableCharacter(inst, "body")')
  })

  it('wires the cookable component when set', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('cookable')

    const code = generateCreaturePrefab(hound)
    expect(code).toContain('inst:AddComponent("cookable")')
    expect(code).toContain('inst.components.cookable.product = "cookedsmallmeat"')
  })

  it('wires herdmember + generates a second herd manager prefab when herd is set (patterns.md#27)', () => {
    const herdCreature: CreatureDef = {
      ...creature,
      herd: { maxSize: 8, gatherRange: 40, spawnIntervalDays: { min: 4, max: 6 } },
    }
    expect(generateCreatureFiles(creature)['scripts/prefabs/testmobherd.lua']).toBeUndefined()

    const files = generateCreatureFiles(herdCreature)
    expect(Object.keys(files).sort()).toEqual(
      [
        'scripts/prefabs/testmob.lua',
        'scripts/prefabs/testmobherd.lua',
        'scripts/stategraphs/SGtestmob.lua',
        'scripts/brains/testmobbrain.lua',
      ].sort(),
    )

    const mainCode = files['scripts/prefabs/testmob.lua']
    expect(mainCode).toContain('inst:AddComponent("herdmember")')
    expect(mainCode).toContain('inst.components.herdmember:SetHerdPrefab("testmobherd")')
    expect(mainCode).toContain('inst:AddTag("testmob")')

    const herdCode = files['scripts/prefabs/testmobherd.lua']
    expect(herdCode).toContain('inst:AddComponent("herd")')
    expect(herdCode).toContain('inst.components.herd:SetMemberTag("testmob")')
    expect(herdCode).toContain('inst.components.herd:SetMaxSize(TUNING.TESTMOBHERD_MAX_SIZE)')
    expect(herdCode).toContain('inst.components.herd:SetOnEmptyFn(inst.Remove)')
    expect(herdCode).toContain('inst:AddComponent("periodicspawner")')
    expect(herdCode).toContain('inst.components.periodicspawner:SetPrefab("testmob")')
    expect(herdCode).not.toContain('AddNetwork')
    expect(herdCode).not.toContain('ismastersim')

    expect(() => parse(herdCode, { luaVersion: '5.1' })).not.toThrow()
  })

  it('wires the hauntable component when "haunted" is a panic cause (patterns.md#46-51)', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('hauntable')

    const hauntableCreature: CreatureDef = { ...creature, panicCauses: ['haunted'] }
    expect(generateCreaturePrefab(hauntableCreature)).toContain('inst:AddComponent("hauntable")')
  })

  it('wires worker/inventory components for a companion creature\'s chopTrees/collectItems tasks', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('worker')
    expect(generateCreaturePrefab(creature)).not.toContain('inventory')

    const chopper: CreatureDef = { ...creature, companion: { followDistance: 5, tasks: ['chopTrees'] } }
    const chopCode = generateCreaturePrefab(chopper)
    expect(chopCode).toContain('inst:AddComponent("worker")')
    expect(chopCode).toContain('inst.components.worker:SetAction(ACTIONS.CHOP, 1)')
    expect(chopCode).not.toContain('inst:AddComponent("inventory")')

    const collector: CreatureDef = { ...creature, companion: { followDistance: 5, tasks: ['collectItems'] } }
    const collectCode = generateCreaturePrefab(collector)
    expect(collectCode).toContain('inst:AddComponent("inventory")')
    expect(collectCode).not.toContain('inst:AddComponent("worker")')
  })

  it('wires worker/inventory components for a resident worker\'s chopTrees/mineRocks/harvestFarm jobs', () => {
    const miner: CreatureDef = { ...creature, work: { tasks: ['mineRocks'] } }
    const minerCode = generateCreaturePrefab(miner)
    expect(minerCode).toContain('inst:AddComponent("worker")')
    expect(minerCode).toContain('inst.components.worker:SetAction(ACTIONS.MINE, 1)')
    expect(minerCode).toContain('inst:AddComponent("inventory")')

    const farmer: CreatureDef = { ...creature, work: { tasks: ['harvestFarm'] } }
    const farmerCode = generateCreaturePrefab(farmer)
    expect(farmerCode).toContain('inst:AddComponent("inventory")')
    expect(farmerCode).not.toContain('inst:AddComponent("worker")')

    const lumberjack: CreatureDef = { ...creature, work: { tasks: ['chopTrees'] } }
    const lumberjackCode = generateCreaturePrefab(lumberjack)
    expect(lumberjackCode).toContain('inst.components.worker:SetAction(ACTIONS.CHOP, 1)')
    expect(lumberjackCode).toContain('inst:AddComponent("inventory")')
  })

  it('wires a periodic TryDepositAtHome task that hands off inventory items to the home structure\'s container, for any resident worker', () => {
    const lumberjack: CreatureDef = { ...creature, work: { tasks: ['chopTrees'] } }
    const code = generateCreaturePrefab(lumberjack)
    expect(code).toContain('local function TryDepositAtHome(inst)')
    expect(code).toContain('local home = inst.components.homeseeker ~= nil and inst.components.homeseeker.home or nil')
    expect(code).toContain('home.components.container:GiveItem(removed)')
    expect(code).toContain('inst:DoPeriodicTask(3, TryDepositAtHome)')
  })

  it('does not wire TryDepositAtHome for a companion (only resident workers have a home to deposit at)', () => {
    const chopper: CreatureDef = { ...creature, companion: { followDistance: 5, tasks: ['chopTrees'] } }
    expect(generateCreaturePrefab(chopper)).not.toContain('TryDepositAtHome')
  })

  it('wires a follower component and a periodic leader-assignment task when companion.defendLeader is set', () => {
    const guard: CreatureDef = {
      ...creature,
      behavior: 'neutral',
      companion: { followDistance: 5, tasks: [], defendLeader: true },
    }
    const code = generateCreaturePrefab(guard)
    expect(code).toContain('local function TryDefendLeader(inst)')
    expect(code).toContain('local leader = FindClosestPlayerToInst(inst, 30, true)')
    expect(code).toContain('inst.components.follower:SetLeader(leader)')
    expect(code).toContain('inst:AddComponent("follower")')
    expect(code).toContain('inst:DoPeriodicTask(2, TryDefendLeader)')
  })

  it('sets the creature invincible via the real health component flag when invincible is set', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('SetInvincible')

    const orb: CreatureDef = { ...creature, invincible: true }
    const code = generateCreaturePrefab(orb)
    expect(code).toContain('inst.components.health:SetInvincible(true)')
    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('wires a heater component when heatAura is set', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('heater')

    const warm: CreatureDef = { ...creature, heatAura: 40 }
    const code = generateCreaturePrefab(warm)
    expect(code).toContain('inst:AddComponent("heater")')
    expect(code).toContain('inst.components.heater.heat = TUNING.TESTMOB_HEATAURA')
  })

  it('wires a follower component and its own OrbitLeader periodic task when companion.orbit is set, even without defendLeader', () => {
    const orbiter: CreatureDef = {
      ...creature,
      behavior: 'neutral',
      companion: { followDistance: 5, tasks: [], orbit: { radius: 3, degreesPerSecond: 45 } },
    }
    const code = generateCreaturePrefab(orbiter)
    expect(code).toContain('inst:AddComponent("follower")')
    expect(code).toContain('inst:DoPeriodicTask(2, TryDefendLeader)')
    expect(code).toContain('local function OrbitLeader(inst)')
    expect(code).toContain('if inst.components.combat ~= nil and inst.components.combat:HasTarget() then')
    expect(code).toContain('local orbitx = x + 3 * math.cos(inst._orbitangle)')
    expect(code).toContain('local orbitz = z + 3 * math.sin(inst._orbitangle)')
    expect(code).toContain('inst.Transform:SetPosition(orbitx, 0, orbitz)')
    expect(code).toContain('inst:DoPeriodicTask(0.1, OrbitLeader)')
    expect(code).not.toContain('ORBIT_CONTACT_TAGS')
    expect(code).not.toContain('OnOrbitPhaseChanged')
    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('deals contact damage to nearby hostiles while orbiting, varying by time of day via a real "phasechanged" listener', () => {
    const orbiter: CreatureDef = {
      ...creature,
      behavior: 'neutral',
      companion: {
        followDistance: 5,
        tasks: [],
        orbit: { radius: 3, degreesPerSecond: 45, contactDamage: { day: 25, dusk: 15, night: 10 } },
      },
    }
    const code = generateCreaturePrefab(orbiter)
    expect(code).toContain('local ORBIT_CONTACT_TAGS = { "hostile" }')
    expect(code).toContain('if inst.components.combat ~= nil and not inst.components.combat:InCooldown() then')
    expect(code).toContain('local victims = TheSim:FindEntities(orbitx, 0, orbitz, 1.5, ORBIT_CONTACT_TAGS)')
    expect(code).toContain('inst.components.combat:StartAttack()')
    expect(code).toContain('inst.components.combat:DoAttack(victim)')
    expect(code).toContain('local function OnOrbitPhaseChanged(inst, phase)')
    expect(code).toContain('inst.components.combat:SetDefaultDamage(25)')
    expect(code).toContain('inst.components.combat:SetDefaultDamage(15)')
    expect(code).toContain('inst.components.combat:SetDefaultDamage(10)')
    expect(code).toContain('inst:ListenForEvent("phasechanged", function(src, phase) OnOrbitPhaseChanged(inst, phase) end, TheWorld)')
    expect(code).toContain('OnOrbitPhaseChanged(inst, TheWorld.state.phase)')
    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  // Confirmed against Original/stategraphs/stategraphs/SGantlion_angry.lua's
  // SpawnSpikes/SpawnBlocks — reuses the real sandspike_*/sandblock hazard
  // prefabs, fired periodically (not frame-perfect stategraph timing like the
  // real Antlion) while the creature has a combat target.
  it('wires a periodic ground attack (sandspike/sandblock) while the creature has a combat target', () => {
    const spiky: CreatureDef = { ...creature, groundAttack: { spikeCount: 5, wallCount: 2, radius: 6, cooldownSeconds: 20 } }
    const code = generateCreaturePrefab(spiky)
    expect(code).toContain('local function dogroundattack(pos)')
    expect(code).toContain('for i = 1, TUNING.TESTMOB_SPIKE_COUNT do')
    expect(code).toContain('SpawnPrefab("sandspike_" .. SPIKE_SIZES[math.random(#SPIKE_SIZES)]).Transform:SetPosition(pos.x + offset.x, 0, pos.z + offset.z)')
    expect(code).toContain('for i = 1, TUNING.TESTMOB_WALL_COUNT do')
    expect(code).toContain('SpawnPrefab("sandblock").Transform:SetPosition(pos.x + offset.x, 0, pos.z + offset.z)')
    expect(code).toContain('local function TryGroundAttack(inst)')
    expect(code).toContain('if inst.components.combat:HasTarget() then')
    expect(code).toContain('dogroundattack(Vector3(x, y, z))')
    expect(code).toContain('inst:DoPeriodicTask(TUNING.TESTMOB_GROUNDATTACK_COOLDOWN, TryGroundAttack)')

    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('omits the wall loop entirely when wallCount is 0', () => {
    const spikesOnly: CreatureDef = { ...creature, groundAttack: { spikeCount: 5, wallCount: 0, radius: 6, cooldownSeconds: 20 } }
    const code = generateCreaturePrefab(spikesOnly)
    expect(code).not.toContain('sandblock')
    expect(code).not.toContain('WALL_COUNT')
  })

  it('does not wire a ground attack when it is not set', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).not.toContain('dogroundattack')
    expect(code).not.toContain('TryGroundAttack')
  })

  // Confirmed against Original/prefabs/prefabs/primemate.lua's OnAttacked (the
  // pirate monkey crew): getting hit calls combat:SuggestTarget(attacker) on
  // nearby creatures sharing this prefab's own id as a tag.
  it('wires a squad alert that pulls in nearby idle allies when this creature is attacked', () => {
    const alerter: CreatureDef = { ...creature, squadAlert: { range: 30 } }
    const code = generateCreaturePrefab(alerter)
    expect(code).toContain('local SQUAD_ALERT_TAGS = { "testmob" }')
    expect(code).toContain('local function OnAttacked(inst, data)')
    expect(code).toContain('inst.components.combat:SetTarget(data.attacker)')
    expect(code).toContain('local allies = TheSim:FindEntities(x, y, z, TUNING.TESTMOB_SQUADALERT_RANGE, SQUAD_ALERT_TAGS)')
    expect(code).toContain('ally.components.combat:SuggestTarget(data.attacker)')
    expect(code).toContain('inst:ListenForEvent("attacked", OnAttacked)')
    expect(code).toContain('inst:AddTag("testmob")')

    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('does not wire a squad alert when it is not set', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).not.toContain('SQUAD_ALERT_TAGS')
    expect(code).not.toContain('OnAttacked')
  })

  // Confirmed in Original/prefabs/prefabs/eyeturret.lua (docs/dst-knowledge/
  // patterns.md#70): a stationary attacker periodically scans a radius
  // around its own fixed position and fights whatever's "hostile"-tagged in
  // it — reusing the exact same proximity-scan + direct StartAttack/DoAttack
  // technique the orbit contact damage above already uses.
  it('wires a sentry that periodically scans and attacks nearby hostile creatures without moving', () => {
    const sentryCreature: CreatureDef = { ...creature, behavior: 'neutral', sentry: { radius: 6 } }
    const code = generateCreaturePrefab(sentryCreature)
    expect(code).toContain('local SENTRY_TAGS = { "hostile" }')
    expect(code).toContain('local function SentryTick(inst)')
    expect(code).toContain('if inst.components.combat == nil or inst.components.combat:InCooldown() then')
    expect(code).toContain('local victims = TheSim:FindEntities(x, y, z, 6, SENTRY_TAGS)')
    expect(code).toContain('inst.components.combat:StartAttack()')
    expect(code).toContain('inst.components.combat:DoAttack(victim)')
    expect(code).toContain('inst:DoPeriodicTask(0.2, SentryTick)')

    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('does not wire a sentry when it is not set', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).not.toContain('SENTRY_TAGS')
    expect(code).not.toContain('SentryTick')
  })

  // Confirmed real APIs (docs/dst-knowledge/patterns.md#73): mirrors the
  // real Vault Orb teleport (components/vaultorbteleporter.lua +
  // ACTIONS.VAULTORBTELEPORT_MAP), minus its "must click near a discovered
  // marker" restriction. StartMapAction spawns the base game's own
  // "bufferedmapaction" prefab, which is what makes PlayerController:
  // PullUpMap open the map automatically for whoever right-clicked it.
  it('wires a map portal creature with the spellportalteleporter component and its prefab dependency', () => {
    const portalCreature: CreatureDef = { ...creature, behavior: 'passive', mapPortal: true }
    const code = generateCreaturePrefab(portalCreature)
    expect(code).toContain('local prefabs = { "bufferedmapaction" }')
    expect(code).toContain('inst:AddComponent("spellportalteleporter")')
    expect(code).toContain('inst:AddTag("spellportal")')
    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  it('does not wire a map portal or its prefab dependency when mapPortal is not set', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).toContain('local prefabs = {}')
    expect(code).not.toContain('spellportalteleporter')
    expect(code).not.toContain('bufferedmapaction')
  })

  it('generates the spellportalteleporter component file only for a creature that needs it', () => {
    const portalCreature: CreatureDef = { ...creature, id: 'testportalcreature', behavior: 'passive', mapPortal: true }
    const files = generateCreatureFiles(portalCreature)
    expect(files['scripts/components/spellportalteleporter.lua']).toBeDefined()
    expect(files['scripts/components/spellportalteleporter.lua']).toContain('function SpellPortalTeleporter:StartMapAction(doer)')
    expect(files['scripts/components/spellportalteleporter.lua']).toContain(
      'self.bufferedmapaction:SetupMapAction(ACTIONS.SPELLPORTAL_MAP, self.inst, doer)',
    )
    expect(files['scripts/components/spellportalteleporter.lua']).toContain('function SpellPortalTeleporter:Activate(doer, x, z)')
    expect(files['scripts/components/spellportalteleporter.lua']).toContain('doer.Physics:Teleport(x, 0, z)')
    expect(files['scripts/components/spellportalteleporter.lua']).not.toContain('manacost')

    expect(generateCreatureFiles(creature)['scripts/components/spellportalteleporter.lua']).toBeUndefined()
  })

  // A spell portal is single-use: teleporting removes it immediately,
  // pairing with expireIfAliveSeconds below for a "never used" fallback.
  it('removes the portal itself right after a successful teleport', () => {
    const files = generateCreatureFiles({ ...creature, id: 'testportalcreature', behavior: 'passive', mapPortal: true })
    const activateBody = files['scripts/components/spellportalteleporter.lua']!.slice(
      files['scripts/components/spellportalteleporter.lua']!.indexOf('function SpellPortalTeleporter:Activate('),
    )
    expect(activateBody).toContain('self.inst:Remove()')
    expect(activateBody.indexOf('self.inst:Remove()')).toBeLessThan(activateBody.indexOf('return true'))
  })

  // A self-destruct timer: sends the creature into its stategraph's "vanish"
  // state (which plays the death clip, then removes it) after N seconds UNLESS
  // already dead by then — used both for a summoned sentry that never gets
  // killed and (paired with the single-use Activate above) a portal that's
  // never stepped through.
  it('wires a DoTaskInTime despawn timer when expireIfAliveSeconds is set, guarded on not already being dead', () => {
    const expiring: CreatureDef = { ...creature, expireIfAliveSeconds: 120 }
    const code = generateCreaturePrefab(expiring)
    expect(code).toContain('inst:DoTaskInTime(TUNING.TESTMOB_EXPIRE_SECONDS, function(inst)')
    expect(code).toContain('if inst.components.health == nil or not inst.components.health:IsDead() then')
    expect(code).toContain('            inst.sg:GoToState("vanish")')
    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()

    const sg = generateStategraph(expiring)
    expect(sg).toContain('name = "vanish"')
    expect(sg).toContain('inst:DoTaskInTime(5, inst.Remove)')
    expect(() => parse(sg, { luaVersion: '5.1' })).not.toThrow()
  })

  it('does not wire a despawn timer when expireIfAliveSeconds is not set', () => {
    const code = generateCreaturePrefab(creature)
    expect(code).not.toContain('EXPIRE_SECONDS')
    expect(code).not.toContain('DoTaskInTime')
  })

  it('wires a real Light component when light is set, but not otherwise (patterns.md#65)', () => {
    expect(generateCreaturePrefab(creature)).not.toContain('AddLight')
    expect(generateCreaturePrefab(creature)).not.toContain('inst.Light')

    const glowing: CreatureDef = { ...creature, light: { radius: 12, intensity: 0.8, falloff: 0.8, colour: { r: 250, g: 149, b: 18 } } }
    const code = generateCreaturePrefab(glowing)
    expect(code).toContain('inst.entity:AddLight()')
    expect(code).toContain('inst.Light:SetRadius(TUNING.TESTMOB_LIGHT_RADIUS)')
    expect(code).toContain('inst.Light:SetFalloff(TUNING.TESTMOB_LIGHT_FALLOFF)')
    expect(code).toContain('inst.Light:SetIntensity(TUNING.TESTMOB_LIGHT_INTENSITY)')
    expect(code).toContain('inst.Light:SetColour(TUNING.TESTMOB_LIGHT_COLOUR_R, TUNING.TESTMOB_LIGHT_COLOUR_G, TUNING.TESTMOB_LIGHT_COLOUR_B)')
    expect(code).toContain('inst.Light:Enable(true)')

    const addLightIdx = code.indexOf('inst.entity:AddLight()')
    const addNetworkIdx = code.indexOf('inst.entity:AddNetwork()')
    const pristineIdx = code.indexOf('inst.entity:SetPristine()')
    expect(addLightIdx).toBeGreaterThan(-1)
    expect(addLightIdx).toBeLessThan(addNetworkIdx)
    expect(code.indexOf('inst.Light:Enable(true)')).toBeLessThan(pristineIdx)

    expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
  })

  describe('golden flower / sun moth features', () => {
    const flower: CreatureDef = {
      ...creature,
      id: 'goldflower',
      behavior: 'passive',
      companion: undefined,
      kiting: undefined,
      groundAttack: undefined,
      squadAlert: undefined,
      herd: undefined,
      animation: {
        source: 'custom',
        build: 'goldflower',
        clips: { idle: 'idle_loop', walk: 'idle_loop', atk: 'idle_loop', hit: 'idle_loop', death: 'destroy', spawn: 'grow' },
      },
      invincible: true,
      hammerable: true,
      glow: 0.5,
      childSpawner: { prefab: 'sunmoth', intervalSeconds: 60, releaseClip: 'release', releaseFrame: 16 },
    }
    const moth: CreatureDef = {
      ...creature,
      id: 'sunmoth',
      behavior: 'passive',
      kiting: undefined,
      groundAttack: undefined,
      squadAlert: undefined,
      herd: undefined,
      animation: {
        source: 'custom',
        build: 'sunmoth_cauda',
        clips: { idle: 'idle_loop', walk: 'flight_loop', atk: 'atk', hit: 'hit', death: 'death', spawn: 'spawn' },
      },
      companion: { followDistance: 3, tasks: [], acquireRadius: 6 },
      flying: true,
      twoFaced: true,
      vanishAtDawn: true,
    }

    it('declares a named custom build as a real asset and plays its spawn clip first', () => {
      const code = generateCreaturePrefab(flower)
      expect(code).toContain('Asset("ANIM", "anim/goldflower.zip"),')
      expect(code).not.toContain('PLACEHOLDER')
      expect(code).toContain('inst.AnimState:PlayAnimation("grow")')
      expect(code).toContain('inst.AnimState:SetLightOverride(0.5)')
      expect(code).toContain('inst.OnLoad = function(inst)')
      expect(generateStategraph(flower)).toContain('return StateGraph("SGgoldflower", states, events, "spawn")')
      expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
    })

    it('releases one child at a time from the release state, on the release frame', () => {
      const code = generateCreaturePrefab(flower)
      expect(code).toContain('local prefabs = { "sunmoth" }')
      expect(code).toContain('MakeObstaclePhysics(inst, .3)')
      expect(code).toContain('inst:DoPeriodicTask(60, TryReleaseChild)')
      expect(code).toContain('child.persists = false')
      expect(code).not.toContain('TheWorld.state.isday')
      const nightOnly = generateCreaturePrefab({ ...flower, childSpawner: { ...flower.childSpawner!, onlyWhenNotDay: true } })
      expect(nightOnly).toContain('    if TheWorld.state.isday then')
      const sg = generateStategraph(flower)
      expect(sg).toContain('name = "release"')
      expect(sg).toContain('TimeEvent(16 * FRAMES, function(inst)')
      expect(sg).toContain('if inst.sg:HasStateTag("busy") then')
      expect(() => parse(sg, { luaVersion: '5.1' })).not.toThrow()
    })

    it('lets a hammer finish an invincible creature via ForceKill', () => {
      const code = generateCreaturePrefab(flower)
      expect(code).toContain('inst.components.workable:SetWorkAction(ACTIONS.HAMMER)')
      expect(code).toContain('inst.components.health:ForceKill()')
    })

    it('flies, faces both ways and vanishes at dawn', () => {
      const code = generateCreaturePrefab(moth)
      expect(code).toContain('MakeFlyingCharacterPhysics(inst, 1, .5)')
      expect(code).not.toContain('MakeCharacterPhysics(inst, 50, .5)')
      expect(code).toContain('inst:AddTag("flying")')
      expect(code).toContain('inst.Transform:SetTwoFaced()')
      expect(code).toContain('inst:WatchWorldState("isday", OnIsDay)')
      const sg = generateStategraph(moth)
      expect(sg).toContain('name = "vanish"')
      expect(sg).toContain('EventHandler("animover", function(inst) inst:Remove() end)')
      expect(sg).toContain('tags = { "busy", "nointerrupt" },')
      expect(sg).toContain('if not inst.components.health:IsDead() and not inst.sg:HasStateTag("nointerrupt") then')
      expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
      expect(() => parse(sg, { luaVersion: '5.1' })).not.toThrow()
    })

    it('keeps existing creatures on the plain idle start with no busy guard', () => {
      const sg = generateStategraph(creature)
      expect(sg).toContain('return StateGraph("SGtestmob", states, events, "idle")')
      expect(sg).not.toContain('HasStateTag("busy")')
      expect(sg).not.toContain('nointerrupt')
    })
  })

  describe('ground-decal map portal', () => {
    const portal: CreatureDef = {
      ...sampleProject.creatures[0],
      id: 'sigilportal',
      behavior: 'passive',
      kiting: undefined,
      groundAttack: undefined,
      squadAlert: undefined,
      herd: undefined,
      companion: undefined,
      panicCauses: [],
      animation: {
        source: 'custom',
        build: 'simbolo_solar',
        clips: { idle: 'idle', walk: 'idle', atk: 'idle', hit: 'idle', death: 'sumir', spawn: 'surgir' },
      },
      groundDecal: true,
      mapPortal: true,
      invincible: true,
      expireIfAliveSeconds: 10,
    }

    it('lies flat on the ground with no colliders, and is tagged for the map-action fix', () => {
      const code = generateCreaturePrefab(portal)
      expect(code).toContain('inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)')
      expect(code).toContain('inst.AnimState:SetLayer(LAYER_BACKGROUND)')
      expect(code).toContain('    RemovePhysicsColliders(inst)')
      expect(code).toContain('inst:AddTag("spellportal")')
      expect(() => parse(code, { luaVersion: '5.1' })).not.toThrow()
    })

    it('fades out through the vanish state when used or expired, with a scheduler fallback', () => {
      const code = generateCreaturePrefab(portal)
      expect(code).toContain('            inst.sg:GoToState("vanish")')
      const component = generateCreatureFiles(portal)['scripts/components/spellportalteleporter.lua']
      expect(component).toContain('    if self.inst.sg ~= nil and self.inst.sg.sg.states.vanish ~= nil then')
      const sg = generateStategraph(portal)
      expect(sg).toContain('name = "vanish"')
      expect(sg).toContain('inst.AnimState:PlayAnimation("sumir")')
      expect(sg).toContain('inst:DoTaskInTime(5, inst.Remove)')
      expect(() => parse(sg, { luaVersion: '5.1' })).not.toThrow()
    })
  })

  it('gives a sentry a hit range equal to its scan radius (DoAttack misses outside hitrange)', () => {
    const sentry: CreatureDef = { ...sampleProject.creatures[0], id: 'testsentry', behavior: 'neutral', companion: undefined, kiting: undefined, sentry: { radius: 8 } }
    expect(generateCreaturePrefab(sentry)).toContain('inst.components.combat:SetRange(8)')
  })
})
