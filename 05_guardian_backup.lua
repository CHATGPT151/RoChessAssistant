-- 05_guardian_backup.lua (v22.0 APEX-AUTO: Integrity Guard + Auto-Backup + Watchdog + Autoplay Stats)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02, 03 & 04 terlebih dahulu")
local Http = M.Services.HttpService
local PG = M.PlayerGui

local BACKUP_CFG_FILE  = "RoChess_v22_Backup_CFG.json"
local BACKUP_GAME_FILE = "RoChess_v22_Backup_Session.json"

local G = {
	alive = true,
	startedAt = os.time(),
	checks = 0,
	repairs = 0,
	backups = 0,
	drawsAvoided = 0,
	lastFenSaved = nil,
	lastIssues = {},
}
M.Guardian = G

local REQUIRED = {
	{ key = "CFG",             label = "01 Config" },
	{ key = "BADGES",          label = "01 Badges" },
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
		if M[r.key] == nil then
			issues[#issues + 1] = "Hilang: " .. r.label .. " (" .. r.key .. ")"
		end
	end
	if M.CFG then
		if M.CFG.ANTI_DRAW == nil then M.CFG.ANTI_DRAW = true; G.repairs += 1 end
		if M.CFG.AUTOPLAY == nil then M.CFG.AUTOPLAY = false; G.repairs += 1 end
		if type(M.CFG.AUTOPLAY_DELAY) ~= "number" then M.CFG.AUTOPLAY_DELAY = 0.35; G.repairs += 1 end
		if type(M.CFG.CONTEMPT) ~= "number" then M.CFG.CONTEMPT = 55; G.repairs += 1 end
		if M.CFG.SHOW_FATAL_GAPS == nil then M.CFG.SHOW_FATAL_GAPS = true; G.repairs += 1 end
		if type(M.CFG.STOCKFISH_DEPTH) ~= "number" then M.CFG.STOCKFISH_DEPTH = 15; G.repairs += 1 end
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
		version = M.CFG and M.CFG.VERSION or "v22.0 APEX",
		depth = M.CFG and M.CFG.STOCKFISH_DEPTH or 15,
		antiDraw = M.CFG and M.CFG.ANTI_DRAW,
		contempt = M.CFG and M.CFG.CONTEMPT or 55,
		autoplay = M.CFG and M.CFG.AUTOPLAY or false,
		autoplayDelay = M.CFG and M.CFG.AUTOPLAY_DELAY or 0.35,
		hints = M.CFG and M.CFG.HINTS_ENABLED,
		badges = M.CFG and M.CFG.SHOW_BADGES,
		squares = M.CFG and M.CFG.SHOW_SQUARE_HIGHLIGHTS,
		gaps = M.CFG and M.CFG.SHOW_FATAL_GAPS,
		symbolMode = M.CFG and M.CFG.SYMBOL_MODE or "UNICODE",
		savedAt = os.time(),
	}
	env.__RoChessBackupCFG = cfgSnap

	local gameSnap = {
		fen = st and st.fen or nil,
		lastPly = st and st.lastPly or -1,
		prevCp = st and st.prevCp or 0,
		prevMate = st and st.prevMate or false,
		bestSug = st and st.prevSug or nil,
		drawsAvoided = G.drawsAvoided,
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
	if type(snap.depth) == "number" then M.CFG.STOCKFISH_DEPTH = snap.depth end
	if type(snap.antiDraw) == "boolean" then M.CFG.ANTI_DRAW = snap.antiDraw end
	if type(snap.autoplay) == "boolean" then M.CFG.AUTOPLAY = snap.autoplay end
	if type(snap.autoplayDelay) == "number" then M.CFG.AUTOPLAY_DELAY = snap.autoplayDelay end
	if type(snap.contempt) == "number" then M.CFG.CONTEMPT = snap.contempt end
	if type(snap.hints) == "boolean" then M.CFG.HINTS_ENABLED = snap.hints end
	if type(snap.badges) == "boolean" then M.CFG.SHOW_BADGES = snap.badges end
	if type(snap.squares) == "boolean" then M.CFG.SHOW_SQUARE_HIGHLIGHTS = snap.squares end
	if type(snap.gaps) == "boolean" then M.CFG.SHOW_FATAL_GAPS = snap.gaps end
	if type(snap.symbolMode) == "string" then M.CFG.SYMBOL_MODE = snap.symbolMode end
	G.repairs += 1
	return true
end

function G.getReport()
	local ah = M.ApiHealth or {}
	local ap = (M.CFG and M.CFG.AUTOPLAY) and "ON" or "OFF"
	return string.format(
		"[RoChess APEX v22.0] Uptime=%ds | AutoPlay=%s | Checks=%d | Repairs=%d | Backups=%d | DrawsAvoided=%d | Issues=%d | API=%s (SF=%d LC=%d CDB=%d)",
		os.time() - G.startedAt, ap, G.checks, G.repairs, G.backups, G.drawsAvoided, #G.lastIssues,
		tostring(ah.lastSource or "-"), ah.sfFail or 0, ah.lcFail or 0, ah.cdbFail or 0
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
				pcall(function() M.Overlay.gui.Parent = PG end)
				G.repairs += 1
			end
			if M.UIGui and M.UIGui.Parent == nil and PG then
				pcall(function() M.UIGui.Parent = PG end)
				G.repairs += 1
			end
			if M.State and M.State.lastBeat and (os.clock() - M.State.lastBeat) > 12 then
				warn("[RoChess APEX Guardian] Loop utama lambat/terhenti, memicu backup darurat.")
			end
			backupSnapshot()
		end)
		task.wait(3)
	end
end)

print("[RoChess v22.0 APEX-AUTO] Aktif | 5/5 Modul + Autoplay ON/OFF + Guardian")
print(G.getReport())
return M
