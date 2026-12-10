# Changelog

Notable changes to VOIDRA, newest first. Design changes are listed in
[GDD.md](GDD.md) §23.

## Unreleased

### Added: P7-M5 Climbing and sound support (code part)
- Climbing a TrussPart, or a part tagged `Climbable`, is no longer pulled back as flying. The
  test arena has a 30-stud TrussPart to try it.
- Sound support: `SoundController` plays short sounds on the player's own device for attacks,
  the dodge, skills, hits, Riposte, a blocked hit, a dodged hit, taking damage and gold notices.
  All ids in `SoundConfig` are still 0, so the game stays silent until the developer adds
  sounds (`docs/SOUNDS.md`, in Thai).
- Test checklist `docs/tests/P7-M5.md`. No change to saved data.

### Added: P7-M10 Release preparation (drafts)
- `docs/PHASE7_REVIEW.md`: a second reading of all Phase 7 code (saving, cheat checks, UI,
  performance). No new bugs found. Important for new art: ladders, moving platforms, seats and
  jump pads need a rule in the movement checks first.
- `docs/RELEASE_CHECKLIST.md`: the steps to release the game, in Thai, for the developer.
- No code change.

### Changed: P7-M3 Phone performance (code part)
- Checked everything that runs every frame and every effect: they were already light, and now
  a little lighter.
- At most 10 damage numbers are on screen at once; the oldest one goes first.
- The HUD does no work on frames where no cooldown is running.
- New in Settings: "Frame rate" shows frames per second and the slowest frame in the top right
  corner, to measure the game on a phone. It is off every time you join.
- No change to the rules or to saved data. 8 new unit tests (516 in total). New Thai test
  checklist `docs/tests/P7-M3.md` for the phone test.

### Changed: P7-M4 UI polish
- Messages at the top of the screen no longer cut each other off. Things that happened (level
  up, promotion, entering an area, a new quest goal, party and dungeon events) are shown in
  gold and wait their turn; quick answers to what you just did ("Skill is not ready") show at
  once and the gold message comes back after them.
- New quest log: press J or the "Quests" button to see the quests you have done, every step of
  the current quest with its reward, and the quests still to come.
- New Settings screen: press K or the "Settings" button to change the mouse camera speed and to
  see every control for keyboard and controller. The speed is not saved yet: it starts at 1x
  on every visit.
- No server change and no change to saved data. 24 new unit tests (508 in total). New Thai
  test checklist `docs/tests/P7-M4.md`.

### Changed: P7-M2 Anti-exploit checks
- Flying is caught: a character that stays high above the ground without falling is pulled back
  to where it last stood.
- Walking through walls is caught: a character that moves into or through a solid wall is pulled
  back to where it was.
- An attack, a skill or a revive first checks where the character really is, so teleporting to
  an enemy (or a downed friend) between two movement checks no longer works.
- Nobody is kicked or banned yet: the checks only pull back and log.
- New unit tests throw thousands of bad and random values at every request that changes saved
  data (18 new tests, 484 in total). New Thai test checklist `docs/tests/P7-M2.md`.

### Changed: P7-M1 Saving when the DataStore fails
- If saving fails when you leave, the server keeps your data and tries again in the background
  for about 5 minutes, instead of losing what you did since the last autosave.
- If you come back to the same server before that save works, you get your newest data back,
  not the older autosave.
- When a server closes, it tries those saves once more and waits for players who are still
  loading.
- Studio test command: `PlayerDataService:DevFailRequests(n)` makes the next n DataStore
  requests fail (Studio only). New Thai test checklist `docs/tests/P7-M1.md`.
- Phase 7 is planned in detail (GDD §17.10).
- No change to saved data. 18 new unit tests (466 in total), including a check that the
  biggest possible save stays far below the DataStore limit.

### Changed: P6-M10 Phase 6 review
- Review draft `docs/PHASE6_REVIEW.md`: every Phase 6 path checked (class change, the Duelist
  unlock, Riposte, Lunge, the guard, the C Gate, the boss phase, the shield, quests 4 and 5),
  and the C balance numbers worked out from the configs.
- Fixed: the Trainer no longer accepts a class change or a point reset from a character that
  has just died.
- The Shield Brute and Rift Caster stay in the test arena for the Studio tests.
- New Thai test checklist `docs/tests/P6-M10.md`: the Phase 6 loop from the Class Trial to a
  Bastion Core, and saves after a rejoin.

### Added: P6-M9 C Rank loot and main quest 5
- New material **Rift Crystal**, only from the C Rank Gate (1-2 a run). The Market buys it for
  25 Gold.
- **Rare items** (blue) with a bonus stat: **Rift Edge** (Attack 7, Defense 2) and **Rift
  Mail** (Defense 7, Attack 2). One item drop in four from the C Rank Gate is Rare.
- A fourth Monster Core, **Bastion Core**, crafted at the Forge with Rift Crystal: every skill
  you use gives a 20-point shield for 4 seconds. Enemy hits use up the shield before your
  health. The HUD shows it after your HP.
- Main quest 5 **Into the Rift**: clear the C Rank Gate (+600 EXP, 6 Magic Stone, 3 Rift
  Crystal).
- The bag and Forge screens are wider; Gold moved to the bag's totals line. The Forge screen
  shrinks to fit small screens.
- No change to saved data. 12 new unit tests (448 in total).

### Added: P6-M8 C Rank boss (Rift Tyrant)
- The C Rank dungeon's boss is now the **Rift Tyrant** (1300 HP): Crush (a box in front), Quake
  (a big circle around it) and Rampage (a long line and a charge).
- At **half health** it enters **phase 2**: it turns dark red, walks faster (still slower than
  you), rests less between attacks and adds **Rift Burst**, a red circle under you. The boss
  bar shows "Phase 2" and a message says it is enraged.
- Warning times stay the same in phase 2, so every attack can still be dodged.
- New `BossPhases` module. 6 new unit tests (436 in total).

