-- Military RP characters: name rules (shared, pure Lua: no Garry's Mod calls, so it can be checked outside the game).
-- Contract: docs/milrp/contracts/character.md
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local Rules = {}
hg.MRP.Characters.Rules = Rules

Rules.MAX_NAME_BYTES = 96 -- column size; 32 characters of at most 3 bytes
Rules.MAX_NAME_CHARS = 32 -- hard cap, whatever hg_mrp_char_name_max says
Rules.MIN_WORDS = 2 -- "ad soyad"
Rules.MAX_WORDS = 4
Rules.MIN_WORD_CHARS = 2

-- Letters allowed besides ASCII A-Z / a-z, with their case-folded form for duplicate checks.
-- Turkish casing: I -> ı and İ -> i; circumflex vowels fold to the plain vowel (Âdem = Adem).
local EXTRA_LETTERS = {
	["ç"] = "ç", ["Ç"] = "ç",
	["ğ"] = "ğ", ["Ğ"] = "ğ",
	["ı"] = "ı", ["İ"] = "i",
	["ö"] = "ö", ["Ö"] = "ö",
	["ş"] = "ş", ["Ş"] = "ş",
	["ü"] = "ü", ["Ü"] = "ü",
	["â"] = "a", ["Â"] = "a",
	["î"] = "i", ["Î"] = "i",
	["û"] = "u", ["Û"] = "u",
}

local JOINERS = {["'"] = true, ["-"] = true}

-- one UTF-8 character (the string was checked for NUL bytes and invalid lead bytes first)
local CHAR_PATTERN = "[\1-\127\194-\244][\128-\191]*"

local function IsLetter(ch)
	return (#ch == 1 and ch:find("^[A-Za-z]$") ~= nil) or EXTRA_LETTERS[ch] ~= nil
end

local function FoldChar(ch)
	if #ch == 1 then
		if ch == "I" then return "ı" end
		return ch:lower()
	end

	return EXTRA_LETTERS[ch] or ch
end

-- Splits a string into UTF-8 characters; nil if it is not valid UTF-8 of the expected shape.
function Rules.Chars(s)
	if type(s) ~= "string" or s:find("\0", 1, true) then return nil end

	local chars = {}
	local total = 0

	for ch in s:gmatch(CHAR_PATTERN) do
		local lead = ch:byte(1)
		local want = lead < 128 and 1 or lead < 224 and 2 or lead < 240 and 3 or 4
		if #ch ~= want then return nil end

		chars[#chars + 1] = ch
		total = total + #ch
	end

	if total ~= #s then return nil end -- stray continuation or invalid lead bytes

	return chars
end

-- Case-folded form used for duplicate checks and name search. Never fails: unknown characters stay as they are.
function Rules.Fold(s)
	if type(s) ~= "string" then return "" end

	local out = {}
	for ch in s:gmatch(CHAR_PATTERN) do
		out[#out + 1] = FoldChar(ch)
	end

	return table.concat(out)
end

--[[
	Rules.CheckName(raw, minChars, maxChars) -> true, name, key | false, reasonKey

	Enforced:
	  - surrounding spaces are removed and runs of spaces become one space;
	  - minChars..maxChars characters after that (maxChars is capped at 32), at most 96 bytes;
	  - only letters (A-Z, a-z, Turkish ç ğ ı İ ö ş ü and â î û in both cases), single spaces, and an
	    apostrophe or hyphen between two letters (O'Neil, Ayşe-Nur);
	  - 2 to 4 words, each at least 2 characters.
	Not enforced here: uniqueness inside a faction (the server checks the database).
--]]
function Rules.CheckName(raw, minChars, maxChars)
	if type(raw) ~= "string" then return false, "milrp.char_err_name_chars" end

	minChars = math.max(tonumber(minChars) or 3, 1)
	maxChars = math.min(tonumber(maxChars) or Rules.MAX_NAME_CHARS, Rules.MAX_NAME_CHARS)

	if #raw > Rules.MAX_NAME_BYTES * 2 then return false, "milrp.char_err_name_length" end

	local name = raw:gsub("^ +", ""):gsub(" +$", ""):gsub(" +", " ")

	local chars = Rules.Chars(name)
	if not chars then return false, "milrp.char_err_name_chars" end

	if #chars < minChars or #chars > maxChars or #name > Rules.MAX_NAME_BYTES then
		return false, "milrp.char_err_name_length"
	end

	local words, wordLen = 1, 0

	for i, ch in ipairs(chars) do
		if ch == " " then
			if wordLen < Rules.MIN_WORD_CHARS then return false, "milrp.char_err_name_words" end
			words = words + 1
			wordLen = 0
		elseif JOINERS[ch] then
			local prev, nxt = chars[i - 1], chars[i + 1]
			if not (prev and nxt and IsLetter(prev) and IsLetter(nxt)) then
				return false, "milrp.char_err_name_chars"
			end
			wordLen = wordLen + 1
		elseif IsLetter(ch) then
			wordLen = wordLen + 1
		else
			return false, "milrp.char_err_name_chars"
		end
	end

	if wordLen < Rules.MIN_WORD_CHARS or words < Rules.MIN_WORDS or words > Rules.MAX_WORDS then
		return false, "milrp.char_err_name_words"
	end

	return true, name, Rules.Fold(name)
end

-- Registry ids (faction, branch, rank, unit, specialty): lower-case ASCII snake_case, at most 32 bytes.
function Rules.IsId(s)
	return type(s) == "string" and #s >= 1 and #s <= 32 and s:find("^[a-z0-9_]+$") ~= nil
end
