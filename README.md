# VOIDRA: Rank Zero

A multiplayer action RPG for Roblox: hunters, Gates, dungeons, and
Monster Cores. Hobby project, work in progress.

| Document | What it is |
|---|---|
| [docs/SETUP.md](docs/SETUP.md) | Setup and test guide for the developer (Thai) |
| [docs/GDD.md](docs/GDD.md) | Game Design Document: the project baseline |
| [docs/TASKS.md](docs/TASKS.md) | Current milestone status |
| [docs/tests/](docs/tests/) | Test checklist for each milestone (Thai) |
| [tests/](tests/) | Lune unit tests for pure logic (`lune run tests/<name>.spec.luau`) |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | What changed |
| [docs/PHASE1_REVIEW.md](docs/PHASE1_REVIEW.md) | Phase 1 review (M8) and proposed Phase 2 plan (draft) |
| [docs/ANIMATIONS.md](docs/ANIMATIONS.md) | How to make and add combat animations (Thai) |
| [docs/CLAUDE_TOOLS_SETUP.md](docs/CLAUDE_TOOLS_SETUP.md) | Tools to connect to Claude (Claude Code, Studio MCP, ...) and how to set them up (Thai) |

## Code layout (Rojo)

| Folder | Roblox location |
|---|---|
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/server/` | `ServerScriptService` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts` |
| `src/character/` | `StarterPlayer.StarterCharacterScripts` |
| `src/world/` | `Workspace.TestArena` and `Workspace.Overworld` (graybox maps) |

Not synced to Roblox: `tests/` (Lune unit tests) and `tools/` (helper scripts).

Tools are pinned in `rokit.toml`: run `rokit install`, then `rojo serve`.

Run every offline check (Rojo build, StyLua, selene, Lune tests) with
`bash tools/check.sh`. Notes for Claude sessions are in [CLAUDE.md](CLAUDE.md).
