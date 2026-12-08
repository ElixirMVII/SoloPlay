# Changelog

Notable changes to VOIDRA, newest first. Design changes are listed in
[GDD.md](GDD.md) §23.

## Unreleased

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
