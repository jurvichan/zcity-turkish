# Server input audit: net messages, console commands, client-triggered hooks

Scope: every server-side `net.Receive`, every `concommand.Add` a client can run, and the hooks a client
can trigger (chat, properties, spawn/noclip/physgun hooks) in `lua/` and `gamemodes/`. Vendored code
(`lua/glide/`, `lua/wos/`, `lua/includes/modules/`, `lua/bin/`) is out of scope.

Audit base: `main` at the time of writing (after PRs #13, #14, #19, #20, #21, #24, #25, #26 were merged),
plus the open player-ui PR #27. Line numbers refer to that state of `main`.

This is a defensive document: it names the missing check and the fix, never a way to abuse it.

## Severity scale

| Severity | What a malicious client could do |
|---|---|
| critical | run code or admin actions as someone else, take over the server, corrupt persistent data at will |
| high | give itself items, money, points or roles; break the economy or the round for everyone |
| medium | lag or flood the server or other players, bypass a gameplay or anti-exploit check, spam the database |
| low | trigger Lua errors, small information leaks, admin-only input that is not validated |

## Summary

| Severity | Found | Fixed on `main` by its lane | Fixed in this PR | In open PR #27 | Open (issue filed) |
|---|---|---|---|---|---|
| critical | 0 | 0 | 0 | 0 | 0 |
| high | 2 | 2 | 0 | 0 | 0 |
| medium | 14 | 6 | 2 | 1 | 5 |
| low | 29 | 10 | 11 | 1 | 7 |
| **total** | **45** | **18** | **13** | **2** | **12** |

No critical finding: no handler lets a client run Lua, execute console commands on the server or act
with admin rights. Admin-only receivers (`AdminSetGameMode`, `AdminSetGameQueue`, the admin context menu,
`zc_*` chat commands, `ulx` commands) all check `IsAdmin`/`IsSuperAdmin` or the ULX access string.

### High findings (both already fixed by their lanes)

1. `gamemodes/zcity/gamemode/modes/defense/sv_defense_support.lua:589` `defense_commander_purchase` (modes-b):
   the purchase quantity came from the client without a type or range check, so a negative or non-numeric
   quantity changed the cost calculation. Fixed in #13: quantity is floored, NaN-checked and clamped to 1..10.
2. `gamemodes/zcity/gamemode/modes/tdm/sv_tdm.lua:188` `tdm_buyitem` (modes-a): the attachment field was
   not checked against the item's allowed attachments or its type, the sender's alive state was not checked
   and a failed `Give` was indexed. Fixed in #24: strict message length, alive check, cooldown, attachment
   must be listed in `item.Attachments`, `IsValid(ent)`.

## Findings

Status: **fixed #N** = merged lane PR, **this PR** = fixed here, **PR #27** = fixed in the open player-ui PR,
**issue** = still open, see the lane issue linked at the end.

### Medium

| # | Location | Handler | What it does | Missing check (before) | Lane | Status |
|---|---|---|---|---|---|---|
| M1 | `lua/entities/bomb/init.lua:46` | `bomb_enter` | enters the bomb keypad code | stale `ply.bomb` not `IsValid`-checked, no distance or alive check, unbounded string, no rate limit | entities | fixed #26 |
| M2 | `lua/homigrad/libraries/core/sh_netsream2.lua:90` | `NetStreamDS` | netstream data receiver | no rate limit; the client-sent length is trusted and `pon.decode` runs on up to 64 KB of client data for every message | unowned | issue |
| M3 | `lua/homigrad/libraries/pointshop/sv_pointshop.lua:261` | `hg_pointshop_net` | point shop RPC (`NET_<name>`) | 0.01 s "cooldown" is no limit; every buy runs MySQL queries; `NET_BuyItem` indexes `Items[uid].ISDONATE` before the nil check; `uid` not type-checked; `net.ReadTable` from the client; check-then-async-charge allows racing double requests | unowned | issue |
| M4 | `lua/homigrad/new_appearance/sv_init.lua:157` | `Get_Appearance` | client answers the server's appearance request | pending-request flag never cleared, so the reply can be resent at any time; no rate limit | player-ui | PR #27 |
| M5 | `lua/homigrad/phys_bullets/sv_plugin.lua:93` | `HG.Plugin[bullet](CreateBullet)` | client asks for a bullet's full sync | cooldown was commented out: one tiny request triggers a large reply (amplification) | weapons | fixed #21 |
| M6 | `lua/homigrad/sh_ammostuff.lua:3496` | `drop_ammo` | drops an ammo box | count is read with `net.ReadFloat`; NaN passes both `cnt < 1` and `haveammo - cnt < 0`, so a box with a NaN count is created and the ammo counter is set to NaN | weapons | issue |
| M7 | `lua/homigrad/sv_equipment.lua:34` | `hg_drop_equipment` | drops worn armor/equipment | `ply.organism` nil, no alive check, no rate limit (spawns an entity per call) | entities | fixed #26 |
| M8 | `lua/homigrad/zchat/sh_chat.lua:223` | `zChatMessage` | custom chat input, runs `PlayerSay` | no rate limit: bypasses the engine's chat flood protection, every message is broadcast | i18n-core | issue |
| M9 | `lua/homigrad/zchat/sh_chat.lua:279` | `zChatTyping` | typing indicator | no rate limit and no "value changed" check: every message is a networked var update to all clients | i18n-core | issue |
| M10 | `gamemodes/zcity/gamemode/init.lua:408` | `ZB_SpecMode` | join/leave spectators | no rate limit; each toggle prints to all players and switches team | gm-core | fixed #14 |
| M11 | `gamemodes/zcity/gamemode/libraries/experience/sh_util.lua:172` | `get_svPData` | reads a player stat | called `ent["Get" .. clientString]` on any entity: arbitrary `Get*` method call, no entity check | gm-core | fixed #14 |
| M12 | `gamemodes/zcity/gamemode/modes/eventhandler/sv_event.lua:274` | `event_loot_add` | eventers add loot entries | class and weight not validated, table size unbounded, saved to disk | modes-b | fixed #13 |
| M13 | `lua/homigrad/abnormalty_detection/sv_help.lua:155` | `Abnormalties(SendOpenedPage)` | marks a help page as read | no rate limit; while the player's data is not loaded each message started a MySQL query | security | this PR |
| M14 | `lua/homigrad/sv_util.lua:334` | `LookAway` | client reports look angles; beyond the limits the server breaks the neck (anti-exploit) | NaN or infinite angles passed every comparison, so the check could be skipped | security | this PR |

### Low

| # | Location | Handler | Missing check (before) | Lane | Status |
|---|---|---|---|---|---|
| L1 | `lua/homigrad/new_appearance/sv_init.lua:165` | `OnlyGet_Appearance` | raw client table stored (validated later), no rate limit | player-ui | PR #27 |
| L2 | `lua/homigrad/sh_vehicles.lua:109` | `SendVehicleRagBlacklist` | no rate limit, server replies with the whole list each time | unowned | issue |
| L3 | `lua/homigrad/dynamic_anims_util/animations/legkick/sv_legkick.lua:237` | `hg_kick` (concommand) | no `IsValid(ply)`: errors when run from the server console | unowned | issue |
| L4 | `lua/weapons/homigrad_base/shared.lua:704` | `resettinnitus` | reads a player from the message, so a client can reset another player's tinnitus | weapons | issue |
| L5 | `lua/weapons/homigrad_base/sh_attachment.lua:399` | `hmcd_togglelaser` (concommand) | no rate limit, every call is a `net.Broadcast` and a sound | weapons | issue |
| L6 | `lua/weapons/weapon_revolver2.lua:281` | `hg_insertbullet` (concommand) | drum index not validated (nil / out of range index errors), no `IsValid(ply)` | weapons | issue |
| L7 | `lua/weapons/homigrad_base/sh_options.lua:49` | `unload_ammo` | weapon field written before `IsValid` | weapons | fixed #21 |
| L8 | `lua/weapons/homigrad_base/sh_options.lua:125` | `change_posture` | posture index unbounded, broadcast without cooldown | weapons | fixed #21 |
| L9 | `lua/weapons/homigrad_base/sv_attachment.lua:22` | `ZB_AttachAdd` | `GetNWFloat` on the weapon before `IsValid` | weapons | fixed #21 |
| L10 | `lua/weapons/homigrad_base/sv_attachment.lua:213` | `ZB_AttachDrop` | no alive check, no rate limit, unbounded string | weapons | fixed #21 |
| L11 | `lua/weapons/homigrad_base/sv_reload.lua:74` | `hg_reloadfloorweapon` (concommand) | `not IsValid(ply) and not ply:Alive()` logic error, organism nil | weapons | fixed #21 |
| L12 | `gamemodes/zcity/gamemode/libraries/experience/sv_experience.lua:221` | `zb_xp_get` | target not validated, no rate limit | gm-core | fixed #14 |
| L13 | `gamemodes/zcity/gamemode/libraries/guilt/sv_guilt.lua:434` | `forgive_player` | target not checked to be a player | gm-core | fixed #14 |
| L14 | `gamemodes/zcity/gamemode/libraries/guilt/sv_guilt.lua:407` | `hg_setkarma` (concommand, admin) | target lookup could be nil, wrong player's value updated | gm-core | fixed #14 |
| L15 | `gamemodes/zcity/gamemode/libraries/sv_roundsystem.lua:662`, `:719` | `AdminSetGameMode`, `AdminSetGameQueue` (admin) | mode key and queue entries not checked against the registered modes; queue table size unbounded | gm-core | issue |
| L16 | `gamemodes/zcity/gamemode/modes/hl2dm/sv_hl2dm.lua:240` | `ZB_RequestAirStrike` | no alive check, no rate limit | modes-a | fixed #24 |
| L17 | `gamemodes/zcity/gamemode/modes/homicide/sv_professions_abilities.lua:73` | `hg_create_pipebomb` (concommand) | `hg.ammotypeshuy[name]` indexed without a nil check (errors for ammo types not in the table) | modes-a | issue |
| L18 | `lua/homigrad/organism/tier_1/sv_organism.lua:803` | `hg_fixdislocation` (concommand) | arguments not validated, organism nil | organism | fixed #25 |
| L19 | `lua/homigrad/sv_util.lua` | `hg_dropflashlight`, `hg_dropsling`, `hg_dropkastet` | errors without organism or inventory, or from the server console | security | this PR |
| L20 | `lua/homigrad/sv_util.lua` | `KeyPress` relay to `ZB_KeyDown2` | `ply.organism` indexed without nil check | security | this PR |
| L21 | `lua/homigrad/sv_comunication.lua` | `ChatWhisper`, voice/chat range hooks | `IsValid` and organism nil checks missing (errors on every voice tick) | security | this PR |
| L22 | `lua/homigrad/sv_commands.lua:27` | `COMMAND_GETACCES` | access level came only from the literal `admin`/`superadmin` group names, so ULX/CAMI groups that inherit admin got no access; invalid callers were not handled | security | this PR |
| L23 | `lua/homigrad/sv_commands.lua` | `HG_PlayerSay` command parser | every chat line was parsed as a command (first character stripped); name lookups used pattern `string.find` (a `[` in the argument raised an error); `!help` with an unknown name errored; one-word quoted arguments never closed | security | this PR |
| L24 | `lua/homigrad/sv_commands.lua` | `zc_setmodel`, `zc_setscale` | registered at access level 0 with an inner admin check; scale not validated (string, NaN, zero or huge values) | security | this PR |
| L25 | `gamemodes/zcity/gamemode/libraries/sv_admin_tools.lua` | `sendtospawn`, `give`, `respawn` chat commands | registered with access 0 (listed to everyone, relied on an inner `IsAdmin`); empty weapon class; NULL hands selected | security | this PR |
| L26 | `lua/homigrad/adminsystem/zmodules/sv_esp.lua` | admin ESP / admin mode | not revoked when an online player loses the rank | security | this PR |
| L27 | `lua/homigrad/admintools/sh_init.lua` | `hg_timer` (concommand, admin) | duration not converted to a number (string arithmetic error), unbounded, console rejected | security | this PR |
| L28 | `lua/homigrad/admintools/sh_player_properties.lua` | respawn properties (admin) | target not checked to be a valid player before `Respawn` | security | this PR |
| L29 | `gamemodes/zcity/gamemode/libraries/sh_ulxcommands.lua` | `ulx votemode` | errored from the server console; the player cooldown started before the vote was validated | security | this PR |

### Checked and OK

These receivers already validate sender, types, ranges and rate:
`ZB_request_fullupdate` (`libraries/core/sh_networking.lua:126`), `req_ach` (`achievements/sv_achievement.lua:163`),
`NI_SelectWeapon` (`new_inventory/sv_inventory.lua:3`), `ZC_PMS_*` (`playermodel_selector/sv_init.lua`, admin/sandbox gated),
`zmeyka_net` (`sh_snakestuff.lua:641`), `ply_take_item` (`sv_inventory.lua:428`), `choose_poison` (`weapon_traitor_poison4.lua:218`),
`ZB_ChooseSpecPly` (`init.lua:245`), `check_lightness` (`homicide_fear/core/sv_fear.lua:330`), the defense vote/support receivers,
`hg_phrase` and `hg_phrase_context` (`sv_phrases.lua:290`, `:450`, cooldown and state checked through the `HG_CanDoPhrase` hook),
`fake` (`fake/sv_input.lua:3`, cooldown set server-side in `hg.Fake`/`hg.FakeUp`).

Client-triggered hooks reviewed: `CanProperty` and every admin property `Filter` (admin-only, and each `Receive`
calls its own `Filter`), the `PlayerSpawn*` block hooks and `PlayerNoClip` (admin-only), `PhysgunPickup`,
`HG_PlayerSay` handlers (commands and abnormalties have per-player cooldowns).

## Admin system and anti-cheat review

**Admin commands.** Chat commands (`!zc_*`, `!give`, ...) go through `COMMAND_GETACCES`, now based on
`IsAdmin`/`IsSuperAdmin` (so ULX/CAMI inheritance works) with the server console treated as superadmin.
ULX commands use ULX access strings. Every admin property checks `ply:IsAdmin()` in `Filter`, and
`Receive` calls `Filter` again before acting, so a client sending the property net message directly is
still checked. Admin ESP and admin mode are now revoked within a second when the rank is lost.

**Anti-cheat.** The repo has no signature or behaviour based anti-cheat. `abnormalty_detection` is a
gameplay feature (the "Abnormalties" chat rituals), not a cheat detector, and its word lists in
`abnormalty_detection/langs/` are gameplay data, not a filter; they were not changed. The only
anti-exploit check is `LookAway` (head angle limits, enforced by breaking the neck): the client clamps the
view to the same ±55°/±45° limits, so normal play does not trigger it (no false positives found); the
NaN/inf bypass is fixed in this PR. `hg_sync` (kick on death, non-superadmins) is an opt-in server
convar and works as designed; its kick messages are now localized. Nothing in the code kicks or bans
automatically on a heuristic, and `hg.NetGuard.Flag` deliberately only logs.

**Remaining notes for the security lane (not changed, by design or needs a decision):**

- The `removeply` admin property calls `Remove()` on the player entity; `Kick` would be cleaner, but it is
  admin-only and changing it changes admin behaviour.
- The long Abnormalties help pages (`abnormalty_detection/sv_help.lua`, `cl_help.lua`) are still English:
  the ritual mechanics depend on English letters and words, so translating them needs a design decision.
- `ZB_KeyDown2` sends one PVS message per key press of every player; it is bounded by the client's key
  rate and not abusable beyond that, but could be merged into existing networking later.
- Many admin-only concommands outside this lane call `ply:IsAdmin()` without `IsValid(ply)` and error when
  run from the server console. Harmless, but worth an `IsValid` guard when those files are touched.

## Shared helper: `hg.NetGuard`

File: `lua/homigrad/adminsystem/sh_01_netguard.lua` (shared; server-only parts are behind `SERVER`).

Because `adminsystem/` is loaded after the top-level `lua/homigrad/*.lua` files, call `hg.NetGuard`
**inside** the receiver or command body (it is defined by the time any message arrives), or guard a
file-scope call with `if hg.NetGuard then ... end`.

### Rate limiting

```lua
-- token bucket per player and key: up to `burst` calls at once, one more every `interval` seconds
if not hg.NetGuard.Allow(ply, "my_message", 0.5, 2) then return end

hg.NetGuard.Reset(ply, "my_message")   -- forget one bucket (or all of the player's buckets without a key)
```

Buckets are weak-keyed by player and cleared on disconnect. `SysTime` is used, so the limit also holds
while the game is paused or time-scaled.

### Guarded receiver

```lua
hg.NetGuard.Receive("my_message", function(len, ply)
    -- ply is a valid player here, the message is within maxBytes and the rate limit passed
end, {
    interval = 0.5,   -- seconds per token (default 0.1)
    burst = 2,        -- calls allowed at once (default 1)
    maxBytes = 256,   -- drop larger messages
    alive = true,     -- sender must be alive
    admin = true,     -- sender must be ply:IsAdmin()   (or superadmin = true)
})
```

Rejected messages are logged with `hg.NetGuard.Flag(ply, name, reason)` (at most once every 10 seconds
per player and reason). It never kicks or bans.

### Validators and bounded readers

```lua
local NG = hg.NetGuard

NG.IsFinite(n)              -- number, not NaN, not ±inf
NG.ToNumber(v, min, max)    -- finite number in range, else nil
NG.ToInt(v, min, max)       -- integer in range, else nil
NG.IsString(s, maxLen)
NG.IsValidPlayer(ent)
NG.CanAct(ply)              -- valid, alive and conscious
NG.InRange(a, b, dist)      -- both valid and within dist units

-- inside net.Receive: return nil when the value is out of bounds
local name  = NG.ReadString(64)
local count = NG.ReadFloat(1, 100)     -- also rejects NaN / inf
local idx   = NG.ReadUInt(8, 1, 10)
local delta = NG.ReadInt(16, -100, 100)
local target = NG.ReadPlayer()
if not (name and count and idx and delta and target) then return end
```

### Checklist for a new server receiver

1. `IsValid(ply)`; if the action needs it, `ply:Alive()` and a conscious organism (`NG.CanAct`).
2. Permission: admin/superadmin/team/role checked on the server, never taken from the message.
3. Every read value is type-checked and range-checked; floats are checked for NaN/inf.
4. Strings and tables have a maximum size; avoid `net.ReadTable` for client input.
5. Entities from the client are `IsValid`, of the expected class, owned by or near the sender.
6. A per-player rate limit, especially when the handler broadcasts, spawns entities or queries the database.
7. User-facing replies use `hg.L`/`hg.LPhrase` keys, not literal strings.

## Issues opened for other lanes

| Lane | Issue | Findings |
|---|---|---|
| i18n-core | #31 | M8, M9 |
| weapons | #32 | M6, L4, L5, L6 |
| gm-core | #33 | L15 |
| modes-a | #34 | L17 |
| unassigned (`libraries/**`, `sh_vehicles.lua`, `dynamic_anims_util/**`) | #35 | M2, M3, L2, L3 |

Entities, organism and modes-b have no open findings; player-ui findings are fixed in PR #27.
Issues filed by other lanes against security paths and fixed in this PR: #16 (drop commands), #18
(Abnormalties blood hook on a missing bone).
