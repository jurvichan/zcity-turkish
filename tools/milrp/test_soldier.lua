-- Pure-Lua checks for lua/homigrad/milrp/soldier/sh_soldier.lua and data/tsk/sh_05_uniforms.lua.
-- Run from the repository root: lua tools/milrp/test_soldier.lua   (exit code 0 = all passed)

local errors = {}
function ErrorNoHalt(msg) errors[#errors + 1] = msg end
hg = {}

local root = "lua/homigrad/milrp/"
dofile(root .. "core/sh_00_registry.lua")
dofile(root .. "core/sh_01_permissions.lua")
for _, f in ipairs({"sh_01_ranks", "sh_02_specialties", "sh_03_faction", "sh_04_units", "sh_05_uniforms"}) do
	dofile(root .. "data/tsk/" .. f .. ".lua")
end

local MRP = hg.MRP
local failed, passed = 0, 0
local function check(cond, name)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end

-- data loads before soldier/: definitions are queued, then registered by sh_soldier.lua
check(MRP._uniformQueue and #MRP._uniformQueue == 4, "uniform data is queued before the API exists")
dofile(root .. "soldier/sh_soldier.lua")
check(MRP._uniformQueue == nil, "queue flushed")
check(#errors == 0, "data registers without errors: " .. table.concat(errors, " | "))

local U, S = MRP.Uniforms, MRP.Soldier

-- every TSK branch has a uniform
for id in pairs(MRP.Branches.GetAll("tsk")) do
	check(U.Get("tsk", id) ~= nil, "uniform for tsk/" .. id)
	check(U.Get("tsk", id).placeholder == true, "tsk/" .. id .. " marked placeholder")
end

-- resolving a character: stable variant per id, key round-trips
local char = {id = 12, faction = "tsk", branch = "kara", rank = "cavus", specialties = {sihhiyeci = true}}
local u = U.ResolveChar(char)
check(u and u.model == "models/dejtriyev/enhancednatguard/male_04.mdl", "variant from char id (12 % 9 + 1 = 4)")
check(u and u.rankClass == nil and u.specialty == nil, "inputs without overrides are dropped from the key")
check(u and u.key == "tsk|kara||||4", "key format: " .. tostring(u and u.key))
local back = U.ResolveKey(u.key)
check(back and back.model == u.model and back.playerColor.g == 65, "ResolveKey gives the same uniform")
check(U.ResolveKey("garbage") == nil and U.ResolveKey("tsk|nope||||1") == nil, "bad keys resolve to nil")

-- overrides: layering and part removal
errors = {}
check(U.Register("test", "b", {
	model = {"models/a.mdl", "models/b.mdl"},
	bodygroups = {helmet = 1, [2] = 3},
	parts = {top = {model = "models/top.mdl"}, headgear = {model = "models/helmet.mdl"}},
	overrides = {
		rankClass = {subay = {parts = {headgear = {model = "models/beret.mdl"}}, bodygroups = {helmet = 0}}},
		specialty = {
			sihhiyeci = {parts = {armband = {model = "models/armband.mdl"}}},
			pilot = {model = "models/pilot.mdl", parts = {headgear = false}},
		},
	},
}) == true, "test uniform registers")
local r = U.Resolve("test", "b", "subay", "yuzbasi", "sihhiyeci", 2)
check(r.model == "models/b.mdl", "model list variant")
check(r.parts.headgear.model == "models/beret.mdl", "rank class override replaces a part")
check(r.parts.armband and r.parts.top, "specialty override adds a part, base parts kept")
check(r.bodygroups.helmet == 0 and r.bodygroups[2] == 3, "bodygroups merge per key")
check(r.rank == nil and r.rankClass == "subay", "rank without override dropped, class kept")
local p = U.Resolve("test", "b", "er", nil, "pilot", 1)
check(p.model == "models/pilot.mdl" and p.parts.headgear == nil, "override model and part removal")
local def = U.Get("test", "b")
check(def.parts.headgear.model == "models/helmet.mdl", "resolving does not mutate the definition")
check(U.PickSpecialty(def, {pilot = true, sihhiyeci = true}) == "pilot", "specialty priority list")
check(U.PickSpecialty(def, {piyade = true}) == nil, "no override, no specialty")

-- validation
check(U.Register("test", "bad1", {model = "x.mdl"}) == false, "rejects a non-models/ path")
check(U.Register("test", "bad2", {model = "models/a.mdl", parts = {top = false}}) == false, "base cannot remove a part")
check(U.Register("test", "bad3", {model = "models/a.mdl", overrides = {weird = {}}}) == false, "unknown override kind")
check(U.Register("test", "bad4", {model = "models/../a.mdl"}) == false, "rejects '..'")

-- professions
local set, best = S.ProfessionsOf({sihhiyeci = true, piyade = true})
check(best == "doctor" and set.doctor, "sihhiyeci -> doctor")
set, best = S.ProfessionsOf({piyade = true})
check(best == nil and next(set) == nil, "no profession")
MRP.Specialties.Register("test_builder", {nameKey = "x", shortKey = "x", profession = "builder"})
set, best = S.ProfessionsOf({test_builder = true, sihhiyeci = true})
check(best == "doctor" and set.builder, "priority: doctor before builder, both in the set")

-- name format
check(S.FormatName("{rank} {name}", {rank = "Çvş.", name = "Ali Veli"}) == "Çvş. Ali Veli", "default format")
check(S.FormatName("{rank} {name} ({unit})", {name = "Ali Veli"}) == "Ali Veli ()", "missing tokens collapse")
check(S.FormatName("", {name = "Ali Veli"}) == "Ali Veli", "empty format falls back")
check(S.FormatName("{unit}", {name = "Ali Veli"}) == "Ali Veli", "empty result falls back to the name")

print(("soldier checks: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
