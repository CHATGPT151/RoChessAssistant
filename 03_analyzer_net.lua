-- 03_analyzer_net.lua (v28.0: Analyzer, Pure Move-Feedback Badges, Fatal Gap Scanner, Analytics)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01 & 02 terlebih dahulu")
local CFG, B, BU, ME = M.CFG, M.BADGES, M.BoardUtil, M.MiniEngine

M.ApiHealth = { lastSource = "APEX-NATIVE", lastDepth = 0 }

M.Analytics = {
	toWin = function(cp, isMate, mySide)
		if isMate then
			local w = (cp >= 0) and 100 or 0
			return (mySide == 1) and w or (100 - w)
		end
		local p = 50 + 50 * (2 / (1 + math.exp(-0.4 * (cp or 0))) - 1)
		return math.clamp(p, 1, 99)
	end,
	elo = function(acc, cpl)
		local est = 2400 - (cpl or 40) * 14 + ((acc or 80) - 80) * 18
		return math.clamp(math.floor(est / 10 + 0.5) * 10, 400, 3200)
	end,
}

function M.analyzePosition(fen, targetDepth, bs, _seenFens)
	local pos = bs or BU.parseFen(fen)
	if not pos then return nil end
	local budget = math.clamp((targetDepth or 16) * 0.14, 0.35, CFG.LOCAL_TIME_BUDGET or 2.8)
	local res = ME.search(pos, targetDepth or CFG.STOCKFISH_DEPTH or 18, budget)
	if res then
		M.ApiHealth.lastSource = res.source or "APEX-NATIVE"
		M.ApiHealth.lastDepth = res.depth or 0
		res.drawAvoided = (CFG.ANTI_DRAW == true)
	end
	return res
end

function M.analyzeMove(_bs, uci)
	if type(uci) ~= "string" or #uci < 4 then return { squares = {} } end
	return { squares = { uci:sub(1, 2), uci:sub(3, 4) } }
end

function M.scanFatalGaps(pos, mySide)
	local scan = M.scanBoard(pos)
	local gaps = {}
	local myHang = (mySide == 1) and scan.hangW or scan.hangB
	local enHang = (mySide == 1) and scan.hangB or scan.hangW
	for i = 1, math.min(#myHang, 2) do
		gaps[#gaps + 1] = { alg = myHang[i].alg, tag = "danger" }
	end
	for i = 1, math.min(#enHang, 2) do
		gaps[#gaps + 1] = { alg = enHang[i].alg, tag = "target" }
	end
	return gaps
end

function M.classifyHint(pos, uci, cp, isMate, _book, trapInfo, drawAvoided)
	local motifs = M.analyzeMove(pos, uci)
	if isMate then
		if trapInfo and trapInfo.kind == "MATE" then return B.CHECKMATE, motifs end
		return B.MATE_NET, motifs
	end
	if trapInfo and trapInfo.kind == "TRAP" then return B.SHARP, motifs end
	if trapInfo and trapInfo.kind == "CHECK" then return B.INITIATIVE, motifs end
	local absCp = math.abs(cp or 0)
	if absCp >= 5.0 then return B.WINNING, motifs end
	if absCp >= 2.2 then return B.CLEAR_ADV, motifs end
	if absCp >= 0.8 then return B.SLIGHT_ADV, motifs end
	if drawAvoided then return B.ANTI_DRAW, motifs end
	return B.BEST, motifs
end

function M.classifyPlayed(prevBs, uci, prevCp, curCp, prevMate, curMate, sugUci, moverSide)
	local motifs = M.analyzeMove(prevBs, uci)
	local delta = (curCp - prevCp) * (moverSide or 1)
	local loss = math.max(0, -delta)
	local acc = math.clamp(100 - loss * 18, 0, 100)

	if prevMate and not curMate and delta < -2 then
		return B.MISSED_WIN, 20, loss, motifs
	end
	if sugUci and uci == sugUci then
		return B.BEST, 100, 0, motifs
	end
	if loss <= 0.15 then return B.EXCELLENT, acc, loss, motifs end
	if loss <= 0.45 then return B.GOOD, acc, loss, motifs end
	if loss <= 1.00 then return B.INACCURACY, acc, loss, motifs end
	if loss <= 2.20 then return B.MISTAKE, acc, loss, motifs end
	if loss <= 4.50 then return B.BLUNDER, acc, loss, motifs end
	return B.MEGA_BLUNDER, acc, loss, motifs
end

print("[RoChess v28.0] 03_analyzer_net aktif")
return M
