--[[
	Schema migrations for both database backends (sqlite and mysqloo).

	A migration is registered once with a unique, increasing integer version:

		hg.db.RegisterMigration(2, "create mrp_characters", {
			"CREATE TABLE IF NOT EXISTS `mrp_characters` (`id` INTEGER NOT NULL PRIMARY KEY, `steamid` VARCHAR(20) NOT NULL)",
		})

	up can be:
	  - a list of SQL statements run on both backends,
	  - a table { sqlite = {...}, mysqloo = {...} } when the backends need different SQL,
	  - a function(backend) returning such a list.

	When the database connects, pending migrations run in version order. Each one runs in a transaction
	together with the insert of its row into `mrp_schema_version`, so it is recorded only if it worked.
	A failed migration stops the run; later ones wait for the next start. Statements should still be
	idempotent (IF NOT EXISTS): MySQL commits DDL implicitly, so a failed MySQL migration can be half done.
	See docs/milrp/database.md.
--]]

hg.db = hg.db or {}
hg.db.Migrations = hg.db.Migrations or {}

local function MigLog(text)
	MsgC(Color(25, 235, 25), "[database] ", color_white, text, "\n")
end

function hg.db.RegisterMigration(version, name, up)
	if not isnumber(version) or version < 1 or version % 1 ~= 0 then
		ErrorNoHalt("[database] RegisterMigration: version must be a positive integer.\n")
		return false
	end

	if not isstring(name) or name == "" then
		ErrorNoHalt("[database] RegisterMigration: migration " .. version .. " needs a name.\n")
		return false
	end

	local existing = hg.db.Migrations[version]

	if existing and existing.name ~= name then
		ErrorNoHalt("[database] RegisterMigration: version " .. version .. " is already used by \"" .. existing.name .. "\".\n")
		return false
	end

	hg.db.Migrations[version] = {version = version, name = string.sub(name, 1, 64), up = up or {}}

	return true
end

-- Returns the list of statements of a migration for a backend, or nil and an error.
local function StatementsFor(migration, backend)
	local up = migration.up

	if isfunction(up) then
		local ok, result = pcall(up, backend)
		if not ok then return nil, tostring(result) end
		up = result
	end

	if not istable(up) then
		return nil, "up must be a table or a function returning a table"
	end

	if up.sqlite ~= nil or up.mysqloo ~= nil then
		up = up[backend]
		if not istable(up) then
			return nil, "no statements for backend " .. tostring(backend)
		end
	end

	for i = 1, #up do
		if not isstring(up[i]) then
			return nil, "statement " .. i .. " is not a string"
		end
	end

	return up
end

local function SortedPending(applied)
	local pending = {}

	for version, migration in pairs(hg.db.Migrations) do
		if not applied[version] then
			pending[#pending + 1] = migration
		end
	end

	table.sort(pending, function(a, b) return a.version < b.version end)

	return pending
end

local function Finish(latest)
	hg.db.SchemaVersion = latest
	hg.db.MigrationsRunning = false
	MigLog("Schema version " .. tostring(latest) .. ".")
	hook.Run("HG_DatabaseMigrated", latest)
end

local function Fail(version, errorText)
	hg.db.MigrationsRunning = false
	ErrorNoHalt("[database] Migration " .. tostring(version) .. " failed, later migrations were not run: " .. tostring(errorText) .. "\n")
	hook.Run("HG_DatabaseMigrationFailed", version, errorText)
end

local function RunPending(pending, index, latest)
	local migration = pending[index]

	if not migration then
		Finish(latest)
		return
	end

	local statements, err = StatementsFor(migration, hg.db.GetBackend())

	if not statements then
		Fail(migration.version, err)
		return
	end

	hg.db.Transaction(function(tx)
		for i = 1, #statements do
			tx:Query(statements[i], {})
		end

		tx:Query("INSERT INTO `mrp_schema_version` (`version`, `name`, `applied_at`) VALUES (?, ?, ?)", {migration.version, migration.name, os.time()})
	end, function(ok, errorText)
		if not ok then
			Fail(migration.version, errorText)
			return
		end

		MigLog("Applied migration " .. migration.version .. " (" .. migration.name .. ").")
		RunPending(pending, index + 1, math.max(latest, migration.version))
	end)
end

function hg.db.RunMigrations()
	if hg.db.MigrationsRunning then return end
	hg.db.MigrationsRunning = true

	hg.db.Query("CREATE TABLE IF NOT EXISTS `mrp_schema_version` (`version` INTEGER NOT NULL PRIMARY KEY, `name` VARCHAR(64) NOT NULL, `applied_at` INTEGER NOT NULL)", {}, function()
		hg.db.Query("SELECT `version` FROM `mrp_schema_version`", {}, function(rows)
			local applied = {}
			local latest = 0

			-- sqlite returns nil for an empty result
			for _, row in ipairs(istable(rows) and rows or {}) do
				local version = tonumber(row.version)

				if version then
					applied[version] = true
					latest = math.max(latest, version)
				end
			end

			RunPending(SortedPending(applied), 1, latest)
		end, function(errorText)
			Fail("(read)", errorText)
		end)
	end, function(errorText)
		Fail("(create table)", errorText)
	end)
end

hook.Add("DatabaseConnected", "hg_db_migrations", function()
	hg.db.RunMigrations()
end)

-- Migrations. Never edit or renumber one that has shipped; add a new one instead.

-- 1: no-op baseline, so the mechanism and mrp_schema_version exist before any Military RP table does.
hg.db.RegisterMigration(1, "baseline", {})
