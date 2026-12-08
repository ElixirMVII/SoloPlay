# VOIDRA: Rank Zero

A multiplayer action RPG for Roblox: hunters, Gates, dungeons, and
Monster Cores. Hobby project, work in progress.

| Document | What it is |
|---|---|
| [docs/SETUP.md](docs/SETUP.md) | Setup and test guide for the developer (Thai) |
| [docs/GDD.md](docs/GDD.md) | Game Design Document: the project baseline |
| [docs/TASKS.md](docs/TASKS.md) | Current milestone status |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | What changed |

## Code layout (Rojo)

| Folder | Roblox location |
|---|---|
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/server/` | `ServerScriptService` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts` |

Tools are pinned in `rokit.toml`: run `rokit install`, then `rojo serve`.
