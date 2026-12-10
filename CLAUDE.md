# CLAUDE.md: notes for Claude sessions

VOIDRA: Rank Zero is a hobby Roblox multiplayer action RPG, built with Rojo
and Git. `docs/GDD.md` is the project baseline, and its §1 is the full working
agreement: read §1 first. This file is the short version, plus the checks to
run before every commit.

## Working agreement (short)

- Talk to the developer in **Thai**. Code, identifiers, file names and code
  comments are in **English**.
- The developer is a beginner. For every script give:
  - the exact Roblox path (e.g. `ServerScriptService.Services.QuestService`)
    and the matching Rojo file;
  - setup steps;
  - a Thai test checklist in `docs/tests/<milestone>.md`.
- One commit per milestone. Each milestone also updates:
  - `docs/CHANGELOG.md`;
  - `docs/TASKS.md`;
  - `docs/GDD.md`: bump "Document version", add a §23 entry, and update
    §1.3 when a phase changes.
- Server authority: never trust the client. Validate every remote payload
  (`src/shared/Util/Validate.luau`) and rate-limit remotes.
- Don't invent Roblox APIs. Check every new name with `tools/api_check.py`.
- No third-party game packages.
- Keep pure logic in modules (`src/shared/...` or
  `src/server/ServerModules/`) and give it Lune tests in `tests/`.
- All names of places, enemies, bosses, Cores and quests are placeholders.
- The developer has given a standing instruction for when they are away and
  a decision is needed:
  1. Choose the recommended option.
  2. Record it in the GDD.
  3. Keep going. Skip Studio tests; the developer runs them later.
- Don't add major features that are not in the GDD. Suggest them instead.

## Layout

| Folder | Roblox location |
|---|---|
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/server/` | `ServerScriptService` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts` |
| `src/character/` | `StarterPlayer.StarterCharacterScripts` |
| `src/world/` | `Workspace.TestArena` and `Workspace.Overworld` (graybox maps) |

- Start order:
  - Server services start in the order listed in
    `src/server/Bootstrap.server.luau`.
  - Client controllers start in the order listed in
    `src/client/ClientBootstrap.client.luau`.
  - A new service or controller goes into that list and into the lists in
    `docs/SETUP.md`.
- `src/world/Overworld.model.json` is generated: don't edit it by hand.
  1. Edit `tools/gen_overworld.py`.
  2. Run `python3 tools/gen_overworld.py src/world/Overworld.model.json`.
- Player data uses profile version 6 (`ProfileSchema.CURRENT_VERSION`; check that file,
  it is the source of truth).
  - Once-ever events (tutorial, rewards, quest steps) use profile `Flags`.
  - Set the flag and grant the reward in one step that does not yield.
  - A schema change needs a version bump, a migration and tests.

## Checks (before every commit)

```
stylua src tests
bash tools/check.sh
```

`tools/check.sh` runs these steps; the last line must be
`== all checks passed`.

1. rojo build
2. stylua --check
3. selene with the Roblox standard library
4. every Lune test

Tools are pinned in `rokit.toml` (`rokit install`).

- selene needs `roblox.yml`, which is gitignored. See the header of
  `tools/check.sh` for how to create it or point to it with
  `SELENE_STD_DIR`.
- Check Roblox API names:
  `python3 -I tools/api_check.py Workspace.Raycast Enum.RaycastFilterType.Exclude`.
  It needs the API dump in `build/`; the download command is at the top of
  the script.
- Cloud sessions have no Luau type checker (luau-lsp cannot be downloaded
  there). Read types carefully, and run luau-lsp where it is installed.

## Security (this repository is PUBLIC)

### Never commit

- Roblox cookies (`.ROBLOSECURITY`).
- Open Cloud API keys, tokens, passwords and private keys.
- Webhook URLs.
- `.env` files.
- Personal details of the developer or of testers: real names, email
  addresses, Roblox usernames, display names, UserIds.
  - In docs and test notes, write "the developer" or "Player1".
  - Output logs and screenshots the developer pastes often contain their
    Roblox name and UserId. Don't copy those into the repository.

### Scan the staged diff before every commit

```
git diff --cached | grep -inE "(api[_-]?key|secret|token|password|passwd|cookie|ROBLOSECURITY|webhook|discord\.com/api|bearer |@gmail|@hotmail|@outlook|private[_-]?key|BEGIN [A-Z ]*KEY)"
```

These matches are harmless and expected:

- `gainToken`, `pendingToken`, `messageToken`;
- the revive tokens in `ReviveService`;
- `DownToken` in `BotService`;
- "token bucket" (`RateLimiter`);
- the word "secrets" in the docs.

Anything else: stop and check before committing.

If the developer's Roblox name or UserId came up in the conversation, also
grep the staged diff for them. Never write them, or a pattern that contains
them, into any file in this repository.

### If something private was pushed

Tell the developer at once, in Thai. The history is public: the fix is to
rotate the secret and rewrite history, not just to delete the file.

### API keys

API keys (e.g. Roblox Open Cloud) are never pasted in chat or stored in the
repository. Cloud sessions use the environment's network secrets.

## Other AI agents

- Codex and Antigravity read `AGENTS.md`, which points them to this file.
  Gemini CLI reads `GEMINI.md`, which imports `AGENTS.md`.
- Claude Code is the main agent: it writes milestones, runs Studio tests,
  commits and pushes. The others review and answer questions, read only.
- Only one agent edits files at a time. Before editing, check that
  `git status` is clean; if another agent left changes, ask the developer.
- Review notes from other agents are suggestions: check them before acting.
- Setup guide: `docs/CLAUDE_TOOLS_SETUP.md` sections 8–10.

## Git

- Push only to the branch the session was told to use.
- No pull requests unless the developer asks.
- Commit message: `<Milestone>: <summary>`, e.g. `P4-M7: Main quests 1-3 (QuestService)`.

## Roblox Studio (when an MCP connection to Studio is available)

- Work only in the development test place. Never in a published live place,
  and never publish.
- To change or inspect the running game, use `game.ServerStorage.DevCommands`
  (`docs/tests/DEV_COMMANDS.md`), not `require(...)` from the Command Bar: the
  Command Bar may get its own copy of a module.
- Prefer play tests and reading the Output. Ask before running code that
  changes the place, saved data or DataStores.
  - In Studio, `PlayerDataService` saves to the place's real DataStore when
    "Enable Studio Access to API Services" is on.
  - It uses an in-memory store when that setting is off, or when the place
    was never published.
- Report results against the checklist in `docs/tests/`, in Thai.
