player.classList = player.classList or {}
local classList = player.classList
local PlayerMeta = FindMetaTable("Player")
function PlayerMeta:GetPlayerClass()
	return classList[self.PlayerClassName or ""]
end

local meta
function PlayerMeta:PlayerClassEvent(name, ...) --haha
	meta = self:GetPlayerClass()
	meta = meta and meta[name]
	if meta then return meta(self, ...) end
end

function player.RegClass(name)
	local class = classList[name] or {}
	classList[name] = class
	return class
end

function player.EventPoint(pos, name, radius, ...)
	for i, ply in player.Iterator() do
		if ply:GetPos():Distance(pos) > radius then continue end
		ply:PlayerClassEvent("EventPoint", name, pos, radius, ...)
	end
end

function player.Event(ply, name, ...)
	ply:PlayerClassEvent("Event", name, ...)
end

-- "setupclass" data payload. A flat table (string keys, boolean/number/string values, which is
-- what every SetPlayerClass caller passes) is sent with typed writes; anything else falls back
-- to net.WriteTable so no caller can lose data.
local CLASSDATA_BOOL, CLASSDATA_NUMBER, CLASSDATA_STRING = 0, 1, 2
local CLASSDATA_MAX = 255

local function classDataIsFlat(data)
	local count = 0
	for k, v in pairs(data) do
		if not isstring(k) or not (isbool(v) or isnumber(v) or isstring(v)) then return false end
		count = count + 1
		if count > CLASSDATA_MAX then return false end
	end

	return true, count
end

function player.WriteClassData(data)
	data = data or {}
	local flat, count = classDataIsFlat(data)
	net.WriteBool(flat)
	if not flat then
		net.WriteTable(data)
		return
	end

	net.WriteUInt(count, 8)
	for k, v in pairs(data) do
		net.WriteString(k)
		if isbool(v) then
			net.WriteUInt(CLASSDATA_BOOL, 2)
			net.WriteBool(v)
		elseif isnumber(v) then
			net.WriteUInt(CLASSDATA_NUMBER, 2)
			net.WriteDouble(v)
		else
			net.WriteUInt(CLASSDATA_STRING, 2)
			net.WriteString(v)
		end
	end
end

function player.ReadClassData()
	if not net.ReadBool() then return net.ReadTable() end

	local data = {}
	for i = 1, net.ReadUInt(8) do
		local k = net.ReadString()
		local kind = net.ReadUInt(2)
		if kind == CLASSDATA_BOOL then
			data[k] = net.ReadBool()
		elseif kind == CLASSDATA_NUMBER then
			data[k] = net.ReadDouble()
		else
			data[k] = net.ReadString()
		end
	end

	return data
end

if SERVER then return end
net.Receive("setupclass", function()
	local ply = net.ReadEntity()
	if not IsValid(ply) then --lol
		return
	end

	ply.PlayerClassName = net.ReadString()
	ply.PlayerClassNameOld = net.ReadString()
	local data = player.ReadClassData()
	old = classList[ply.PlayerClassNameOld]
	if old and old.Off then old.Off(ply) end
	ply:PlayerClassEvent("On", data)
end)

-- late join: ask the server for the classes of players that were set before we loaded
hook.Add("InitPostEntity", "PlayerClassSync", function()
	net.Start("setupclass_request")
	net.SendToServer()
end)

hook.Add("PostDrawAppearance", "PlayerClass", function(ent,ply) end)

if CLIENT then
	hook.Add("Player Think", "ClassPlyThink", function(ply, time, dtime)
		ply:PlayerClassEvent("Think", time, dtime)
	end)
end

--hook.Add("HGReloading", "PlayerClass", function(wep) wep:GetOwner():PlayerClassEvent("HGReloading", wep) end)
--hook.Add("PlayerFootstep", "PlayerClass", function(ply, pos, foot, sound, volume, rf) ply:PlayerClassEvent("PlayerFootstep", ply, pos, foot, sound, volume, rf) end)