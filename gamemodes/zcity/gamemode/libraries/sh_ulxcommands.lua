if not ulx then return end

local CATEGORY_NAME = "Voting"

if SERVER then
    util.AddNetworkString("ulx_votemode")
end

-- text for one player, in their own language
local function LP(ply, key, ...)
    if IsValid(ply) then return hg.Lang.LFor(hg.Lang.Get(ply), key, ...) end
    return hg.L(key, ...)
end

-- vote results go to everyone in the server language and to the log in English
local function announce(key, ...)
    ULib.tsay(_, hg.L(key, ...))

    local logText = hg.Lang.LFor("en", key, ...)
    ulx.logString(logText)
    Msg(logText .. "\n")
end

local function voteModeDone(t)
    local results = t.results
    local winner
    local winnernum = 0
    for id, numvotes in pairs(results) do
        if numvotes > winnernum then
            winner = id
            winnernum = numvotes
        end
    end

    if not winner then
        announce("admin.vote_no_winner")
    else
        local mode = zb.modes[t.options[winner]]
        if mode and mode.CanLaunch and mode:CanLaunch() then
            announce("admin.vote_won", t.options[winner], winnernum, t.voters)
            NextRound(t.options[winner])
        else
            announce("admin.vote_result_cannot_launch", t.options[winner])
        end
    end
end

function ulx.votemode(calling_ply, ...)
    -- the server console calls this with a NULL player: no cooldown for it
    local isPlayer = IsValid(calling_ply)
    if isPlayer and (calling_ply.CoolDownVote or 0) > CurTime() then
        ULib.tsayError(calling_ply, LP(calling_ply, "admin.vote_wait", math.Round( calling_ply.CoolDownVote - CurTime(), 1 )), true)    
    return end

    local argv = {...}

    if ulx.voteInProgress then
        ULib.tsayError(calling_ply, LP(calling_ply, "admin.vote_in_progress"), true)
        return
    end

    for i = 2, #argv do
        if ULib.findInTable(argv, argv[i], 1, i - 1) then
            ULib.tsayError(calling_ply, LP(calling_ply, "admin.vote_listed_twice", argv[i]))
            return
        end
    end

    for _, modeName in ipairs(argv) do
        local mode = zb.modes[modeName]
        if not (mode and mode.CanLaunch and mode:CanLaunch()) then
            ULib.tsayError(calling_ply, LP(calling_ply, "admin.vote_cannot_launch", modeName))
            return
        end
    end

    -- start the cooldown only once a vote really starts, so a typo does not lock the admin out
    if isPlayer and #argv > 0 then
        calling_ply.CoolDownVote = CurTime() + 180
    end

    if #argv > 1 then
        ulx.doVote(hg.L("admin.vote_title_multi"), argv, voteModeDone, _, _, _, argv, calling_ply)
        ulx.fancyLogAdmin(calling_ply, "#A started a votemode with options" .. string.rep(" #s", #argv), ...)
    elseif #argv == 1 then
        ulx.doVote(hg.L("admin.vote_title_single", argv[1]), {hg.L("admin.yes"), hg.L("admin.no")}, function(t)
            local yesVotes = t.results[1] or 0
            local noVotes = t.results[2] or 0
            if yesVotes > noVotes then
                voteModeDone({results = {[1] = yesVotes}, options = argv, voters = t.voters})
            else
                announce("admin.vote_rejected", argv[1])
            end
        end, _, _, _, argv, calling_ply)
        ulx.fancyLogAdmin(calling_ply, "#A started a votemode for #s", argv[1])
    else
        ULib.tsayError(calling_ply, LP(calling_ply, "admin.vote_need_option"), true)
    end
end

local votemode = ulx.command(CATEGORY_NAME, "ulx votemode", ulx.votemode, "!votemode")
votemode:addParam{type = ULib.cmds.StringArg, completes = {"tdm", "gwars", "riot", "criresp", "defense", "hl2dm", "dm", "cstrike" }, hint = "mode", ULib.cmds.restrictToCompletes, ULib.cmds.takeRestOfLine, repeat_min = 1, repeat_max = 10}
votemode:defaultAccess(ULib.ACCESS_ADMIN)
votemode:help(hg.L("admin.votemode_help"))

if SERVER then ulx.convar("votemodeSuccessratio", "0.5", _, ULib.ACCESS_ADMIN) end
if SERVER then ulx.convar("votemodeMinvotes", "3", _, ULib.ACCESS_ADMIN) end