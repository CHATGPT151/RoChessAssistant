-- 05_guardian_backup.lua (v24.0 APEX-COMPETITIVE: Integrity Guard + Engine Health + Auto-Backup)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02, 03 & 04 terlebih dahulu")
local Http = M.Services.HttpService
local PG = M.PlayerGui

local BACKUP_CFG_FILE  = "RoChess_v24_Backup_CFG.json"
local BACKUP_GAME_FILE = "RoChess_v24_Backup_Session.json"

local G = {
	alive = true,
	startedAt = os.time(),
	checks = 0,
	repairs = 0,
	backups = 0,
	lastFenSaved = nil,
	lastIssues = {},
}
M.Guardian = G

local REQUIRED = {
	{ key = "CFG",             label = "01 Config" },
	{ key = "BADGES",          label = "01 Badges" },
	{ key = "THEMES",          label = "01 Themes" },
	{ key = "BoardUtil",       label = "02 BoardUtil" },
	{ key = "MiniEngine",      label = "02 MiniEngine" },
	{ key = "Adapter",         label = "02 Adapter" },
	{ key = "analyzePosition", label = "03 AnalyzePosition" },
	{ key = "scanFatalGaps",   label = "03 FatalGapScanner" },
	{ key = "Overlay",         label = "04 Overlay" },
}

