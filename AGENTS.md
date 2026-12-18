# Z-City Turkish — agent guide

Fork of [uzelezz123/Z-City](https://github.com/uzelezz123/Z-City) (AGPL-3.0), a Garry's Mod addon + gamemode
(~220k lines of GLua). Goal of this fork: a more stable, faster, safer Z-City with full Turkish localization.
`upstream` remote = original repo, `origin` = jurvichan/zcity-turkish.

## Layout

- `gamemodes/zcity/gamemode/` — gamemode core, `libraries/` (round system, RTV, experience, guilt, loot), `modes/` (one dir per game mode)
- `lua/homigrad/` — the homigrad framework: organism (medical sim), playerclass, equipment, movement, HUD, admin, anti-cheat
- `lua/weapons/`, `lua/entities/`, `lua/effects/` — SWEPs (`homigrad_base`), SENTs, effects
- **Vendored third-party — do not edit:** `lua/glide/`, `lua/entities/*glide*`, `lua/wos/`, `lua/includes/modules/`, `lua/bin/`, `data_static/glide/`, anything named in a `*_source.txt` file

## Rules for every change

1. **Stay in your lane.** Work is split by directory ownership (see your task spec). Never edit files outside the paths you own;
   if another lane's file needs a change, open a GitHub issue on `jurvichan/zcity-turkish` describing it and mention it in your report.
2. **No behaviour regressions.** Nobody can run the game in this environment, so prefer small, obviously-correct changes
   over rewrites. Do not change gameplay balance, net message names, or public function/hook names.
3. **Lint what you touch.** `glualint` is on PATH. Every file you changed must have no *new* syntax errors:
   `glualint lint <file>`. GLua syntax (`!=`, `&&`, `||`, `!`, `continue`, `//` and `/* */` comments) is valid — keep the file's existing style.
4. **File prefixes matter:** `sv_` server only, `cl_` client only, `sh_` shared. Respect realm (`SERVER`/`CLIENT`) and
   `AddCSLuaFile`. Never trust the client: every `net.Receive` on the server must validate sender, types, ranges and rate.
5. **Commits:** small, focused, English imperative subject, one logical change each. Keep AGPL-3.0 headers/credits intact.
6. **Deliverable:** push your branch to `origin` and open a PR against `main` with `gh pr create` (Turkish or English body:
   what changed, why, what could not be verified in-game). **Do not merge.** The coordinator reviews and merges.

## Localization contract (i18n)

All lanes code against this API; the `i18n-core` lane implements it. Do not invent another mechanism.

```lua
hg.L("lane.some_key")              -- translated string for the active language
hg.L("lane.kill_msg", name, dmg)   -- extra args go through string.format
hg.Lang.Add("tr", { ["lane.some_key"] = "..." })   -- register phrases (merges)
```

- Lookup order: active language → `en` → the key itself. `hg.L` never errors and never returns nil.
- Phrase files live in `lua/homigrad/lang/<code>/<lane>.lua` (`en` and `tr`), one file per lane, loaded shared by the core loader.
  Each lane creates and owns only its own `<lane>.lua` pair.
- Keys are `lane.snake_case`. `en` holds the original English text verbatim; `tr` holds natural, idiomatic Turkish
  (gamer register, proper Turkish characters, files saved as UTF-8 without BOM).
- Only wrap **user-facing** text (HUD, menus, chat/notify messages, hints, weapon/entity `PrintName`). Never wrap net message
  names, hook names, convar/command names, class names, log/console debug text or anything compared in code.
- Text built on the server and sent to clients: use `hg.LPhrase(key, ...)`, which each client translates into its own language.
  It works with `ply:Notify(hg.LPhrase("organism.bleed", limb), 6, "bleed")`, `ply:zChatPrint(color, hg.LPhrase(...))` and the
  shortcut `ply:ChatPrintL("mode.round_start", minutes)`. Plain `hg.L` on the server gives the server default language.
- Languages: server convar `hg_language` (default `tr`), client override `hg_language_client` (`auto` = follow server).
  `hg.Lang.Get([ply])`, `hg.Lang.Set(code)`, hook `HG_LanguageChanged(new, old)` to rebuild open UI.
- `hg.L` only runs `string.format` when extra args are passed, so a phrase used without args may contain a literal `%`.
- CI runs `python tools/check_lang.py` (en/tr key parity, lane prefix, UTF-8, matching placeholders); run it before pushing.
- If a call site can run before the language library loads, guard it: `(hg and hg.L and hg.L(k)) or "English fallback"`.