### Added: P6-M7 C Rank dungeon
- New **C Rank Gate** ("Rift Hollow") in the Outskirts, 100 studs north of the D Gate. It
  needs **350 Power** (C Rank was 250).
- Each run: the Entry, **3 of 4** rooms in a random order (Shield Wall, Caster Hall, Brute
  Pen, Crossfire), each with a random enemy group that has a Shield Brute or a Rift Caster,
  then the boss arena. The Gate can be a Frenzy Gate, like the D Gate.
- Until the C boss arrives (P6-M8), the Hollow Warden guards the arena.
- Rewards for now: Magic Stone 4-7, Monster Remains 3-5, and a 50% chance of a Hunter Blade or
  a Leather Coat.
- 2 new unit tests (430 in total).

### Added: P6-M6 Two C Rank enemies
- **Shield Brute**: a big, slow enemy with a shield. Sword hits from the front are blocked
  ("Blocked! Hit it from the side or back"); hit it from the side or back while it recovers
  after an attack. Skills and Core effects get through. A Duelist's **Riposte** hit from the
  front breaks the guard for 3 seconds ("Guard broken! Strike now") and the shield fades.
- **Rift Caster**: a ranged enemy that keeps its distance. It places a red circle on the ground
  where you stand (walk out before it bursts) and pushes you away with a burst when you get
  close. It needs to see you to attack.
- Both stand in the test arena's south corners for now; the C Rank dungeon comes in P6-M7.
- The server decides which side a hit comes from; no new remote. New `GuardRules` module.
  11 new unit tests (428 in total).

### Added: P6-M5 Class Trial and main quest 4
- New **Class Trial** Gate in the Hunter Hub, behind the Trainer. It needs **level 8 and F
  Rank**; the Gate card shows "Needs level 8 and F Rank" (green or red) and the server refuses
  others with "This Gate needs ..." (party members too).
- Its rooms teach Riposte: two Grunts, two Rift Hounds and the Trial Sentinel. The **first
  clear unlocks the Duelist**, once per player; replays give nothing.
- **Main quest 4** "A Class of Your Own": reach level 8, then clear the Class Trial
  (+300 EXP, 5 Magic Stone, 3 Monster Remains). Quests can now wait for a level.
- `ClassService` now starts before `RewardService` (Output: `Init 14/18 ClassService`).
- Studio tool `RewardService:ResetClassTrial`. 16 new unit tests (417 in total).

### Added: P6-M4 Skill 2 and Lunge (Duelist)
- New **Skill 2** button: `R`, the right trigger, and a phone button left of Attack. It shows
  only for a class that has a Skill 2; the Hunter has none.
- The Duelist's Skill 2 is **Lunge**: dash 14 studs forward (towards the locked target if it is
  close) and hit every enemy in the line. 25 mana, 8 s cooldown, 30 damage raised by INT. Walls
  stop the dash and the hits.
- The server decides everything (class, cooldown, mana, target, walls, hits); the movement
  check allows the dash only after the server accepts the skill.
- HUD: a Lunge slot left of Dodge with its cooldown.
- New `LungeRules` module. 8 new unit tests (401 in total).

### Added: P6-M3 Riposte (Duelist)
- A Duelist who dodges through an enemy hit gets 1.5 s of **Riposte**: the next sword swing
  that hits deals +50% damage. A swing that misses keeps it; Spin Slash does not use it.
- HUD: "Dodged! Riposte ready", a cyan Riposte timer above the class, "Riposte!" and bigger
  cyan damage numbers for the bonus hit.
- Server only: the class, the evaded hit and the window are all decided by the server.
- New `RiposteRules` module. 6 new unit tests (393 in total).

### Changed: P6-M2 level cap 20
- The level cap is 20 (was 10). EXP for levels 10 → 20: 1200, 1400, 1650, 1900, 2200, 2500,
  2850, 3200, 3600, 4000. Every level still gives 3 stat points and +5 max mana, and Power
  keeps growing. Level 10 characters keep their level and start earning towards 11.
- 4 new unit tests (387 in total).

### Added: P6-M1 classes and the Trainer
- Every player has a class. Everyone starts as **Hunter**; the first unlockable class is the
  **Duelist** (unlocked by the Class Trial in P6-M5; for now only a Studio test command
  unlocks it). The Duelist plays like the Hunter until P6-M3 and P6-M4.
- The **Trainer**, a post on the west side of the Hunter Hub: change class and get back every
  spent attribute point, both free, only in the Hub. The server checks every request (rate
  limit, values, an instant movement check, distance, safe zone) and changes it in one step.
- The class shows on the HUD (above the health bar, right side), in the character screen and
  in DevCommands `status`.
- Profile version 6 (`Class`, `UnlockedClasses`); older saves become Hunter.
- New: `ClassService`, `ClassController`, `TrainerPanel`, `ClassConfig`, `ClassRules`, the
  `ClassRequest` remote. 11 new unit tests (383 in total).

### Added: P5-M9 Phase 5 review
- Review draft `docs/PHASE5_REVIEW.md`: every Phase 5 transaction checked for exactly-once and
  all-or-nothing changes, the economy numbers (about 5 D runs per crafted Core), known limits.
- Economy loop test `docs/tests/P5-M9.md` (Thai): D runs → sell → craft → re-roll → rejoin.

### Fixed: teleport, then sell or enter a Gate at once
- The movement check ran every 0.25 s, so a cheat could teleport to the Market, the Forge or a
  Gate and send the request before the next check. Selling, crafting, re-rolling and entering
  a Gate now run `MovementService:CheckNow` first: a teleported character is pulled back and
  refused. 2 new unit tests (372 in total).

### Changed: P5-M8 daily quests skipped for now
- Daily quests wait until playtests show the core loop is fun (GDD §17.8). No code change.

### Added: P5-M7 load test tools (Studio only)
- New DevCommands command `stats`: prints the server's load (players, dungeon runs, enemies,
  bots, server and physics FPS, the slowest frame, memory, instances, network) and an orange
  `Load warning` line when the server falls behind. `Invoke("stats", 10)` repeats it every
  10 seconds; `Invoke("stats", 0)` stops.
