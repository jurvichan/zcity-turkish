--[[
	mysql - 1.0.3
	A simple MySQL wrapper for Garry's Mod.

	Alexander Grist-Hucker
	http://www.alexgrist.com


	The MIT License (MIT)

	Copyright (c) 2014 Alex Grist-Hucker

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	SOFTWARE.
--]]
--if engine.ActiveGamemode() == "zcity" then return end
mysql = mysql or {
	module = "mysqloo"
}

--if not util.IsBinaryModuleInstalled("mysqloo") then return end

local QueueTable = {}
local tostring = tostring
local table = table
local unpack = unpack or table.unpack

--[[
	Z-City additions (not part of the original MIT wrapper):
	- errors never throw: they are logged with ErrorNoHalt, rate-limited per category;
	- parameterised queries with ? placeholders (prepared statements on mysqloo, escaped literals on sqlite);
	- transactions on both backends;
	- the queue can run several queries per tick (see hg_db_queue_batch in sv_database.lua).
--]]

-- An explicit SQL NULL for a parameter list. A plain nil also binds NULL when params.n gives the count.
mysql.NULL = mysql.NULL or setmetatable({}, {__tostring = function() return "NULL" end})

local LOG_INTERVAL = 10
local logState = {}

-- Prints at most one message per category every LOG_INTERVAL seconds; the next one says how many were dropped.
function mysql:LogError(category, message)
	category = category or "general"

	local now = SysTime and SysTime() or os.clock()
	local state = logState[category]

	if (!state) then
		state = {nextTime = 0, suppressed = 0}
		logState[category] = state
	end

	if (now < state.nextTime) then
		state.suppressed = state.suppressed + 1
		return false
	end

	local suffix = ""

	if (state.suppressed > 0) then
		suffix = string.format("\n(%d similar message(s) suppressed in the last %d s)", state.suppressed, LOG_INTERVAL)
	end

	state.suppressed = 0
	state.nextTime = now + LOG_INTERVAL

	ErrorNoHalt(string.format("[mysql] %s%s\n", tostring(message), suffix))

	return true
end

-- Calls a user callback without letting its error escape into the caller (a hook, a timer or a mysqloo thread callback).
local function SafeCall(category, callback, ...)
	if (!callback) then return end

	local args = {...}
	local argCount = select("#", ...)
	local bStatus, value = xpcall(function()
		return callback(unpack(args, 1, argCount))
	end, debug.traceback)

	if (!bStatus) then
		mysql:LogError(category, "Callback error!\n" .. tostring(value))
	end
end

