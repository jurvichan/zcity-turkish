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

--[[
	2-6: Military RP characters (docs/milrp/contracts/character.md).
	Ids from the registry (faction, branch, rank, unit, specialty) are ASCII snake_case, at most 32 bytes.
	Times are Unix seconds (os.time()). Actors are a SteamID64 or "console".
	MySQL tables are utf8mb4 with a binary collation: names hold Turkish letters, and name_key (the
	case-folded name, see sh_characters.lua) is compared byte for byte on both backends.
	Soft delete: deleted_at is set, slot becomes -id and name_key NULL, so the (steamid64, slot) and
	(faction, name_key) unique keys only bind live characters (NULLs never collide on either backend).
--]]
local MYSQL_TABLE = " ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin"

hg.db.RegisterMigration(2, "create mrp_characters", {
	sqlite = {
		"CREATE TABLE IF NOT EXISTS `mrp_characters` (`id` INTEGER PRIMARY KEY AUTOINCREMENT, `steamid64` VARCHAR(20) NOT NULL, `slot` INTEGER NOT NULL, `name` VARCHAR(96) NOT NULL, `name_key` VARCHAR(96), `faction` VARCHAR(32) NOT NULL, `branch` VARCHAR(32) NOT NULL, `unit` VARCHAR(32), `rank_id` VARCHAR(32) NOT NULL, `status` VARCHAR(16) NOT NULL DEFAULT 'active', `created_at` INTEGER NOT NULL, `last_seen_at` INTEGER NOT NULL, `deleted_at` INTEGER, UNIQUE (`steamid64`, `slot`), UNIQUE (`faction`, `name_key`))",
		"CREATE INDEX IF NOT EXISTS `mrp_characters_owner` ON `mrp_characters` (`steamid64`, `deleted_at`)",
		"CREATE INDEX IF NOT EXISTS `mrp_characters_name` ON `mrp_characters` (`name_key`)",
	},
	mysqloo = {
		"CREATE TABLE IF NOT EXISTS `mrp_characters` (`id` INTEGER NOT NULL AUTO_INCREMENT PRIMARY KEY, `steamid64` VARCHAR(20) NOT NULL, `slot` INTEGER NOT NULL, `name` VARCHAR(96) NOT NULL, `name_key` VARCHAR(96) NULL, `faction` VARCHAR(32) NOT NULL, `branch` VARCHAR(32) NOT NULL, `unit` VARCHAR(32) NULL, `rank_id` VARCHAR(32) NOT NULL, `status` VARCHAR(16) NOT NULL DEFAULT 'active', `created_at` INTEGER NOT NULL, `last_seen_at` INTEGER NOT NULL, `deleted_at` INTEGER NULL, UNIQUE KEY `mrp_characters_slot` (`steamid64`, `slot`), UNIQUE KEY `mrp_characters_faction_name` (`faction`, `name_key`), KEY `mrp_characters_owner` (`steamid64`, `deleted_at`), KEY `mrp_characters_name` (`name_key`))" .. MYSQL_TABLE,
	},
})

hg.db.RegisterMigration(3, "create mrp_char_specialties", {
	sqlite = {
		"CREATE TABLE IF NOT EXISTS `mrp_char_specialties` (`char_id` INTEGER NOT NULL, `specialty` VARCHAR(32) NOT NULL, `granted_by` VARCHAR(32) NOT NULL, `granted_at` INTEGER NOT NULL, PRIMARY KEY (`char_id`, `specialty`))",
	},
	mysqloo = {
		"CREATE TABLE IF NOT EXISTS `mrp_char_specialties` (`char_id` INTEGER NOT NULL, `specialty` VARCHAR(32) NOT NULL, `granted_by` VARCHAR(32) NOT NULL, `granted_at` INTEGER NOT NULL, PRIMARY KEY (`char_id`, `specialty`))" .. MYSQL_TABLE,
	},
})