- New Studio-only `DungeonService:DevOpenRun(player, "GrayboxD", 2)`: opens a run with bots
  for a player at once, so a load test can fill every slot.
- A 12-player load test checklist with a results table: `docs/tests/P5-M7.md` (Thai).
- 4 new unit tests (370 in total).

### Added: P5-M6 movement sanity checks
- New `MovementService` (server): 4 times a second it checks how far each character moved
  (left/right and forward/back) against what the server's walk speed allows, with slack and
  a short allowance for lag. Impossible moves (speed or teleport cheats) are pulled back to
  the last good spot and logged as `[VOIDRA][Movement] Pulled back ...`. Nobody is kicked.
- Dodges, falls, jumps, respawns and server teleports (into and out of dungeons, into the boss
  arena) are never flagged: server teleports now go through `MovementService:Teleport`.
- Test checklists move players with `DevCommands:Invoke("MovementService", "Teleport", ...)`
  instead of `PivotTo` in the Command Bar (which would now be pulled back).
- Server modules: 17. 11 new unit tests (366 in total). Test with `docs/tests/P5-M6.md` (Thai).

### Added: P5-M5 special dungeon (Frenzy)
- Every 5 minutes, each D Rank Gate has a 10% chance to become a **Frenzy** Gate until the
  next roll. It shows an orange `FRENZY` sign, and its Gate card says what the rule does.
- A Frenzy run: enemies (the boss too) walk 20% faster, never faster than 15 (players walk at
  16), and clearing it gives 50% more materials. The run banner and the rewards card show it.
- The server rolls the rule on a timer (leaving and entering again does not roll it again);
  a run keeps the rule it opened with. Speed and the bonus are worked out on the server.
- Studio only: `DungeonService:SetGateRule("GrayboxD", "Frenzy")` (through DevCommands) keeps
  the rule for tests.
- 6 new unit tests (355 in total). Test with `docs/tests/P5-M5.md` (Thai).

### Added: P5-M4 random room order and enemy groups
- Every D Rank run (Graybox Gate) is different: it uses 2 of 3 middle rooms (Hall, Barracks
  and the new **Guard Post**) in a random order, and each room gets one of its 2–3 enemy
  groups (Grunts, Rift Spitters and Rift Hounds mixed differently). The entry is always first
  and the boss arena always last, so a run is still two fights and then the boss.
- The server rolls the layout once when the run opens; everyone in a party shares it. The
  Output names the rooms of each run.
- The Tutorial Gate and the F Rank trial keep their fixed rooms.
- Studio only: `DungeonService:SetFixedLayouts(true)` (through DevCommands) brings back the
  old layout for the older test checklists.
- 6 new unit tests (349 in total). Test with `docs/tests/P5-M4.md` (Thai).

### Added: P5-M3 random Core values
- Every Monster Core has a **quality** from 90% to 110%. It scales the Core's Power and how
  strong its effect is (Echo: mana back; Ember: burn damage and size; Quake: shockwave damage
  and length). Crafted Cores roll it; the tutorial's Echo Core and Cores you already had are
  100% (profile version 5).
- The Core screen shows each Core's quality and its real numbers, best first.
- At the Forge, **Re-roll** gives the Core in your socket a new quality for 40 Gold (it can
  come out lower).
- The server rolls every quality and checks every re-roll (distance, a Core in the socket,
  enough Gold), then takes the Gold and sets the new quality in one step.
- 9 new unit tests (343 in total). Test with `docs/tests/P5-M3.md` (Thai).

### Added: P5-M2 Core crafting at the Forge
- The **Forge's anvil** in front of the Forge in the Hunter Hub: use "Craft Cores" to open the
  **Forge** screen. Craft any of the three Monster Cores (Echo, Ember, Quake) for 9 Magic Stone,
  6 Monster Remains and 60 Gold each (placeholder numbers). Crafted Cores socket like the
  tutorial's.
- The screen shows your Gold, materials and Core count, what each Core does and costs, and
  greys out Craft when you cannot pay or already own 50 Cores.
- The server checks every craft (how often, the values, standing at the anvil, the Core limit,
  enough materials and Gold), then takes the cost and gives the Core in one step.
- 8 new unit tests (334 in total). Test with `docs/tests/P5-M2.md` (Thai).

### Added: P5-M1 Gold and selling
- **Gold** (placeholder name), the first currency. Every player starts with 0; saves from before
  this update keep everything and get 0 Gold (profile version 4).
- The **Market counter** in front of the Market in the Hunter Hub: walk up and use "Sell
  materials" to open the **Market** screen. Sell Magic Stone (5 Gold each) and Monster Remains
  (8 Gold each) one at a time or all at once. Walking away closes the screen.
- Gold shows in the bag's materials line and on the Market screen; `DevCommands` `status`
  shows it too.
- The server checks every sale (how often, the values, standing at the counter, having enough)
  and takes the materials and adds the Gold in one step, so a sale cannot be repeated or
  half-done. Prices come only from the server.
- 11 new unit tests (326 in total). Test with `docs/tests/P5-M1.md` (Thai).

### Test tools: Studio dev commands
- New `DevService` (Studio only) makes `game.ServerStorage.DevCommands`. In the Command Bar
  (Server mode): `Invoke("status")` shows a player's level, rank, Power, quest, Cores,
  materials and flags; `Invoke("fresh")` resets them to a brand-new player (then kicks, so press
  Stop and Play); `Invoke("RankService", "ResetRank", player)` runs any service method in the
  live game.
- Why: the Command Bar may load its own copy of a ModuleScript, so the old `require(...)` test
  commands might not reach the running game. Every test checklist now uses `DevCommands`
  (`docs/tests/DEV_COMMANDS.md`, Thai). Live servers never create it.
- 8 new unit tests (315 in total).

### Tooling
- `tools/check.sh`: one command for every offline check (Rojo build, StyLua, selene, all Lune
  tests, with a pass/fail total).
