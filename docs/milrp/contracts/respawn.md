# Contract: respawn view state (client)

Status: logic side done (p1-hud-data). The view is not written yet.
Source: `gamemodes/zcity/gamemode/libraries/cl_mrp_respawn.lua` (client only, loaded by the gamemode library loader).

In the persistent world (`zb_persistent 1`) there are no rounds. A player who dies does not wait for "the next round";
they wait for their own respawn. The view shows that wait. It lives in `lua/homigrad/milrp/respawn/view/`, only
reads the data below, and defines no net messages.

## Function

```lua
local state = hg.MRP.Respawn.GetViewState()
```

| Field | Type | Meaning |
|---|---|---|
| `dead` | bool | `true` while the local player is dead (`not LocalPlayer():Alive()`). A downed but living player (ragdoll, unconscious) is **not** dead. |
| `respawnAt` | number | `CurTime()` at which the server respawns the player. `0` when alive, or when the server has not scheduled a respawn yet (show no countdown then). Time left: `math.max(0, state.respawnAt - CurTime())`. |

- Always returns a new table; never `nil`. Safe to call every frame.
- Works whatever `zb_persistent` is, but the view should draw only in persistent mode:
  `zb and zb.IsPersistent and zb.IsPersistent()`.

## Event

```lua
hook.Add("HG_MRP_RespawnStateChanged", "my_view", function(state, oldState) end)
```

- Fired when `dead` or `respawnAt` changes, checked every **0.2 s**, only while `zb_persistent` is on.
- `oldState` is `nil` the first time (on join, or right after `zb_persistent` is turned on).
- Treat both tables as read-only.

## Server dependency (to be wired by the p1-core / milrp mode)

The value comes from a networked float on the dead player:

```lua
ply:SetNWFloat("mrp_respawn_at", CurTime() + delay)  -- when the player dies and a respawn is scheduled
ply:SetNWFloat("mrp_respawn_at", 0)                  -- when the player respawns (optional; ignored while alive)
```

The name is also exposed as `hg.MRP.Respawn.NW_RESPAWN_AT`. Until the server sets it, `respawnAt` stays `0`
and the view shows only "dead", without a countdown. `CurTime()` is synchronized between server and client, so no
conversion is needed.

## What the old round UI did here

Nothing in the gamemode core tells a dead player to "wait for the next round". A dead player sees the spectator text
from `cl_init.lua` ("Spectating player: …"), driven by the server's `spect` NW entity; that is kept unchanged. Mode
specific death and round-end screens live in each mode's `cl_*.lua` and only run while that mode is the current one,
so they do not run under the persistent mode.