-- Returns the byte positions of the ? placeholders that are outside '...', "..." and `...`.
-- A doubled quote inside a quoted part is an escaped quote. Backslash escapes are not understood:
-- pass values as parameters instead of writing them into the query text.
local function ScanPlaceholders(query)
	local positions = {}
	local quote = nil
	local i, len = 1, #query

	while (i <= len) do
		local c = string.sub(query, i, i)

		if (quote) then
			if (c == quote) then
				if (string.sub(query, i + 1, i + 1) == quote) then
					i = i + 1
				else
					quote = nil
				end
			end
		elseif (c == "'" or c == "\"" or c == "`") then
			quote = c
		elseif (c == "?") then
			positions[#positions + 1] = i
		end

		i = i + 1
	end

	if (quote) then
		return nil, "unterminated quote in query"
	end

	return positions
end

-- Checks that params is a list with exactly one value per placeholder and only bindable types.
local function CheckParams(params, count)
	if (type(params) != "table") then
		return false, "params must be a table"
	end

	local maxIndex = 0

	for k in pairs(params) do
		if (k != "n") then
			if (type(k) != "number" or k < 1 or k % 1 != 0) then
				return false, "params must be a list (keys 1..n)"
			end

			if (k > maxIndex) then
				maxIndex = k
			end
		end
	end

	local n = type(params.n) == "number" and params.n or maxIndex

	if (n != count or maxIndex > count) then
		return false, string.format("query has %d placeholder(s) but %d parameter(s) were given", count, n)
	end

	for i = 1, count do
		local value = params[i]
		local valueType = type(value)

		if (valueType == "number") then
			if (value != value or value == math.huge or value == -math.huge) then
				return false, string.format("parameter %d is not a finite number", i)
			end
		elseif (value != nil and value != mysql.NULL and valueType != "string" and valueType != "boolean") then
			return false, string.format("parameter %d has unsupported type %s", i, valueType)
		end
	end

	return true
end

local function SQLiteLiteral(value, quoteString)
	local valueType = type(value)

	if (value == nil or value == mysql.NULL) then
		return "NULL"
	elseif (valueType == "number") then
		return string.format("%.17g", value)
	elseif (valueType == "boolean") then
		return value and "1" or "0"
	else
		return quoteString(value)
	end
end

local function SQLiteQuote(text)
	return sql.SQLStr(text)
end

--[[
	Replaces every ? placeholder with a safely escaped literal. Used for sqlite, which has no prepared
	statements in Garry's Mod. quoteString(text) must return a quoted, escaped string literal.
	Returns the final query, or nil and an error message.
--]]
function mysql.BindParams(query, params, quoteString)
	if (type(query) != "string") then
		return nil, "query must be a string"
	end

	local positions, scanError = ScanPlaceholders(query)

	if (!positions) then
		return nil, scanError
	end

	params = params or {}

	local bValid, paramError = CheckParams(params, #positions)

	if (!bValid) then
		return nil, paramError
	end

	if (#positions == 0) then
		return query
	end

	quoteString = quoteString or SQLiteQuote

	local out = {}
	local last = 1

	for i = 1, #positions do
		out[#out + 1] = string.sub(query, last, positions[i] - 1)
		out[#out + 1] = SQLiteLiteral(params[i], quoteString)
		last = positions[i] + 1
	end

	out[#out + 1] = string.sub(query, last)

	return table.concat(out)
end

-- Validates a parameterised query for mysqloo; returns the placeholder count or nil and an error.
local function PrepareCheck(query, params)
	if (type(query) != "string") then
		return nil, "query must be a string"
	end

	local positions, scanError = ScanPlaceholders(query)

	if (!positions) then
		return nil, scanError
	end

	local bValid, paramError = CheckParams(params, #positions)

	if (!bValid) then
		return nil, paramError
	end

	return #positions
end

local function BindPrepared(queryObj, params, count)
	for i = 1, count do
		local value = params[i]
		local valueType = type(value)

		if (value == nil or value == mysql.NULL) then
			queryObj:setNull(i)
		elseif (valueType == "number") then
			queryObj:setNumber(i, value)
		elseif (valueType == "boolean") then
			queryObj:setBoolean(i, value)
		else
			queryObj:setString(i, value)
		end
	end
end

--[[
	Replacement tables
--]]

local Replacements = {
	sqlite = {
		Create = {
			{"UNSIGNED ", ""},
			{"NOT NULL AUTO_INCREMENT", ""}, -- assuming primary key
			{"AUTO_INCREMENT", ""},
			{"INT%(%d*%)", "INTEGER"},
			{"INT ", "INTEGER"}
		}
	}
}

--[[
	Phrases
--]]

local MODULE_NOT_EXIST = "[mysql] The %s module does not exist!\n"

--[[
	Begin Query Class.
--]]

local QUERY_CLASS = {}
QUERY_CLASS.__index = QUERY_CLASS

function QUERY_CLASS:New(tableName, queryType)
	local newObject = setmetatable({}, QUERY_CLASS)
		newObject.queryType = queryType
		newObject.tableName = tableName
		newObject.selectList = {}
		newObject.insertList = {}
		newObject.updateList = {}
		newObject.createList = {}
		newObject.whereList = {}
		newObject.orderByList = {}
	return newObject
end

function QUERY_CLASS:Escape(text)
	return mysql:Escape(tostring(text))
end

function QUERY_CLASS:ForTable(tableName)
	self.tableName = tableName
end

function QUERY_CLASS:Where(key, value)
	self:WhereEqual(key, value)
end

function QUERY_CLASS:WhereEqual(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` = '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereNotEqual(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` != '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereLike(key, value, format)
	format = format or "%%%s%%"
	self.whereList[#self.whereList + 1] = "`"..key.."` LIKE '"..string.format(format, self:Escape(value)).."'"
end

function QUERY_CLASS:WhereNotLike(key, value, format)
	format = format or "%%%s%%"
	self.whereList[#self.whereList + 1] = "`"..key.."` NOT LIKE '"..string.format(format, self:Escape(value)).."'"
end

function QUERY_CLASS:WhereGT(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` > '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereLT(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` < '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereGTE(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` >= '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereLTE(key, value)
	self.whereList[#self.whereList + 1] = "`"..key.."` <= '"..self:Escape(value).."'"
end

function QUERY_CLASS:WhereIn(key, value)
	value = istable(value) and value or {value}

	local values = ""
	local bFirst = true

	for k, v in pairs(value) do
		values = values .. (bFirst and "" or ", ") .. "'" .. self:Escape(v) .. "'"
		bFirst = false
	end

	self.whereList[#self.whereList + 1] = "`"..key.."` IN ("..values..")"
end

function QUERY_CLASS:OrderByDesc(key)
	self.orderByList[#self.orderByList + 1] = "`"..key.."` DESC"
end

function QUERY_CLASS:OrderByAsc(key)
	self.orderByList[#self.orderByList + 1] = "`"..key.."` ASC"
end

function QUERY_CLASS:Callback(queryCallback)
	self.callback = queryCallback
end

function QUERY_CLASS:Select(fieldName)
	self.selectList[#self.selectList + 1] = "`"..fieldName.."`"
end

function QUERY_CLASS:Insert(key, value)
	self.insertList[#self.insertList + 1] = {"`"..key.."`", "'"..self:Escape(value).."'"}
end

function QUERY_CLASS:Update(key, value)
	self.updateList[#self.updateList + 1] = {"`"..key.."`", "'"..self:Escape(value).."'"}
end

function QUERY_CLASS:Create(key, value)
	self.createList[#self.createList + 1] = {"`"..key.."`", value}
end

function QUERY_CLASS:Add(key, value)
	self.add = {"`"..key.."`", value}
end

function QUERY_CLASS:Drop(key)
	self.drop = "`"..key.."`"
end

function QUERY_CLASS:PrimaryKey(key)
	self.primaryKey = "`"..key.."`"
end

function QUERY_CLASS:Limit(value)
	self.limit = value
end

function QUERY_CLASS:Offset(value)
	self.offset = value
end

local function ApplyQueryReplacements(mode, query)
	if (!Replacements[mysql.module]) then
		return query
	end

	local result = query
	local entries = Replacements[mysql.module][mode]

	for i = 1, #entries do
		result = string.gsub(result, entries[i][1], entries[i][2])
	end

	return result
end

local function BuildSelectQuery(queryObj)
	local queryString = {"SELECT"}

	if (!istable(queryObj.selectList) or #queryObj.selectList == 0) then
		queryString[#queryString + 1] = " *"
	else
		queryString[#queryString + 1] = " "..table.concat(queryObj.selectList, ", ")
	end

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " FROM `"..queryObj.tableName.."` "
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	if (istable(queryObj.whereList) and #queryObj.whereList > 0) then
		queryString[#queryString + 1] = " WHERE "
		queryString[#queryString + 1] = table.concat(queryObj.whereList, " AND ")
	end

	if (istable(queryObj.orderByList) and #queryObj.orderByList > 0) then
		queryString[#queryString + 1] = " ORDER BY "
		queryString[#queryString + 1] = table.concat(queryObj.orderByList, ", ")
	end

	if (isnumber(queryObj.limit)) then
		queryString[#queryString + 1] = " LIMIT "
		queryString[#queryString + 1] = queryObj.limit
	end

	return table.concat(queryString)
end

local function BuildInsertQuery(queryObj, bIgnore)
	local suffix = (bIgnore and (mysql.module == "sqlite" and "INSERT OR IGNORE INTO" or "INSERT IGNORE INTO") or "INSERT INTO")
	local queryString = {suffix}
	local keyList = {}
	local valueList = {}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	for i = 1, #queryObj.insertList do
		keyList[#keyList + 1] = queryObj.insertList[i][1]
		valueList[#valueList + 1] = queryObj.insertList[i][2]
	end

	if (#keyList == 0) then
		return
	end

	queryString[#queryString + 1] = " ("..table.concat(keyList, ", ")..")"
	queryString[#queryString + 1] = " VALUES ("..table.concat(valueList, ", ")..")"

	return table.concat(queryString)
end

local function BuildUpdateQuery(queryObj)
	local queryString = {"UPDATE"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	if (istable(queryObj.updateList) and #queryObj.updateList > 0) then
		local updateList = {}

		queryString[#queryString + 1] = " SET"

		for i = 1, #queryObj.updateList do
			updateList[#updateList + 1] = queryObj.updateList[i][1].." = "..queryObj.updateList[i][2]
		end

		queryString[#queryString + 1] = " "..table.concat(updateList, ", ")
	end

	if (istable(queryObj.whereList) and #queryObj.whereList > 0) then
		queryString[#queryString + 1] = " WHERE "
		queryString[#queryString + 1] = table.concat(queryObj.whereList, " AND ")
	end

	if (isnumber(queryObj.offset)) then
		queryString[#queryString + 1] = " OFFSET "
		queryString[#queryString + 1] = queryObj.offset
	end

	return table.concat(queryString)
end

local function BuildDeleteQuery(queryObj)
	local queryString = {"DELETE FROM"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	if (istable(queryObj.whereList) and #queryObj.whereList > 0) then
		queryString[#queryString + 1] = " WHERE "
		queryString[#queryString + 1] = table.concat(queryObj.whereList, " AND ")
	end

	if (isnumber(queryObj.limit)) then
		queryString[#queryString + 1] = " LIMIT "
		queryString[#queryString + 1] = queryObj.limit
	end

	return table.concat(queryString)
end

local function BuildDropQuery(queryObj)
	local queryString = {"DROP TABLE"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	return table.concat(queryString)
end

local function BuildTruncateQuery(queryObj)
	local queryString = {"TRUNCATE TABLE"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	return table.concat(queryString)
end

local function BuildCreateQuery(queryObj)
	local queryString = {"CREATE TABLE IF NOT EXISTS"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	queryString[#queryString + 1] = " ("

	if (istable(queryObj.createList) and #queryObj.createList > 0) then
		local createList = {}

		for i = 1, #queryObj.createList do
			if (mysql.module == "sqlite") then
				createList[#createList + 1] = queryObj.createList[i][1].." "..ApplyQueryReplacements("Create", queryObj.createList[i][2])
			else
				createList[#createList + 1] = queryObj.createList[i][1].." "..queryObj.createList[i][2]
			end
		end

		queryString[#queryString + 1] = " "..table.concat(createList, ", ")
	end

	if (isstring(queryObj.primaryKey)) then
		queryString[#queryString + 1] = ", PRIMARY KEY"
		queryString[#queryString + 1] = " ("..queryObj.primaryKey..")"
	end

	queryString[#queryString + 1] = " )"

	return table.concat(queryString)
end

local function BuildAlterQuery(queryObj)
	local queryString = {"ALTER TABLE"}

	if (isstring(queryObj.tableName)) then
		queryString[#queryString + 1] = " `"..queryObj.tableName.."`"
	else
		ErrorNoHalt("[mysql] No table name specified!\n")
		return
	end

	if (istable(queryObj.add)) then
		queryString[#queryString + 1] = " ADD "..queryObj.add[1].." "..ApplyQueryReplacements("Create", queryObj.add[2])
	elseif (isstring(queryObj.drop)) then
		if (mysql.module == "sqlite") then
			ErrorNoHalt("[mysql] Cannot drop columns in sqlite!\n")
			return
		end

		queryString[#queryString + 1] = " DROP COLUMN "..queryObj.drop
	end

	return table.concat(queryString)
end

function QUERY_CLASS:Execute(bQueueQuery)
	local queryString = nil
	local queryType = string.lower(self.queryType)

	if (queryType == "select") then
		queryString = BuildSelectQuery(self)
	elseif (queryType == "insert") then
		queryString = BuildInsertQuery(self)
	elseif (queryType == "insert ignore") then
		queryString = BuildInsertQuery(self, true)
	elseif (queryType == "update") then
		queryString = BuildUpdateQuery(self)
	elseif (queryType == "delete") then
		queryString = BuildDeleteQuery(self)
	elseif (queryType == "drop") then
		queryString = BuildDropQuery(self)
	elseif (queryType == "truncate") then
		queryString = BuildTruncateQuery(self)
	elseif (queryType == "create") then
		queryString = BuildCreateQuery(self)
	elseif (queryType == "alter") then
		queryString = BuildAlterQuery(self)
	end

	if (isstring(queryString)) then
		if (!bQueueQuery) then
			return mysql:RawQuery(queryString, self.callback)
		else
			return mysql:Queue(queryString, self.callback)
		end
	end
end

--[[
	End Query Class.
--]]

function mysql:Select(tableName)
	return QUERY_CLASS:New(tableName, "SELECT")
end

function mysql:Insert(tableName)
	return QUERY_CLASS:New(tableName, "INSERT")
end

function mysql:InsertIgnore(tableName)
	return QUERY_CLASS:New(tableName, "INSERT IGNORE")
end

function mysql:Update(tableName)
	return QUERY_CLASS:New(tableName, "UPDATE")
end

function mysql:Delete(tableName)
	return QUERY_CLASS:New(tableName, "DELETE")
end

function mysql:Drop(tableName)
	return QUERY_CLASS:New(tableName, "DROP")
end

function mysql:Truncate(tableName)
	return QUERY_CLASS:New(tableName, "TRUNCATE")
end

function mysql:Create(tableName)
	return QUERY_CLASS:New(tableName, "CREATE")
end

function mysql:Alter(tableName)
	return QUERY_CLASS:New(tableName, "ALTER")
end

local UTF8MB4 = "ALTER DATABASE %s CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci"

-- A function to connect to the MySQL database.
function mysql:Connect(host, username, password, database, port, socket, flags)
	port = port or 3306

	if (self.module == "mysqloo") then
		if (!istable(mysqloo)) then
			-- require() throws when the binary is missing; report it as a failed connection instead,
			-- so DatabaseConnectionFailed runs and the sqlite fallback in sv_database.lua can take over.
			if (util.IsBinaryModuleInstalled and !util.IsBinaryModuleInstalled("mysqloo")) then
				self:OnConnectionFailed("The mysqloo binary module is not installed.")
				return
			end

			local bLoaded, loadError = pcall(require, "mysqloo")

			if (!bLoaded) then
				self:OnConnectionFailed("Could not load mysqloo: " .. tostring(loadError))
				return
			end
		end
		--self.connection = nil
		if (istable(mysqloo)) then

			if (self.connection and self.connection:ping()) then
				return
			end
			--print
			local clientFlag = flags or 0

			if (!isstring(socket)) then
				self.connection = mysqloo.connect(host, username, password, database, port)
			else
				self.connection = mysqloo.connect(host, username, password, database, port, socket, clientFlag)
			end

			self.connection.onConnected = function(connection)
		        local success, error_message = connection:setCharacterSet("utf8mb4")

		        if (!success) then
					ErrorNoHalt("Failed to set MySQL encoding!\n")
					ErrorNoHalt(error_message .. "\n")
				else
					self:RawQuery(string.format(UTF8MB4, database))
		        end

				mysql:OnConnected()
			end

			self.connection.onConnectionFailed = function(database, errorText)
				mysql:OnConnectionFailed(errorText)
			end

			self.connection:connect()

			timer.Create("mysql.KeepAlive", 300, 0, function()
				if (self.module == "mysqloo" and self.connection) then
					self.connection:ping()
				end
			end)
		else
			self:OnConnectionFailed(string.format(MODULE_NOT_EXIST, self.module))
		end
	elseif (self.module == "sqlite") then
		timer.Simple(0, function()
			mysql:OnConnected()
		end)
	else
		self:OnConnectionFailed(string.format("Unsupported module \"%s\"!", tostring(self.module)))
	end
end

--[[
	Runs one statement now. With params == nil the text is final SQL (the legacy RawQuery path);
	with a params table (may be empty) the text may hold ? placeholders: mysqloo runs it as a prepared
	statement, sqlite gets escaped literals. Errors are logged (rate-limited) and passed to onError;
	nothing is thrown. Returns false if the query could not be started.
	callback(result, true, lastInsertId) keeps the signature of the original wrapper.
--]]
function mysql:RunQuery(query, params, callback, onError)
	local count = nil

	if (params != nil) then
		local checkError
		count, checkError = PrepareCheck(query, params)

		if (!count) then
			self:LogError("params", string.format("Rejected query: %s\nQuery: %s", checkError, tostring(query)))
			SafeCall("callback", onError, checkError)
			return false
		end
	elseif (!isstring(query)) then
		self:LogError("params", "Rejected query: query must be a string")
		SafeCall("callback", onError, "query must be a string")
		return false
	end

	if (self.module == "mysqloo") then
		if (!self.connection) then
			self:LogError("connection", "Query skipped, there is no MySQL connection.")
			SafeCall("callback", onError, "not connected")
			return false
		end

		local queryObj

		if (params != nil) then
			queryObj = self.connection:prepare(query)
			BindPrepared(queryObj, params, count)
		else
			queryObj = self.connection:query(query)
		end

		if (queryObj.setOption and mysqloo.OPTION_NAMED_FIELDS) then
			queryObj:setOption(mysqloo.OPTION_NAMED_FIELDS)
		end

		queryObj.onSuccess = function(queryObj, result)
			if (callback) then
				SafeCall("callback", callback, result, true, tonumber(queryObj:lastInsert()))
			end
		end

		queryObj.onError = function(queryObj, errorText)
			mysql:LogError("query", string.format("MySQL Query Error!\nQuery: %s\n%s", query, tostring(errorText)))
			SafeCall("callback", onError, errorText)
		end

		queryObj:start()

		return true
	elseif (self.module == "sqlite") then
		local finalQuery = query

		if (params != nil) then
			local bindError
			finalQuery, bindError = mysql.BindParams(query, params, SQLiteQuote)

			if (!finalQuery) then
				self:LogError("params", string.format("Rejected query: %s\nQuery: %s", bindError, query))
				SafeCall("callback", onError, bindError)
				return false
			end
		end

		local result = sql.Query(finalQuery)

		if (result == false) then
			local errorText = sql.LastError()

			self:LogError("query", string.format("SQL Query Error!\nQuery: %s\n%s", query, tostring(errorText)))
			SafeCall("callback", onError, errorText)

			return false
		end

		if (callback) then
			SafeCall("callback", callback, result, true, tonumber(sql.QueryValue("SELECT last_insert_rowid()")))
		end

		return true
	else
		self:LogError("connection", string.format("Unsupported module \"%s\"!", tostring(self.module)))
		SafeCall("callback", onError, "unsupported module")
		return false
	end
end

-- A function to query the MySQL database.
function mysql:RawQuery(query, callback, flags, ...)
	return self:RunQuery(query, nil, callback)
end

-- Parameterised query, run now: mysql:Query("SELECT * FROM `t` WHERE `steamid` = ?", {steamID64}, callback, onError)
function mysql:Query(query, params, callback, onError)
	return self:RunQuery(query, params or {}, callback, onError)
end

-- A function to add a query to the queue. params and onError are optional (Z-City addition).
function mysql:Queue(queryString, callback, params, onError)
	if (isstring(queryString)) then
		QueueTable[#QueueTable + 1] = {queryString, callback, params, onError}
	end
end

-- Parameterised query, run by the queue.
function mysql:QueueQuery(query, params, callback, onError)
	self:Queue(query, callback, params or {}, onError)
end

function mysql:GetQueueLength()
	return #QueueTable
end

--[[
	Transactions. Usage:
		mysql:Transaction(function(tx)
			tx:Query("UPDATE `t` SET `a` = ? WHERE `id` = ?", {1, 2})
			tx:Query("INSERT INTO `log` (`id`) VALUES (?)", {2})
		end, function(bSuccess, errorText, results) end)
	All statements commit together or none do. results[i] is the result of the i-th statement.
	On sqlite it runs synchronously (BEGIN ... COMMIT/ROLLBACK); on mysqloo it uses a mysqloo transaction
	of prepared statements. onDone is optional and is called exactly once.
--]]
local TX_CLASS = {}
TX_CLASS.__index = TX_CLASS

function TX_CLASS:Query(query, params)
	self.queries[#self.queries + 1] = {query, params or {}}
end

local function RunSQLiteTransaction(queries, onDone)
	if (sql.Query("BEGIN") == false) then
		local errorText = sql.LastError()
		mysql:LogError("transaction", "Could not begin a transaction!\n" .. tostring(errorText))
		SafeCall("callback", onDone, false, errorText)
		return false
	end

	local results = {}

	for i = 1, #queries do
		local query = queries[i]
		local finalQuery, bindError = mysql.BindParams(query[1], query[2], SQLiteQuote)
		local result, errorText = false, bindError

		if (finalQuery) then
			result = sql.Query(finalQuery)
			errorText = result == false and sql.LastError() or nil
		end

		if (result == false) then
			sql.Query("ROLLBACK")
			mysql:LogError("transaction", string.format("Transaction rolled back!\nQuery %d: %s\n%s", i, tostring(query[1]), tostring(errorText)))
			SafeCall("callback", onDone, false, errorText)
			return false
		end

		results[i] = result
	end

	if (sql.Query("COMMIT") == false) then
		local errorText = sql.LastError()
		sql.Query("ROLLBACK")
		mysql:LogError("transaction", "Could not commit a transaction!\n" .. tostring(errorText))
		SafeCall("callback", onDone, false, errorText)
		return false
	end

	SafeCall("callback", onDone, true, nil, results)

	return true
end

function mysql:Transaction(builder, onDone)
	local tx = setmetatable({queries = {}}, TX_CLASS)
	local bBuilt, buildError = xpcall(builder, debug.traceback, tx)

	if (!bBuilt) then
		self:LogError("transaction", "Transaction builder error!\n" .. tostring(buildError))
		SafeCall("callback", onDone, false, tostring(buildError))
		return false
	end

	local queries = tx.queries
	local counts = {}

	for i = 1, #queries do
		local count, checkError = PrepareCheck(queries[i][1], queries[i][2])

		if (!count) then
			self:LogError("params", string.format("Rejected transaction: %s\nQuery %d: %s", checkError, i, tostring(queries[i][1])))
			SafeCall("callback", onDone, false, checkError)
			return false
		end

		counts[i] = count
	end

	if (#queries == 0) then
		SafeCall("callback", onDone, true, nil, {})
		return true
	end

	if (self.module == "sqlite") then
		return RunSQLiteTransaction(queries, onDone)
	elseif (self.module == "mysqloo") then
		if (!self.connection) then
			self:LogError("connection", "Transaction skipped, there is no MySQL connection.")
			SafeCall("callback", onDone, false, "not connected")
			return false
		end

		local transaction = self.connection:createTransaction()

		for i = 1, #queries do
			local queryObj = self.connection:prepare(queries[i][1])
			BindPrepared(queryObj, queries[i][2], counts[i])
			transaction:addQuery(queryObj)
		end

		transaction.onSuccess = function(_, results)
			SafeCall("callback", onDone, true, nil, results)
		end

		transaction.onError = function(_, errorText)
			mysql:LogError("transaction", "MySQL transaction rolled back!\n" .. tostring(errorText))
			SafeCall("callback", onDone, false, errorText)
		end

		transaction:start()

		return true
	end

	self:LogError("connection", string.format("Unsupported module \"%s\"!", tostring(self.module)))
	SafeCall("callback", onDone, false, "unsupported module")

	return false
end

-- A function to escape a string for MySQL.
function mysql:Escape(text)
	if (self.module == "mysqloo" and self.connection) then
		return self.connection:escape(text)
	end

	-- sqlite, or mysqloo before a connection exists (the original fell through to nil when the
	-- module was switched to sqlite while a stale mysqloo connection object was still set).
	return sql.SQLStr(text, true)
end

-- A function to disconnect from the MySQL database.
function mysql:Disconnect()
	if (self.connection) then
		if (self.module == "mysqloo") then
			self.connection:disconnect(true)
		end
	end
end

-- Forgets a failed or unwanted mysqloo connection (used before falling back to sqlite).
function mysql:DropConnection()
	timer.Remove("mysql.KeepAlive")

	if (self.connection and self.module == "mysqloo") then
		pcall(self.connection.disconnect, self.connection)
	end

	self.connection = nil
end

-- Runs up to batch queued queries (default 1, as before). The entry is removed before it runs, so a
-- failing query can no longer stay at the head of the queue and be retried forever.
function mysql:Think(batch)
	batch = math.max(1, math.floor(tonumber(batch) or 1))

	for i = 1, batch do
		if (#QueueTable == 0) then break end

		local queueObj = table.remove(QueueTable, 1)

		if (istable(queueObj) and isstring(queueObj[1])) then
			self:RunQuery(queueObj[1], queueObj[3], queueObj[2], queueObj[4])
		end
	end
end

-- A function to set the module that should be used.
function mysql:SetModule(moduleName)
	self.module = moduleName
end

-- Called when the database connects sucessfully.
function mysql:OnConnected()
	MsgC(Color(25, 235, 25), "[mysql] Connected to the database!\n")

	hook.Run("DatabaseConnected")
end

-- Called when the database connection fails.
function mysql:OnConnectionFailed(errorText)
	ErrorNoHalt(string.format("[mysql] Unable to connect to the database!\n%s\n", errorText))

	hook.Run("DatabaseConnectionFailed", errorText)
end

-- A function to check whether or not the module is connected to a database.
function mysql:IsConnected()
	return self.module == "mysqloo" and (self.connection and self.connection:ping()) or self.module == "sqlite"
end

return mysql
