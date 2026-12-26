-- 05_guardian_backup.lua (v29.1 PURE-PURGE: Integrity Guard + Clean Stop)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02, 03 & 04 terlebih dahulu")
local Http = M.Services.HttpService
local PG = M.PlayerGui

local G = { alive = true, startedAt = os.time(), checks = 0, repairs = 0, backups = 0, lastIssues = {} }
M.Guardian = G

local REQUIRED = {
	"CFG", "BADGES", "THEMES", "BoardUtil", "MiniEngine", "Adapter", "analyzePosition", "scanFatalGaps", "Overlay", "UIGui"
}

local function checkIntegrity()
	if not M.Active then return end
	local issues = {}
	for _, key in ipairs(REQUIRED) do
		if M[key] == nil then issues[#issues + 1] = "Hilang: " .. key end
	end
	if M.tryHookGame and (not M.Engine or not M.App or not M.App.session) then
		if M.tryHookGame() then G.repairs += 1 end
	end
	if M.UIGui and not M.UIGui.Enabled then
		M.UIGui.Enabled = true
		G.repairs += 1
	end
	G.lastIssues = issues
end

local function backupSnapshot()
	if not M.Active or not M.CFG then return end
	local snap = {
		version = M.CFG.VERSION,
		theme = M.CFG.THEME_NAME,
		depth = M.CFG.STOCKFISH_DEPTH,
		timeBudget = M.CFG.LOCAL_TIME_BUDGET,
		autoplay = M.CFG.AUTOPLAY,
		savedAt = os.time(),
	}
	env.__RoChessBackupCFG = snap
	if type(writefile) == "function" then
		pcall(function() writefile(M.BACKUP_CFG_FILE, Http:JSONEncode(snap)) end)
	end
	G.backups += 1
end

function G.getReport()
	return string.format(
		"[RoChess v29.1] Up=%ds | Checks=%d | Repairs=%d | Issues=%d | API=%s",
		os.time() - G.startedAt, G.checks, G.repairs, #G.lastIssues, tostring(M.ApiHealth and M.ApiHealth.lastSource or "-")
	)
end

function G.stop()
	G.alive = false
	G.lastIssues = {}
end

task.spawn(function()
	while G.alive and M.Active do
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

print("[RoChess v29.1] 05_guardian_backup aktif")
print(G.getReport())
return M