-- branch '' = the whole faction
hg.db.RegisterMigration(4, "create mrp_whitelists", {
	sqlite = {
		"CREATE TABLE IF NOT EXISTS `mrp_whitelists` (`id` INTEGER PRIMARY KEY AUTOINCREMENT, `steamid64` VARCHAR(20) NOT NULL, `faction` VARCHAR(32) NOT NULL, `branch` VARCHAR(32) NOT NULL DEFAULT '', `added_by` VARCHAR(32) NOT NULL, `added_at` INTEGER NOT NULL, UNIQUE (`steamid64`, `faction`, `branch`))",
	},
	mysqloo = {
		"CREATE TABLE IF NOT EXISTS `mrp_whitelists` (`id` INTEGER NOT NULL AUTO_INCREMENT PRIMARY KEY, `steamid64` VARCHAR(20) NOT NULL, `faction` VARCHAR(32) NOT NULL, `branch` VARCHAR(32) NOT NULL DEFAULT '', `added_by` VARCHAR(32) NOT NULL, `added_at` INTEGER NOT NULL, UNIQUE KEY `mrp_whitelists_entry` (`steamid64`, `faction`, `branch`))" .. MYSQL_TABLE,
	},
})

-- detail: JSON object or NULL
hg.db.RegisterMigration(5, "create mrp_service_record", {
	sqlite = {
		"CREATE TABLE IF NOT EXISTS `mrp_service_record` (`id` INTEGER PRIMARY KEY AUTOINCREMENT, `char_id` INTEGER NOT NULL, `event` VARCHAR(32) NOT NULL, `detail` TEXT, `actor` VARCHAR(32) NOT NULL, `created_at` INTEGER NOT NULL)",
		"CREATE INDEX IF NOT EXISTS `mrp_service_record_char` ON `mrp_service_record` (`char_id`, `created_at`)",
	},
	mysqloo = {
		"CREATE TABLE IF NOT EXISTS `mrp_service_record` (`id` INTEGER NOT NULL AUTO_INCREMENT PRIMARY KEY, `char_id` INTEGER NOT NULL, `event` VARCHAR(32) NOT NULL, `detail` TEXT NULL, `actor` VARCHAR(32) NOT NULL, `created_at` INTEGER NOT NULL, KEY `mrp_service_record_char` (`char_id`, `created_at`))" .. MYSQL_TABLE,
	},
})

hg.db.RegisterMigration(6, "create mrp_audit_log", {
	sqlite = {
		"CREATE TABLE IF NOT EXISTS `mrp_audit_log` (`id` INTEGER PRIMARY KEY AUTOINCREMENT, `actor` VARCHAR(32) NOT NULL, `actor_name` VARCHAR(64), `action` VARCHAR(32) NOT NULL, `target_steamid64` VARCHAR(20), `char_id` INTEGER, `detail` TEXT, `created_at` INTEGER NOT NULL)",
		"CREATE INDEX IF NOT EXISTS `mrp_audit_log_char` ON `mrp_audit_log` (`char_id`)",
		"CREATE INDEX IF NOT EXISTS `mrp_audit_log_target` ON `mrp_audit_log` (`target_steamid64`)",
		"CREATE INDEX IF NOT EXISTS `mrp_audit_log_time` ON `mrp_audit_log` (`created_at`)",
	},
	mysqloo = {
		"CREATE TABLE IF NOT EXISTS `mrp_audit_log` (`id` INTEGER NOT NULL AUTO_INCREMENT PRIMARY KEY, `actor` VARCHAR(32) NOT NULL, `actor_name` VARCHAR(64) NULL, `action` VARCHAR(32) NOT NULL, `target_steamid64` VARCHAR(20) NULL, `char_id` INTEGER NULL, `detail` TEXT NULL, `created_at` INTEGER NOT NULL, KEY `mrp_audit_log_char` (`char_id`), KEY `mrp_audit_log_target` (`target_steamid64`), KEY `mrp_audit_log_time` (`created_at`))" .. MYSQL_TABLE,
	},
})
