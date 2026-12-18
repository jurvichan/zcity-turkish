-- Z-City localization library: hg.L / hg.Lang
--
-- Loaded shared by lua/autorun/loader.lua before any other homigrad file, so every
-- homigrad file, the gamemode, weapons and entities can call hg.L at load time.
-- This file also loads every phrase file in lua/homigrad/lang/<code>/*.lua.
--
--   hg.L("lane.some_key")                       -> phrase in the active language
--   hg.L("lane.kill_msg", name, dmg)            -> extra args go through string.format
--   hg.Lang.Add("tr", { ["lane.some_key"] = "..." })
--
-- Lookup order: active language -> "en" -> the key itself. hg.L never errors and never returns nil.

hg = hg or {}
hg.Lang = hg.Lang or {}

local Lang = hg.Lang

Lang.phrases = Lang.phrases or {}
Lang.fallback = "en"
Lang.dir = "homigrad/lang/"

local phrases = Lang.phrases
local fallback = Lang.fallback

local isstring, istable, tostring, pcall, select, pairs = isstring, istable, tostring, pcall, select, pairs
local string_format, string_lower, string_Trim, string_match = string.format, string.lower, string.Trim, string.match
local unpack = unpack

-- Language codes are short lowercase identifiers such as "en", "tr", "pt_br".
local function NormalizeCode(code)
	if not isstring(code) then return nil end

	code = string_lower(string_Trim(code))
	if code == "" or #code > 16 or not string_match(code, "^[%w_%-]+$") then return nil end

	return code
end

Lang.NormalizeCode = NormalizeCode

--\\ Language selection
-- Server default, replicated to every client.
local cvarServer = ConVarExists("hg_language") and GetConVar("hg_language")
	or CreateConVar("hg_language", "tr", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY), "Z-City: server default language for game text (tr, en, ...)")

-- Client override, saved on the client. "auto" follows the server default.
local cvarClient
if CLIENT then
	cvarClient = ConVarExists("hg_language_client") and GetConVar("hg_language_client")
		or CreateClientConVar("hg_language_client", "auto", true, true, "Z-City: your language for game text (auto = server default)")
end

local function ServerCode()
	return NormalizeCode(cvarServer:GetString()) or fallback
end

local function ResolveActive()
	if CLIENT and cvarClient then
		local code = NormalizeCode(cvarClient:GetString())
		if code and code ~= "auto" then return code end
	end

	return ServerCode()
end

local active = ResolveActive()

-- Re-reads the convars and fires HG_LanguageChanged(new, old) when the active language changed.
function Lang.Refresh()
	local new = ResolveActive()
	if new == active then return false end

	local old = active
	active = new

	hook.Run("HG_LanguageChanged", new, old)

	return true
end

--[[
	hg.Lang.Get()      -> active language code ("tr", "en", ...)
	hg.Lang.Get(ply)   -> (server only) that player's language, from their hg_language_client
	                      setting, or the server default when it is "auto"
]]
function Lang.Get(ply)
	if SERVER and ply ~= nil then
		if IsValid(ply) and ply:IsPlayer() then
			local code = NormalizeCode(ply:GetInfo("hg_language_client"))
			if code and code ~= "auto" then return code end
		end

		return ServerCode()
	end

	return active
end

-- The server default language, on both realms.
function Lang.GetServer()
	return ServerCode()
end

--[[
	hg.Lang.Set(code)
	client: sets this player's language ("auto" = follow the server), saved in hg_language_client
	server: sets the server default (hg_language)
	Returns true when the code was accepted.
]]
function Lang.Set(code)
	code = NormalizeCode(code)
	if not code then return false end

	if CLIENT then
		cvarClient:SetString(code)
	else
		if code == "auto" then return false end
		cvarServer:SetString(code)
	end

	Lang.Refresh()

	return true
end

cvars.AddChangeCallback("hg_language", function() Lang.Refresh() end, "hg_lang")

if CLIENT then
	cvars.AddChangeCallback("hg_language_client", function() Lang.Refresh() end, "hg_lang")

	-- Replicated convar changes do not reliably reach Lua change callbacks on the client.
	timer.Create("hg_lang_refresh", 1, 0, function() Lang.Refresh() end)
end
--//

--\\ Phrases
--[[
	hg.Lang.Add(code, { ["lane.key"] = "text", ... })
	Merges phrases into a language; later calls overwrite existing keys. Returns the number of phrases added.
]]
function Lang.Add(code, tbl)
	code = NormalizeCode(code)
	if not code or code == "auto" or not istable(tbl) then return 0 end

	local dest = phrases[code]
	if not dest then
		dest = {}
		phrases[code] = dest
	end

	local count = 0
	for k, v in pairs(tbl) do
		if isstring(k) and (isstring(v) or isnumber(v)) then
			dest[k] = tostring(v)
			count = count + 1
		end
	end

	return count
end

-- True when the key exists in the given language (default: active language).
function Lang.Has(key, code)
	local tbl = phrases[NormalizeCode(code) or active]

	return tbl ~= nil and tbl[key] ~= nil
end

-- Sorted list of language codes that have phrases loaded.
function Lang.GetLanguages()
	local list = {}
	for code in pairs(phrases) do
		list[#list + 1] = code
	end
	table.sort(list)

	return list
end

-- Human readable name of a language ("Türkçe", "English"), from its core.language_name phrase.
function Lang.GetName(code)
	local tbl = phrases[NormalizeCode(code) or active]

	return (tbl and tbl["core.language_name"]) or tostring(code)
end
--//

--\\ Lookup
local Resolve

local function Lookup(code, key)
	local tbl = phrases[code]
	local phrase = tbl and tbl[key]

	if phrase == nil and code ~= fallback then
		tbl = phrases[fallback]
		phrase = tbl and tbl[key]
	end

	return phrase or key
end

local function Format(phrase, ...)
	if select("#", ...) == 0 then return phrase end

	local ok, res = pcall(string_format, phrase, ...)
	if ok and isstring(res) then return res end

	return phrase
end

--[[
	hg.L(key, ...) -> string
	Translated phrase for the active language; extra args go through string.format.
	Missing key -> "en" phrase -> the key itself. A bad format falls back to the unformatted phrase.
]]
function hg.L(key, ...)
	if not isstring(key) then
		if key == nil then return "" end
		if istable(key) and isstring(key.__hgL) then return Resolve(key) end

		key = tostring(key)
	end

	return Format(Lookup(active, key), ...)
end

-- Same as hg.L but for an explicit language code (e.g. hg.Lang.Get(ply) on the server).
function Lang.LFor(code, key, ...)
	if not isstring(key) then
		if key == nil then return "" end

		key = tostring(key)
	end

	return Format(Lookup(NormalizeCode(code) or active, key), ...)
end
--//

--\\ Phrase objects: text built on the server and translated by each client
--[[
	hg.LPhrase(key, ...) -> phrase object { __hgL = key, args = {...} }
	Pass it where server code would pass a finished string and each client translates it
	into its own language:
		ply:Notify(hg.LPhrase("lane.key", arg), delay, msgKey, showTime, func, clr)
		ply:NotifyBerserk(hg.LPhrase("lane.key"), ...)
		ply:zChatPrint(color, hg.LPhrase("lane.key", arg))     zChatPrint(...) broadcasts
		ply:ChatPrintL("lane.key", arg)
	tostring(obj), obj .. "x" and hg.L(obj) give the text in the local active language.
	Args must survive the network: strings, numbers, booleans, entities, vectors, colors.
]]
local PHRASE = {}
PHRASE.__index = PHRASE

function PHRASE:__tostring()
	return Resolve(self)
end

function PHRASE.__concat(a, b)
	return tostring(a) .. tostring(b)
end

local maxArgs = 16
Lang.MaxArgs = maxArgs

function hg.LPhrase(key, ...)
	local n = math.min(select("#", ...), maxArgs)

	return setmetatable({__hgL = tostring(key), args = {n = n, ...}}, PHRASE)
end

-- True for objects made by hg.LPhrase, also after they went through net.WriteTable.
function Lang.IsPhrase(v)
	return istable(v) and isstring(v.__hgL)
end

-- Phrase object -> text in the active language; any other value -> tostring(value).
function Resolve(v)
	if not (istable(v) and isstring(v.__hgL)) then
		if isstring(v) then return v end
		if v == nil then return "" end

		return tostring(v)
	end

	local args = istable(v.args) and v.args or {}
	local n = tonumber(args.n) or #args

	return hg.L(v.__hgL, unpack(args, 1, math.min(n, maxArgs)))
end

Lang.Resolve = Resolve

-- Stable identity of a phrase object (for de-duplicating notifications).
function Lang.PhraseID(v)
	if not Lang.IsPhrase(v) then return tostring(v) end

	local parts = {v.__hgL}
	local args = istable(v.args) and v.args or {}
	for i = 1, math.min(tonumber(args.n) or #args, maxArgs) do
		parts[#parts + 1] = tostring(args[i])
	end

	return table.concat(parts, "\0")
end

-- Network helpers for phrase objects (used by the notification path).
function Lang.WritePhrase(v)
	local args = istable(v.args) and v.args or {}
	local n = math.min(tonumber(args.n) or #args, maxArgs)

	net.WriteString(v.__hgL)
	net.WriteUInt(n, 5)
	for i = 1, n do
		net.WriteType(args[i])
	end
end

function Lang.ReadPhrase()
	local key = net.ReadString()
	local n = math.min(net.ReadUInt(5), maxArgs)
	local args = {n = n}
	for i = 1, n do
		args[i] = net.ReadType()
	end

	return setmetatable({__hgL = key, args = args}, PHRASE)
end
--//

--\\ Phrase file loader: every lua/homigrad/lang/<code>/*.lua, shared
function Lang.LoadFiles()
	local _, dirs = file.Find(Lang.dir .. "*", "LUA")

	for _, code in ipairs(dirs or {}) do
		local path = Lang.dir .. code .. "/"
		local files = file.Find(path .. "*.lua", "LUA")

		for _, name in ipairs(files or {}) do
			if SERVER then AddCSLuaFile(path .. name) end

			local ok, err = pcall(include, path .. name)
			if not ok then
				ErrorNoHalt("[hg.Lang] failed to load " .. path .. name .. ": " .. tostring(err) .. "\n")
			end
		end
	end
end

Lang.LoadFiles()

active = ResolveActive()
--//