- `tools/api_check.py`: checks Roblox API names against the API dump before code uses them.
- `CLAUDE.md`: short working notes and the pre-commit security checklist for Claude sessions.
- `roblox.yml` (selene's generated Roblox library) is now gitignored.

### Phase 4 review (P4-M8)
- `docs/PHASE4_REVIEW.md` (draft): checks the vertical slice against GDD §16, reviews trust,
  exactly-once rewards and saving, and lists the first session's numbers and known limits.
- `docs/tests/P4-M8.md`: play a new player's whole first session (Thai checklist).
- Fixed: in Studio, the input debug panel covered part of the quest tracker.

### Added: P4-M7 main quests
- Three **main quests** guide the first session (placeholder names):
  1. **A Hunter's First Steps**: clear the Tutorial Gate, then socket your Monster Core
     (+60 EXP, 2 Magic Stone).
  2. **Prove Yourself**: pass the F Rank trial (+100 EXP, 3 Magic Stone).
  3. **Into the Gate**: clear a D Rank Gate (+150 EXP, 4 Magic Stone, 2 Monster Remains).
- A **quest tracker** in the top left (where the goal line was) shows the quest and the step.
  Finishing a quest shows "Quest complete" with the reward, then the next quest.
- The server checks every step and gives each reward only once. Progress is saved; steps you
  already did stay done.
- 12 new unit tests (307 in total). `docs/tests/P4-M7.md`: test checklist (Thai).

### Added: P4-M6 two new enemy types
- **Rift Spitter** (green, placeholder name): stops about 26 studs away and shoots along a
  narrow red line; an orange bolt flashes along it when it fires. Walls and rocks stop the shot,
  and it only shoots when it can see you, so cover works. Up close it swats, then steps back.
  Weak (70 HP): close the distance between shots.
- **Rift Hound** (brown, placeholder name): runs almost as fast as you and charges along a long
  red line from up to 16 studs away; step sideways out of it. Bites up close.
- Both live in the Outskirts (two Spitters, two Hounds) and in the D Rank Gate: the Hall has a
  Grunt and a Hound, and two Spitters stand behind the Grunts in the Barracks.
- The server log now counts each enemy type it spawned.
- 4 new unit tests (295 in total). `docs/tests/P4-M6.md`: test checklist (Thai).

### Added: P4-M5 F Rank trial and promotion
- The **F Rank Trial** Gate stands in front of the Hunter Association in the Hub. It needs
  110 Power (socket the Echo Core or reach level 2). Inside: a hall with two Grunts, then the
  **Trial Sentinel**, a boss between the tutorial's and the D Rank Gate's.
- Clearing it as a Rank Zero hunter promotes you to **F Rank**, once ("Promoted to F Rank!" on
  the rewards card and the HUD). Replays give a little loot but never promote again.
- Your save is written right after a promotion or your first Monster Core, not only at the next
  autosave.
- The goal line now says "Pass the F Rank trial at the Hunter Association", then "Clear a D
  Rank Gate".
- 2 new unit tests (291 in total). `docs/tests/P4-M5.md`: test checklist (Thai).

### Added: P4-M4 Core socketing
- Your weapon has one **Core socket**. Open the **Core screen** with the bag's "Cores" button,
  `V`, or by pressing the left stick on a controller, then press **Socket** next to a Core (or
  **Remove** to empty the socket). The screen shows what the socketed Core does.
- Three Monster Cores (placeholder names):
  - **Echo Core** (from the Tutorial Gate): a dodge that avoids an enemy hit gives back 15 mana,
    once per dodge ("Dodged! +15 mana (Echo Core)").
  - **Ember Core**: Spin Slash leaves a burning circle for 3 seconds that hurts enemies inside.
  - **Quake Core**: the last hit of the sword combo sends a shockwave forward (it stops at walls).
  Only the Echo Core can be earned for now; the other two come with crafting later.
- A socketed Core adds 20 Power.
- After the tutorial, the goal line says "Socket your Monster Core" until you do.
- Everything is decided on the server: only Cores you own can be socketed, and all effect damage
  and mana are calculated there.
- 9 new unit tests (289 in total). `docs/tests/P4-M4.md`: test checklist (Thai).

### Added: P4-M3 Tutorial Gate and the first Core
- A **Tutorial Gate** stands in the Hunter Hub (unranked, anyone can enter). Four short rooms:
  Sword Practice (one Rift Imp), Dodge Practice (two Rift Imps with long red-area warnings) and
  Whelp's Den with a small boss, the **Rift Whelp**. Each room shows a hint under the run banner.
- The first clear gives your first Monster Core, the **Echo Core**, exactly once per player
  ("Echo Core (your first Monster Core!)" on the rewards card). Using it comes in P4-M4.
- Replays give EXP from enemies but no loot, so the tutorial is not a farm.
- The top left shows your next goal: "Clear the Tutorial Gate in the Hunter Hub", then "Pass the
  F Rank trial", with "New goal: …" when it changes.
- New `CoreConfig`. 3 new unit tests (280 in total). `docs/tests/P4-M3.md`: test checklist (Thai).

### Added: P4-M2 Hunter rank and profile version 3
- Every player now has a **Hunter rank**, separate from level, starting at **Rank Zero**
  (Zero → F → E → D → C → B → A → S → SS → SSS → Absolute Zero). It shows above the HUD's
  status panel and on the character screen.
- Saved data is now version 3: the rank, owned Monster Cores and the socketed Core (both empty
  for now). Older saves are brought up to date when they load.
- The server promotes one rank at a time and never gives the same promotion twice; the F Rank
  trial (P4-M5) will use it. "Promoted to F Rank!" appears when it happens. No client request
  can change a rank.
- 10 new unit tests (277 in total). `docs/tests/P4-M2.md`: test checklist (Thai).

### Added: P4-M1 Overworld graybox
- A small overworld south of the test arena (placeholder names): the **Hunter Hub**, a fenced
  safe zone where every player now spawns, with graybox buildings; a road east to the
  **Outskirts**, a grassy area behind cliffs with rocks, trees, six Grunts in three groups that
  come back after defeat, and a second D Rank Gate in the far corner. The test arena has a
  doorway in its south wall and a path to the Hub.
- Nobody fights in a safe zone: the server refuses attacks and Spin Slash there ("No fighting in
  a safe zone"; dodging still works), and enemies ignore players in it, so running back to the
  Hub ends a chase.
- The area's name shows in the top left, and "Entering Hunter Hub · Safe zone" or "Entering
  Outskirts" when it changes.
- New: `WorldService`, `WorldRules`, `WorldConfig`, `WorldController`; the world is
  `src/world/Overworld.model.json` (made by `tools/gen_overworld.py`).
- 4 new unit tests (267 in total). `docs/tests/P4-M1.md`: test checklist (Thai).

### Added: P3c-M4 Phase 3c review
- `docs/PHASE3C_REVIEW.md` (draft until the Studio tests): isolation and trust, cleanup, no
  rewards for bots, difficulty with 0, 1 and 2 bots, known limits.
- Fix: a bot going to revive someone walked in a straight line and could stay stuck on a wall
  until the downed one bled out. It now moves like following: it jumps when stuck and appears
  next to them when stuck longer or more than 60 studs away.
- Bots build their ray filter once per update instead of once per ray.
- `docs/tests/P3c-M4.md`: cross-cutting test checklist (Thai).

### Added: P3c-M3 Bot revive, downed bots, scaling with bots
- Playing solo with bots, a hit that would bring you to 0 HP downs you instead while at least one
  bot is standing; a bot comes and revives you (3 s, with its own mana: 100, 30 a revive, back at
  5 per second), by the same rules as a teammate.
- Bots revive each other, and you can revive a downed bot like a teammate (hold F for 3 s, 30
  of your mana). A downed bot shows its time left and is out of the run after 20 s.
- The run fails when you and every bot are down or out. Clearing the dungeon stands downed bots
  back up.
- Each bot makes enemies stronger as half a player (1 bot: health x1.3, damage x1.05; 2 bots:
  x1.6, x1.1). Bots still get no rewards and do not count for the Gate's Power check.
- The revive prompt and its server-measured hold are now one shared module (`RevivePrompt`)
  for revives of players and bots.
- 5 new unit tests (263 in total). `docs/tests/P3c-M3.md`: test checklist (Thai).

### Added: P3c-M2 Bot combat
- Bots fight: they pick enemies near the player that the player can see (an enemy attacking
  the player first), hit once per second for about half of the player's sword damage per
  second (14 at the start; more with STR and Attack), and step out of red areas (about 3
  times in 4).
- Enemies notice, chase and hit bots too. A bot has 100 HP; at 0 it is down until the run
  ends (reviving bots comes in P3c-M3). The player sees "Rook (bot) is down".
- A bot's hits count for its player's EXP. Bots stop fighting when the player is down or out,
  so they never beat a boss alone. Bots get no rewards.
- Enemies whose target is lost (a bot or teammate went down) now turn to another fighter
  nearby instead of walking home to heal.
- 10 new unit tests (258 in total). `docs/tests/P3c-M2.md`: test checklist (Thai).

### Added: P3c-M1 Bot companions (spawn and follow)
- Phase 3c started at the developer's request while Phase 3b waits for Studio tests.
- The Gate has a second button, **Bots** (G, right trigger, or tap): each press changes how
  many bot companions come along, 0 → 1 → 2 → 0. The button and the Gate card show the choice.
  The server keeps it; a player in a party is told bots are for solo runs.
- Bots come only into a one-player run of a player with no party. Rook (blue, left) and Wren
  (green, right) appear next to the player, follow to their spots behind them, run to catch
  up, jump when stuck, and appear next to the player when far away or stuck for long. They
  are removed as soon as the player leaves the run.
- Bots do not bump into players, and enemies see through them. They do not fight yet
  (P3c-M2) and do not make enemies stronger yet (P3c-M3).
- New server module `BotService` (11 server modules now); `BotBrain` decisions with 9 unit
  tests, 3 new DungeonRules tests (248 in total).
- `docs/tests/P3c-M1.md`: test checklist (Thai).

### Docs: setup guide fixes from the first Studio session
- `docs/SETUP.md` Test 2 pointed at a line (`function CombatService:Start() end`) that no
  longer exists; it now adds the `print` inside the current `Start` function.
- Test 1 explains that Output lines ending in `- Studio` come from Studio itself, not the game,
  and lists both expected `[VOIDRA][Data]` warnings when DataStores are unavailable.
- New table in `docs/SETUP.md` mapping the old Studio controls named in the test checklists
  (Command Bar, Client/Server toggle, Test tab) to the new Studio layout. `docs/tests/M1.md`
  uses the new layout.

### P3b-M5 Phase 3b review
- `docs/PHASE3B_REVIEW.md` (draft): isolation between parties and runs, cleanup and
  per-member reward review, known limits, proposed Phase 3c plan (bots, after the Phase 3b
  tests). `docs/tests/P3b-M5.md`: cross-cutting checks (Thai).
- Fixed: when a hit downed the last player standing, the rest of that enemy's attack could
  still hit a player who had just been sent back to the Gate.

### Added: P3b-M4 Enemy scaling
- Dungeon enemies get stronger with more players: each player after the first adds 60% of an
  enemy's health and 10% of its damage (two players: Grunt 192 HP, three: 264 HP). Set when
  the run opens; a player leaving does not weaken them.
- The run log shows the multipliers.
- Disconnects (since P3b-M2): a player who leaves the game leaves the run alone; when the
  last player leaves, the run is removed at once.
- 1 new unit test (236 in total).
- `docs/tests/P3b-M4.md`: test checklist (Thai).

### Added: P3b-M3 Downed and revive
- In a party run, a hit that would defeat a player downs them instead: they keep 1 HP, cannot
  move or attack, and enemies ignore them. A panel shows the time left (20 seconds).
- A teammate revives them by holding F (gamepad D-pad left) for 3 seconds within 6 studs. It
  costs 30% of the teammate's max mana, checked when the hold starts and again when it ends,
  and paid only if the revive succeeds. The revived player gets 30% of their max HP back.
- A downed player who is not revived in time is defeated and leaves the run. When everyone
  still in the run is down, the run fails. Clearing the run stands everyone back up.
- Solo runs are unchanged: HP 0 fails the run.
- The revive prompt shows its mana cost; teammates who are down show "Downed" in the
  teammate list.
- `ReviveService`, `ReviveRules`, `DungeonConfig.Revive`, `ReviveController`,
  `DungeonService.PlayerLeftRun`, `DungeonService:GetRunPlayers` and `DungeonService:FailRun`.
- 9 new unit tests (235 in total).
- `docs/tests/P3b-M3.md`: test checklist (Thai).

### Added: P3b-M2 Party runs
- The party leader opens the Gate for the whole party: every member within 40 studs of the
  Gate who passes the same checks (alive, loaded, Power, not in another run) enters the same
  run. Members who cannot come are told why; the leader sees how many stayed behind.
- Only the leader can open a Gate while in a party. Nobody can join a run in progress.
- A player who is defeated, leaves through a portal or leaves the game leaves the run alone;
  the others keep going. The run ends when the last player is out.
- When the boss wakes, teammates still outside its arena are brought in before it seals.
- Every player still in the run when it is cleared gets their own reward, once.
- 4 new unit tests (226 in total).
- `docs/tests/P3b-M2.md`: test checklist (Thai).

### Added: P3b-M1 Parties
- Players can form parties of 2 to 4: the Party window (P, L2 on a gamepad, or the Party
  button) lists invites, members and the other players in the server.
- Invites last 60 seconds; a player can have 3 waiting at most. Accepting one makes a party
  or joins the inviter's party. Only the leader invites and removes members.
- When the leader leaves, the member who joined first leads. A party with one player left
  ends. Leaving the game leaves the party.
- A red badge on the Party button shows waiting invites. Teammates are listed on the left of
  the screen with their health.
- Every party request is checked on the server; refused requests change nothing and are
  logged.
- `PartyService`, `PartyRules`, `PartyConfig`, the `PartyRequest` remote and
  `PartyService:GetParty`. Party runs come in P3b-M2.
- 15 new unit tests (222 in total).
- `docs/tests/P3b-M1.md`: test checklist (Thai).

### P3a-M5 Phase 3a review
- `docs/PHASE3A_REVIEW.md` (draft): session isolation, cleanup and duplicate-reward review,
  known limits, proposed Phase 3b plan. `docs/tests/P3a-M5.md`: cross-cutting checks (Thai).
- Fixed: a run whose enemies could not all be spawned was cleared as soon as the player
  entered (a free reward since P3a-M4). It is now cancelled with "The Gate could not open".
- Fixed: a run cleared just before the 15-minute limit ended as "Time is up" instead of
  closing normally.

### Added: P3a-M4 Dungeon rewards
- Clearing a dungeon gives every player in the run their own reward: 2–4 Magic Stones,
  1–3 Monster Remains and a 40% chance of a piece of starter equipment (D Rank). A full bag
  gets 2 extra Magic Stones instead of the item.
- Each reward is given exactly once: the run's id is saved in the player's profile together
  with the reward, and a run already in the profile gives nothing more.
- Drop rates live in `ServerScriptService.ServerConfig.LootConfig`, which clients never see.
- Materials are saved (profile version 2; version 1 saves are migrated on load) and shown in
  the Bag. A Rewards card under the run banner shows what was given.
- A run that ends before it is cleared gives no completion reward.
- `RewardService`, `RewardRules`, `InventoryService:GrantMaterials`, `DungeonService.RunCleared`
  and `DungeonService:GetRun`.
- 25 new unit tests (207 in total).
- `docs/tests/P3a-M4.md`: test checklist (Thai).

### Added: P3a-M3 D Rank boss
- The Boss Arena now holds the Hollow Warden: 700 HP, 150 EXP, larger than a Grunt, never
  respawns.
- Three telegraphed attacks, each with a red area on the ground first: Cleave (box in front),
  Slam (circle around it) and Charge (long strip, then it dashes along it and stops before
  walls and doors). It does not repeat an attack when another one fits.
- The boss wakes only when a player is well inside the arena; the way back is then sealed so
  the fight cannot be reset. Defeating it clears the run and reopens the arena.
- Boss health bar under the run banner.
- 10 new unit tests (182 in total).
- `docs/tests/P3a-M3.md`: test checklist (Thai).

### Added: P3a-M2 Fixed graybox layout
- The D Rank dungeon now has four rooms: Entry, Hall (2 Grunts), Barracks (4 Grunts) and the
  Boss Arena (the boss arrived in P3a-M3).
- A room with enemies is sealed by a red door that sinks into the floor when the last enemy
  in the room is defeated (counted on the server, exactly once).
- When every room is cleared the run is cleared: an exit portal appears in the last room and
  the Gate closes after 60 seconds.
- The run banner shows the room to clear (`Hall (2/4)`) and the enemies left in it.
- 6 new unit tests (172 in total).
- `docs/tests/P3a-M2.md`: test checklist (Thai).

### Added: P3a-M1 Gate and dungeon session
- A D Rank Gate in the test arena (purple portal). Hold F (gamepad D-pad left) to enter; a
  card shows the required Power and your own.
- `DungeonService`: the server checks every entry (rate limit, data loaded, not already in a
  run, alive, distance, a 3 s cooldown, Power, a free area), builds a separate graybox area
  for the run, streams it to the player and moves them in with full HP and mana.
- Each run has its own `ContextId`; its enemies (`EnemyService:SpawnEnemy`) never respawn and
  are removed with the run. A run ends exactly once: exit portal, death, leaving the game or
  the 15-minute limit. Living players return to the Gate.
- Run banner at the top of the screen: dungeon name, enemies left, time left.
- `RankConfig`, `DungeonConfig`, pure `DungeonRules`, `DungeonBuilder`.
- 15 new unit tests (166 in total).
- `docs/tests/P3a-M1.md`: test checklist (Thai).

### Added: P2-M6 Phase 2 review (draft)
- `docs/PHASE2_REVIEW.md`: what Phase 2 built, what was verified without Studio, known
  limits, and a proposed Phase 3a plan (to confirm after the test results).
- `docs/tests/P2-M6.md`: data-loss and duplication tests in the published VOIDRA Dev (Thai).

### Added: P2-M5 Server-side Power
- `PowerService` calculates Power from level, spent attribute points and equipment
  (`PowerRules`, weights in `ProgressionConfig.Power`) and keeps it in the `Power` player
  attribute. A new character has 100, the D Gate minimum.
- Power shown on the HUD (left of the level) and in the character screen.
- 4 new unit tests (151 in total).
- `docs/tests/P2-M5.md`: test checklist (Thai).

### Added: P2-M4 Inventory and equipment basics
- Bag screen (`InventoryController`, `Hud/InventoryPanel`): a "Bag" button above "Stats",
  or key B / D-pad right; shows equipped items, Attack / Defense totals and the item list
  with Equip and Remove.
- `InventoryService`: items in the player profile, equip / unequip through the
  `InventoryRequest` remote (checked on the server), the owner's list sent through
  `PlayerStateSync`; server-only `GrantItem` and `ClearItems` for testing.
- Weapon Attack is added to sword hits; armor Defense is taken off enemy hits (at least 1).
- `ItemConfig` with four starting items; pure, Lune-tested `InventoryRules`.
- `ProfileSchema` checks saved items and equipment.
- `Hud/Windows`: the character screen and the bag close each other.
- 15 new unit tests (147 in total).
- `docs/tests/P2-M4.md`: test checklist (Thai).

### Added: P2-M3 Attributes and stat points
- Character screen (`StatsController`, `Hud/StatsPanel`): a "Stats" button on the right
  edge (with the number of unspent points) or key C / D-pad down opens it; `+` spends one
  point.
- `AttributeRequest` remote, checked on the server by `ProgressionService`.
- Effects: STR +3% sword damage, VIT +5 max HP, AGI −2% dodge cooldown (max −25%),
  INT +3% skill damage per point. Saved with the profile; saved points are checked
  against the level when a profile loads.
- `AttributeRules` (pure, Lune-tested) and `CombatConfig.PlayerHealth`.
- Server-only `ProgressionService:ResetAttributes` for testing.
- 16 new unit tests (132 in total).
- `docs/tests/P2-M3.md`: test checklist (Thai).

### Changed
- HP bar also updates when max HP changes; the Dodge cooldown shown and predicted
  follows AGI.
- `ToggleStats` added to the input actions (M2 checklist table updated).
- SETUP Test 1 and the Explorer list match the current 8 client modules.

### Added: P2-M2 EXP and levels 1–10
- `ProgressionService`: defeating an enemy gives its EXP once to every
  player who damaged it in that fight; levels 1–10 with carry-over; each
  level gives 3 stat points and +5 max mana and refills mana. Level, EXP
  and stat points are saved in the player profile.
- `ProgressionConfig` (EXP curve) and the pure `LevelRules` module.
- `EnemyConfig.ExpReward`: Grunt 40, training dummies 0.
- `EnemyService.EnemyDefeated` signal with the players who took part.
- HUD shows level, EXP text and bar, `+EXP` and `Level up!`.
- 10 new unit tests (116 in total).
- `docs/tests/P2-M2.md`: test checklist (Thai).

### Fixed
- `docs/SETUP.md` Test 1 listed the start order from M3; it now matches
  the current 4 server modules and 7 client modules.

### Added: P2-M1 Player data (Phase 2 starts)
- `PlayerDataService`: loads each player's profile with a session lock,
  autosaves every 60 s, saves on leave and on server close; a second
  server cannot open a profile that is in use.
- Pure, Lune-tested modules: `ProfileSchema` (profile v1, repairs,
  migrations), `SessionLock`, `ProfileSession` (retries), and
  `MemoryStore` (Studio without DataStore access, tests).
- 31 new unit tests (106 in total).
- `docs/tests/P2-M1.md`: test checklist (Thai).
- GDD v0.5.0: session-lock decision (§14.7) and Phase 2 milestones
  (§17.3).

### Added: animation support (M8)
- `Shared.Config.AnimationConfig`: asset ids for Attack1–3, Dodge and
  SpinSlash (0 = not uploaded yet, nothing plays).
- `AnimationController`: loads the animations for the player's own R15
  character and plays them; Roblox shows them to other players.
  `CombatController` plays them when an attack, dodge or skill starts.
- Lune test that checks the id table (75 tests pass).
- `docs/ANIMATIONS.md`: how to make, publish (under the Group) and plug
  in the animations, with a test checklist (Thai).

### Changed
- Experience owner decided: a Roblox Group. `docs/SETUP.md` §1.5 now
  creates the Group (with 2-Step Verification first) and publishes
  `VOIDRA Dev` under it. GDD v0.4.9.

### Added: M8 draft
- `docs/PHASE1_REVIEW.md`: Phase 1 acceptance checklist mapped to the
  tests, what was verified without Studio, architecture as built, known
  limits with proposed priorities, and a proposed Phase 2 plan (to be
  confirmed after the developer's test results).

### Added: M7 Multiplayer smoke test
- Players have a `ContextId` attribute set by the server (GDD §14.5).
  Combat, enemy AI and target lock use the player's context; target
  lock is released when it changes.
- `PlayerCombatState.getContext` with Lune tests.
- `docs/tests/M7.md`: multiplayer test checklist (Thai) for Studio's
  Clients and Servers test with 2–3 players.

### Added: M6 Dodge, Spin Slash, mana, HUD bars
- Dodge: a short dash in the move direction (backwards when standing
  still) with a brief server-owned invulnerability window and a 1 s
  cooldown; dodging ends the current combo.
- Skill 1, Spin Slash: hits every enemy within 10 studs for 25, costs
  30 mana, 6 s cooldown.
- Mana (100, +5 per second) and cooldowns are kept on the server and
  shown to the client through player attributes.
- `ServerModules.PlayerCombatState` (i-frames, mana) with Lune tests.
- Grunt hits that land during a dodge's invulnerability do no damage
  and show "Dodged!".
- HUD: `Hud.StatusBars` (HP bar, mana bar, Dodge and Skill cooldown
  slots) at the bottom centre; Roblox's own health bar is hidden.
- `docs/tests/M6.md`: M6 test checklist (Thai).

### Changed
- `docs/tests/M1.md`–`M5.md`: notes for testing on the latest code
  (buttons that now work, the HP bar's new place). M3 exploit test 6.13
  now checks `Dodge` with a target (`UnexpectedTarget`).

### Added: M5 Enemy AI (one enemy)
- Grunt enemy spawned from the red marker in the TestArena: notices
  visible players, chases, telegraphs with a red ground area, attacks
  players in the area, recovers, returns home when the player escapes
  (healed on arrival), is defeated exactly once, and respawns.
- `ServerModules.EnemyBrain` (pure state machine, Lune-tested) and
  `ServerModules.EnemyFactory` (graybox models, health display, alert).
- `EnemyService` rewritten around one central AI loop; enemies are
  server-owned (`SetNetworkOwner(nil)`).
- `EnemyConfig.Grunt` and AI settings.
- `docs/tests/M5.md`: M5 test checklist (Thai).

### Added: M4 Soft target lock
- `Shared.Combat.TargetSelection`: pure rules for picking, cycling and
  releasing a target, with Lune tests.
- `TargetLockController`: Lock Target and Cycle Target; the character
  faces the locked enemy; automatic release when the target is defeated,
  too far, hidden behind a wall, or gone; released on respawn.
- `CombatConfig.Lock` values; `CombatController` sends the locked
  target's id as the aim hint.
- HUD: target indicator (outline and marker) and lock messages.
- `docs/tests/M4.md`: M4 test checklist (Thai).

### Added: M3 Server combat core + training dummy
- `Shared.Net.Remotes`: the list of RemoteEvents; the server creates
  `ReplicatedStorage.Remotes` (`CombatAction`, `CombatFeedback`) at startup.
- `Shared.Util.Validate`, `Shared.Combat.ComboRules`,
  `Shared.Config.CombatConfig`, `Shared.Config.EnemyConfig`.
- `ServerScriptService.ServerModules`: `RateLimiter` (token bucket),
  `CombatantRegistry`, `TargetValidator`, `HitQuery`.
- `CombatService`: server-validated 3-hit sword combo with server-side
  hit detection; every rejected request deals no damage and is logged.
- `EnemyService`: training dummies with server-owned health bars; a
  dummy in another context for exploit testing.
- `CombatController`: BasicAttack with a 0.2 s input buffer and a swing
  preview; `HudController` shows server-confirmed damage numbers.
- Bootstrap starts `EnemyService` before `CombatService`.
- Lune tests for Validate, ComboRules and RateLimiter;
  `tools/gen_test_arena.py` (arena generator) added to the repository.
- `docs/tests/M3.md`: M3 test checklist with exploit tests (Thai).

### Added: M2 Input abstraction + touch controls
- `Shared.Config.InputConfig`: actions (BasicAttack, Dodge, Skill1,
  LockTarget, CycleTarget), keyboard/mouse and controller bindings, touch
  button layout. Bindings are listed in GDD §7.7.
- `InputController`: reads keyboard, mouse and controller with
  `UserInputService` (ignores input already used by chat or UI) and
  sends every input path through one `Trigger()`. Controllers own an
  action with `BindAction()`; others listen to `ActionTriggered`.
- `TouchControlsController`: on-screen buttons in the bottom-right
  corner, shown only while the player uses touch, smaller on small
  screens.
- `HudController`: message line for unavailable actions and a
  Studio-only input debug panel.
- `Shared.Util.Signal`, `Shared.Util.ActionBindings`, and Lune unit
  tests in `tests/`. Lune 0.11.2 added to `rokit.toml`.
- `docs/tests/M2.md`: M2 test checklist (Thai).

### Added: M1 Test arena, movement, camera
- `Workspace.TestArena`: graybox arena built by Rojo from
  `src/world/TestArena.model.json` (walls, corridor with low ceiling,
  obstacles, ramp, jump step, spawn markers for dummies and an enemy).
- `Shared.Config.CameraConfig` and `CameraController`: zoom limits 6–22
  studs, lifted camera focus, re-applied after respawn.
- `StarterCharacterScripts.Health`: empty script that turns off Roblox's
  default HP regeneration.
- `ClientBootstrap` waits for the game to finish loading before starting
  controllers.
- `docs/tests/M1.md`: M1 test checklist (Thai).

### Added: M0 Project foundation
- Rojo project mapping `src/shared` → `ReplicatedStorage.Shared`,
  `src/server` → `ServerScriptService`,
  `src/client` → `StarterPlayer.StarterPlayerScripts`.
- `rokit.toml` pinning Rojo 7.7.1, selene 0.33.0, StyLua 2.6.0.
- `selene.toml` (Roblox std), `stylua.toml`, `.gitignore` (place files,
  secrets, OS files), `.gitattributes` (LF line endings).
- `Shared.Util.Loader`: requires modules in a fixed order, runs `Init()`
  on all, then `Start()` on all, logs each step, and warns about modules
  that are not in the start list.
- `ServerScriptService.Bootstrap` with placeholder `CombatService` and
  `EnemyService`.
- `StarterPlayerScripts.ClientBootstrap` with placeholder
  `InputController`, `TouchControlsController`, `CameraController`,
  `TargetLockController`, `CombatController`, `HudController`.
- `docs/SETUP.md`: beginner setup and M0 test guide (Thai).
- `docs/TASKS.md` and this changelog.

### Docs
- GDD v0.4.1 at `docs/GDD.md`.
