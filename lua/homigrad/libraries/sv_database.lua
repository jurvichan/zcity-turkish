--if not util.IsBinaryModuleInstalled("mysqloo") then return end

hg.db = hg.db or {}

-- Server settings (see docs/milrp/database.md). The defaults keep the original behaviour, except the
-- sqlite fallback, which is on by default so a server whose MySQL is down still saves data.
local cvFallback = CreateConVar("hg_db_fallback_sqlite", "1", FCVAR_ARCHIVE, "If the configured database (sql.json) cannot connect, use the local sqlite database instead (1 = on).", 0, 1)
local cvQueueInterval = CreateConVar("hg_db_queue_interval", "0.5", FCVAR_ARCHIVE, "Seconds between two runs of the database query queue.", 0.05, 10)
local cvQueueBatch = CreateConVar("hg_db_queue_batch", "1", FCVAR_ARCHIVE, "How many queued database queries run each time the queue runs.", 1, 100)

local function DBLog(text)
	MsgC(Color(25, 235, 25), "[database] ", color_white, text, "\n")
end

local function ReadConfig()
    local standart_tbl = {
            dbmodule = "sqlite",
            hostname = "your_MySQLServerAddres",
            username = "your_username",
            password = "your_password",
            database = "your_db",
            port = 3306
        }

    if not file.Exists("zbattle/sql.json","DATA") then
        file.CreateDir("zbattle")
        file.Write("zbattle/sql.json", util.TableToJSON(standart_tbl,true))
    end

    local cfg = file.Exists("zbattle/sql.json","DATA") and
        util.JSONToTable(file.Read("zbattle/sql.json","DATA") or "") or
        nil

    if not istable(cfg) then
        -- Never print the file: it holds credentials.
        ErrorNoHalt("[database] data/zbattle/sql.json could not be read as JSON, using sqlite.\n")
        cfg = standart_tbl
    end

    return cfg
end

function hg.db.Connect()
    local cfg = ReadConfig()

    local dbmodule = isstring(cfg.dbmodule) and string.lower(cfg.dbmodule) or "sqlite"
    local hostname = cfg.hostname
    local username = cfg.username
    local password = cfg.password
    local database = cfg.database
    local port = tonumber(cfg.port) or 3306

    hg.db.FellBack = false

    DBLog("Connecting with backend \"" .. dbmodule .. "\".")

    mysql:SetModule(dbmodule)
    mysql:Connect(hostname, username, password, database, port)
end

-- The configured backend could not connect: fall back to sqlite (hg_db_fallback_sqlite) so data still persists.
hook.Add("DatabaseConnectionFailed", "hg_db_fallback", function(errorText)
    if mysql.module == "sqlite" or hg.db.FellBack then return end

    if not cvFallback:GetBool() then
        ErrorNoHalt("[database] The database is unavailable and hg_db_fallback_sqlite is 0: nothing will be saved this session.\n")
        return
    end

    hg.db.FellBack = true

    ErrorNoHalt("[database] Could not use backend \"" .. tostring(mysql.module) .. "\", falling back to the local sqlite database (hg_db_fallback_sqlite 1). Data saved now will not be in MySQL.\n")

    mysql:DropConnection()
    mysql:SetModule("sqlite")
    mysql:Connect()
end)

hook.Add("InitPostEntity", "zbDatabaseConnect", function()
	hg.db.Connect()
end)

--zb.db.Connect()

local function StartQueueTimer()
	timer.Create("zbDatabaseThink", cvQueueInterval:GetFloat(), 0, function()
		mysql:Think(cvQueueBatch:GetInt())
	end)
end

hook.Add("DatabaseConnected", "DB_Think", function()
    --print("asd")
	hg.db.Connected = true
	StartQueueTimer()
end)

cvars.AddChangeCallback("hg_db_queue_interval", function()
	if timer.Exists("zbDatabaseThink") then StartQueueTimer() end
end, "hg_db_queue_interval")

--[[
	hg.db: the API new code should use. mysql:* keeps working for the existing callers.
	Values always go through params ({...}, one per ? placeholder), never into the query text.
--]]

-- "sqlite" or "mysqloo"
function hg.db.GetBackend()
	return mysql.module
end

function hg.db.IsConnected()
	return hg.db.Connected == true
end

-- Runs now. callback(rows, true, lastInsertId); onError(errorText). Never throws.
function hg.db.Query(query, params, callback, onError)
	return mysql:Query(query, params, callback, onError)
end

-- Runs from the queue (hg_db_queue_interval / hg_db_queue_batch).
function hg.db.QueueQuery(query, params, callback, onError)
	return mysql:QueueQuery(query, params, callback, onError)
end

-- hg.db.Transaction(function(tx) tx:Query(sql, params) ... end, function(bSuccess, errorText, results) end)
function hg.db.Transaction(builder, onDone)
	return mysql:Transaction(builder, onDone)
end

-- Server console (or superadmin): backend, connection, fallback, schema version, queue length. Never prints credentials.
concommand.Add("hg_db_status", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end

	local lines = {
		"backend: " .. tostring(mysql.module),
		"connected: " .. tostring(hg.db.IsConnected()),
		"fell back to sqlite: " .. tostring(hg.db.FellBack == true),
		"schema version: " .. tostring(hg.db.SchemaVersion or "not migrated"),
		"queued queries: " .. tostring(mysql:GetQueueLength()),
	}

	for _, line in ipairs(lines) do
		if IsValid(ply) then
			ply:PrintMessage(HUD_PRINTCONSOLE, "[database] " .. line)
		else
			print("[database] " .. line)
		end
	end
end)