local function checkIntegrity()
	local issues = {}
	for _, r in ipairs(REQUIRED) do
		if M[r.key] == nil then issues[#issues + 1] = "Hilang: " .. r.label end
	end
	if M.CFG then
		if M.CFG.ANTI_DRAW == nil then M.CFG.ANTI_DRAW = true; G.repairs += 1 end
		if M.CFG.DYNAMIC_DEPTH == nil then M.CFG.DYNAMIC_DEPTH = true; G.repairs += 1 end
		if M.CFG.STRICT_COMPETITIVE == nil then M.CFG.STRICT_COMPETITIVE = true; G.repairs += 1 end
		if M.CFG.AUTOPLAY == nil then M.CFG.AUTOPLAY = false; G.repairs += 1 end
		if type(M.CFG.AUTOPLAY_PROFILE) ~= "string" then M.CFG.AUTOPLAY_PROFILE = "SMART"; G.repairs += 1 end
		if M.CFG.CLOCK_AWARE == nil then M.CFG.CLOCK_AWARE = true; G.repairs += 1 end
		if M.CFG.NATIVE_ARROW == nil then M.CFG.NATIVE_ARROW = true; G.repairs += 1 end
		if type(M.CFG.STOCKFISH_DEPTH) ~= "number" then M.CFG.STOCKFISH_DEPTH = 18; G.repairs += 1 end
		if type(M.CFG.CONTEMPT) ~= "number" then M.CFG.CONTEMPT = 75; G.repairs += 1 end
	end
	if M.tryHookGame and (not M.App or not M.App.session or not M.App.board) then
		if M.tryHookGame() then G.repairs += 1 end
	end
	G.lastIssues = issues
	return issues
end

local function backupSnapshot()
	local st = M.State
	local cfgSnap = {
		version = M.CFG and M.CFG.VERSION or "v24.0 COMP",
		theme = M.CFG and M.CFG.THEME_NAME or "OBSIDIAN",
		depth = M.CFG and M.CFG.STOCKFISH_DEPTH or 18,
		endgameDepth = M.CFG and M.CFG.ENDGAME_DEPTH or 20,
		dynDepth = M.CFG and M.CFG.DYNAMIC_DEPTH,
		strict = M.CFG and M.CFG.STRICT_COMPETITIVE,
		antiDraw = M.CFG and M.CFG.ANTI_DRAW,
		contempt = M.CFG and M.CFG.CONTEMPT or 75,
		autoplay = M.CFG and M.CFG.AUTOPLAY or false,
		profile = M.CFG and M.CFG.AUTOPLAY_PROFILE or "SMART",
		clockAware = M.CFG and M.CFG.CLOCK_AWARE,
		nativeArrow = M.CFG and M.CFG.NATIVE_ARROW,
		hints = M.CFG and M.CFG.HINTS_ENABLED,
		badges = M.CFG and M.CFG.SHOW_BADGES,
		symbolMode = M.CFG and M.CFG.SYMBOL_MODE or "UNICODE",
		savedAt = os.time(),
	}
	env.__RoChessBackupCFG = cfgSnap

	local gameSnap = {
		fen = st and st.fen or nil,
		lastPly = st and st.lastPly or -1,
		prevCp = st and st.prevCp or 0,
		lastDepth = st and st.lastDepth or 18,
		autoMoves = st and st.autoMoves or 0,
		games = st and st.games or 0,
		apiLast = M.ApiHealth and M.ApiHealth.lastSource or "-",
		savedAt = os.time(),
	}
	env.__RoChessBackupGame = gameSnap

	if type(writefile) == "function" then
		pcall(function() writefile(BACKUP_CFG_FILE, Http:JSONEncode(cfgSnap)) end)
		if gameSnap.fen and gameSnap.fen ~= G.lastFenSaved then
			G.lastFenSaved = gameSnap.fen
			pcall(function() writefile(BACKUP_GAME_FILE, Http:JSONEncode(gameSnap)) end)
		end
	end
	G.backups += 1
end

function G.restoreConfig()
	local snap = env.__RoChessBackupCFG
	if not snap and type(isfile) == "function" and type(readfile) == "function" and isfile(BACKUP_CFG_FILE) then
		pcall(function() snap = Http:JSONDecode(readfile(BACKUP_CFG_FILE)) end)
	end
	if type(snap) ~= "table" or not M.CFG then return false end
	if type(snap.theme) == "string" and M.setTheme then M.setTheme(snap.theme) end
	if type(snap.depth) == "number" then M.CFG.STOCKFISH_DEPTH = snap.depth end
	if type(snap.endgameDepth) == "number" then M.CFG.ENDGAME_DEPTH = snap.endgameDepth end
	if type(snap.dynDepth) == "boolean" then M.CFG.DYNAMIC_DEPTH = snap.dynDepth end
	if type(snap.strict) == "boolean" then M.CFG.STRICT_COMPETITIVE = snap.strict end
	if type(snap.antiDraw) == "boolean" then M.CFG.ANTI_DRAW = snap.antiDraw end
	if type(snap.contempt) == "number" then M.CFG.CONTEMPT = snap.contempt end
	if type(snap.autoplay) == "boolean" then M.CFG.AUTOPLAY = snap.autoplay end
	if type(snap.profile) == "string" then M.CFG.AUTOPLAY_PROFILE = snap.profile end
	if type(snap.clockAware) == "boolean" then M.CFG.CLOCK_AWARE = snap.clockAware end
	if type(snap.nativeArrow) == "boolean" then M.CFG.NATIVE_ARROW = snap.nativeArrow end
	G.repairs += 1
	return true
end

function G.getReport()
	local ah = M.ApiHealth or {}
	local ap = (M.CFG and M.CFG.AUTOPLAY) and ("ON:" .. M.CFG.AUTOPLAY_PROFILE) or "OFF"
	return string.format(
		"[RoChess v24.0 COMP] Up=%ds | D%d | Auto=%s | Moves=%d | Checks=%d | Repairs=%d | Issues=%d | API=%s",
		os.time() - G.startedAt, (M.State and M.State.lastDepth or 18), ap, (M.State and M.State.autoMoves or 0), G.checks, G.repairs, #G.lastIssues, tostring(ah.lastSource or "-")
	)
end

function G.stop()
	G.alive = false
end

task.spawn(function()
	while G.alive do
		pcall(function()
			G.checks += 1
			checkIntegrity()
			if M.Overlay and M.Overlay.gui and M.Overlay.gui.Parent == nil and PG then
				pcall(function() M.Overlay.gui.Parent = PG end); G.repairs += 1
			end
			if M.UIGui and M.UIGui.Parent == nil and PG then
				pcall(function() M.UIGui.Parent = PG end); G.repairs += 1
			end
			backupSnapshot()
		end)
		task.wait(3)
	end
end)

print("[RoChess v24.0 APEX-COMPETITIVE] Aktif | Pure Move-Feedback Badges + Dynamic Engine + Guardian")
print(G.getReport())
return M
