-- Pure-Lua checks for lua/homigrad/milrp/core and data/tsk (no Garry's Mod needed).
-- Run from the repository root: lua tools/milrp/test_core.lua   (exit code 0 = all passed)

local errors = {}
function ErrorNoHalt(msg) errors[#errors + 1] = msg end
hg = {}

local function load(path) dofile(path) end
local root = "lua/homigrad/milrp/"
load(root .. "core/sh_00_registry.lua")
load(root .. "core/sh_01_permissions.lua")
for _, f in ipairs({"sh_01_ranks", "sh_02_specialties", "sh_03_faction", "sh_04_units"}) do
	load(root .. "data/tsk/" .. f .. ".lua")
end

local MRP = hg.MRP
local failed, passed = 0, 0
local function check(cond, name)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end

check(#errors == 0, "TSK data registers without errors: " .. table.concat(errors, " | "))

-- Phrase keys used by the data exist in both phrase files.
local phrases = {}
for _, code in ipairs({"en", "tr"}) do
	local f = assert(io.open("lua/homigrad/lang/" .. code .. "/milrp.lua", "rb"))
	phrases[code] = f:read("*a")
	f:close()
end
local function hasKey(k) return phrases.en:find('"' .. k .. '"', 1, true) and phrases.tr:find('"' .. k .. '"', 1, true) end
local keys = {}
local function want(k) if k then keys[#keys + 1] = k end end
for _, f in pairs(MRP.Factions.GetAll()) do want(f.nameKey); want(f.shortKey) end
for _, b in pairs(MRP.Branches.GetAll("tsk")) do want(b.nameKey); want(b.shortKey) end
for _, l in ipairs({"tsk_standard", "tsk_jandarma"}) do
	for _, r in ipairs(MRP.Ranks.GetLadder(l)) do want(r.nameKey); want(r.shortKey) end
end
for _, s in pairs(MRP.Specialties.GetAll()) do want(s.nameKey); want(s.shortKey) end
for _, u in pairs(MRP.Units.GetAll("tsk")) do want(u.nameKey); want("milrp.unit_kind_" .. u.kind) end
for _, k in ipairs(keys) do check(hasKey(k), "phrase key exists: " .. k) end

-- Ladders
local std = MRP.Ranks.GetLadder("tsk_standard")
check(#std == 22, "standard ladder has 22 ranks")
check(std[1].id == "er" and std[22].id == "orgeneral", "standard ladder runs er..orgeneral")
check(#MRP.Ranks.GetLadder("tsk_jandarma") == 23, "jandarma ladder has 23 ranks")
check(MRP.Ranks.Get("tsk_jandarma", "uzman_jandarma_cavus") ~= nil, "uzman jandarma only in jandarma ladder")
check(MRP.Ranks.Get("tsk_standard", "uzman_jandarma_cavus") == nil, "uzman jandarma not in standard ladder")
check(MRP.Ranks.Compare("tsk_standard", "yuzbasi", "albay") == -1, "Compare lower")
check(MRP.Ranks.Compare("tsk_standard", "albay", "albay") == 0, "Compare equal")
check(MRP.Ranks.Compare("tsk_standard", "orgeneral", "er") == 1, "Compare higher")
check(MRP.Ranks.Compare("tsk_standard", "nope", "er") == nil, "Compare unknown -> nil")
check(MRP.Ranks.Next("tsk_standard", "albay") == "tuggeneral", "Next")
check(MRP.Ranks.Prev("tsk_standard", "er") == nil, "Prev of lowest is nil")
check(MRP.Ranks.Next("tsk_standard", "orgeneral") == nil, "Next of highest is nil")
check(MRP.Ranks.Get("tsk_standard", "astsubay_kidemli_bascavus").class == "astsubay", "class kept")

-- Lookups never throw
check(MRP.Factions.Get(nil) == nil and MRP.Factions.Get(5) == nil, "Factions.Get bad arg")
check(MRP.Branches.Get("tsk", nil) == nil and MRP.Branches.Get({}, "kara") == nil, "Branches.Get bad arg")
check(next(MRP.Branches.GetAll(nil)) == nil, "Branches.GetAll bad arg")
check(#MRP.Ranks.GetLadder(nil) == 0, "GetLadder bad arg")
check(MRP.Ranks.Next(nil, nil) == nil, "Next bad arg")
check(MRP.Specialties.Get(false) == nil, "Specialties.Get bad arg")
check(MRP.Units.Get("tsk", 12) == nil and MRP.Units.Get("nope", "kara_1_tabur") == nil, "Units.Get bad arg")

-- Data shape
check(MRP.Branches.Get("tsk", "jandarma").rankLadder == "tsk_jandarma", "jandarma uses its ladder")
check(MRP.Specialties.Get("sihhiyeci").isMedic == true and MRP.Specialties.Get("sihhiyeci").profession == "doctor", "medic specialty")
check(MRP.Branches.AllowsSpecialty("tsk", "hava", "pilot"), "hava allows pilot")
check(not MRP.Branches.AllowsSpecialty("tsk", "hava", "topcu"), "hava has no topcu")
check(MRP.Units.Get("tsk", "kara_1_1_manga").parent == "kara_1_takim", "unit parent")
check(MRP.Units.IsWithin("tsk", "kara_1_1_manga", "kara_1_tabur"), "IsWithin")
check(#MRP.Units.GetChildren("tsk", "kara", "kara_1_boluk") == 3, "GetChildren")
local fb = MRP.Factions.Get("tsk").branches
check(#fb == 4, "faction lists four branches")

-- Registration validation
errors = {}
check(MRP.Factions.Register("Bad Id", {nameKey = "a", shortKey = "b"}) == false, "rejects bad faction id")
check(MRP.Ranks.RegisterLadder("gap", {{id = "a", nameKey = "x", shortKey = "y", class = "er", order = 1},
	{id = "b", nameKey = "x", shortKey = "y", class = "er", order = 3}}) == false, "rejects order gap")
check(MRP.Ranks.RegisterLadder("dup", {{"a", "x", "y", "er", 1}, {"a", "x", "y", "er", 2}}) == false, "rejects duplicate rank")
check(MRP.Ranks.RegisterLadder("cls", {{"a", "x", "y", "private", 1}}) == false, "rejects unknown class")
check(MRP.Ranks.RegisterLadder("pos", {{"a", "x", "y", "er", 1}, {"b", "x", "y", "subay", 2}}) == true, "accepts positional entries")
check(MRP.Ranks.Get("pos", "b").class == "subay", "positional entry stored keyed")
check(MRP.Branches.Register("nope", "kara", {nameKey = "a", shortKey = "b", rankLadder = "tsk_standard"}) == false, "branch needs faction")
check(MRP.Branches.Register("tsk", "x", {nameKey = "a", shortKey = "b", rankLadder = "missing"}) == false, "branch needs ladder")
check(MRP.Branches.Register("tsk", "x", {nameKey = "a", shortKey = "b", rankLadder = "tsk_standard", specialties = {"nope"}}) == false, "branch needs specialties")
check(MRP.Units.Register("tsk", "kara", "u1", {nameKey = "a", kind = "manga", parent = "missing"}) == false, "unit needs parent")
check(MRP.Units.Register("tsk", "hava", "u2", {nameKey = "a", kind = "manga", parent = "kara_1_takim"}) == false, "unit parent same branch")
check(MRP.Units.Register("tsk", "hava", "kara_1_tabur", {nameKey = "a", kind = "tabur"}) == false, "unit id unique across branches")
check(MRP.Specialties.Register("s", {nameKey = "a", shortKey = "b", isMedic = "yes"}) == false, "specialty isMedic type")
check(#errors == 11, "each rejected registration printed one error (" .. #errors .. ")")

-- Permissions
local P = MRP.Permissions
local function char(id, branch, rank, extra)
	local c = {id = id, faction = "tsk", branch = branch, rank = rank, status = "active", specialties = {}}
	for k, v in pairs(extra or {}) do c[k] = v end
	return c
end
local albay = char(1, "kara", "albay")
local yzb = char(2, "kara", "yuzbasi")
local er = char(3, "kara", "er")

check(P.GetMinRank("promote") == "albay", "promote default")
check(P.CanPromote(albay, er, "yarbay") == true, "albay can promote to yarbay")
local ok, why = P.CanPromote(albay, er, "albay")
check(not ok and why == "milrp.perm_not_below_actor", "cannot promote to own rank")
ok, why = P.CanPromote(yzb, er, "onbasi")
check(not ok and why == "milrp.perm_actor_rank_low", "yuzbasi cannot promote by default")
ok, why = P.CanPromote(albay, char(4, "jandarma", "er"), "onbasi")
check(not ok and why == "milrp.perm_other_branch", "other branch")
ok, why = P.CanPromote(albay, albay, "er")
check(not ok and why == "milrp.perm_self", "self")
ok, why = P.CanPromote(albay, char(5, "kara", "tuggeneral"), "albay")
check(not ok and why == "milrp.perm_target_outranks", "cannot demote a superior")
ok, why = P.CanPromote(albay, char(6, "kara", "yarbay"), "binbasi")
check(ok, "demotion of a subordinate allowed")
ok, why = P.CanPromote(albay, er, "er")
check(not ok and why == "milrp.perm_same_rank", "same rank")
ok, why = P.CanPromote(albay, er, "uzman_jandarma_cavus")
check(not ok and why == "milrp.perm_unknown_rank", "rank not on branch ladder")
ok, why = P.CanPromote(albay, char(7, "kara", "er", {status = "kia"}), "onbasi")
check(not ok and why == "milrp.perm_inactive", "inactive target")
ok, why = P.CanPromote(nil, er, "onbasi")
check(not ok and why == "milrp.perm_invalid", "nil actor")
P.Overrides.promote = "yuzbasi"
check(P.CanPromote(yzb, er, "ustegmen") == true, "override lowers threshold")
P.Overrides.promote = "nonsense"
ok, why = P.CanPromote(albay, er, "onbasi")
check(not ok and why == "milrp.perm_config", "bad setting fails closed")
P.Overrides.promote = nil

local jalb = char(10, "jandarma", "albay")
check(P.CanPromote(jalb, char(11, "jandarma", "uzman_cavus"), "uzman_jandarma_cavus") == true, "jandarma ladder promote")

check(P.CanAssignUnit(yzb, er, "kara_1_1_manga") == true, "yuzbasi assigns unit")
ok, why = P.CanAssignUnit(yzb, er, "hava_1_filo")
check(not ok and why == "milrp.perm_unit_other_branch", "unit of other branch")
ok, why = P.CanAssignUnit(yzb, er, "nope")
check(not ok and why == "milrp.perm_unknown_unit", "unknown unit")
ok, why = P.CanAssignUnit(yzb, char(8, "kara", "er", {unit = "kara_1_takim"}), nil)
check(ok, "remove from unit")
ok, why = P.CanAssignUnit(yzb, er, nil)
check(not ok and why == "milrp.perm_same_unit", "already without unit")
ok, why = P.CanAssignUnit(char(9, "kara", "ustegmen"), er, "kara_1_1_manga")
check(not ok and why == "milrp.perm_actor_rank_low", "ustegmen cannot assign by default")

check(P.CanGrantSpecialty(yzb, er, "sihhiyeci") == true, "grant medic")
ok, why = P.CanGrantSpecialty(yzb, er, "ucak_bakim")
check(not ok and why == "milrp.perm_specialty_not_allowed", "specialty not in branch")
ok, why = P.CanGrantSpecialty(yzb, char(12, "kara", "er", {specialties = {sihhiyeci = true}}), "sihhiyeci")
check(not ok and why == "milrp.perm_has_specialty", "already has")
check(P.CanRevokeSpecialty(yzb, char(13, "kara", "er", {specialties = {sihhiyeci = true}}), "sihhiyeci") == true, "revoke")
ok, why = P.CanRevokeSpecialty(yzb, er, "sihhiyeci")
check(not ok and why == "milrp.perm_lacks_specialty", "revoke missing")

check(P.IsMedicChar({specialties = {sihhiyeci = true}}) == true, "IsMedicChar true")
check(P.IsMedicChar({specialties = {piyade = true}}) == false, "IsMedicChar false")
check(P.IsMedicChar(nil) == false, "IsMedicChar nil")

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
