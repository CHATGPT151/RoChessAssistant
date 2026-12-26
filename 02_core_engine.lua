-- 02_core_engine.lua (v28.0: 100% Native RoChess API + Upgraded PVS/Aspiration/NMP/LMR/Anti-Draw)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01_config_badges.lua terlebih dahulu")
local CFG = M.CFG

if not M.Engine and M.tryHookGame then M.tryHookGame() end
local Engine = M.Engine
local Bot = M.Bot

local abs, max, min, clock, floor = math.abs, math.max, math.min, os.clock, math.floor
local PIECE_VAL = { 100, 325, 340, 505, 980, 20000 }

local function getMoveAccessors()
	local e = M.Engine or Engine
	if not e then return nil end
	return e.moveFrom, e.moveTo, e.movePromo, e.moveFlag
end

local function evalPos(pos, rootSide)
	local bMod = M.Bot or Bot
	local score = (bMod and type(bMod.evaluate) == "function") and bMod.evaluate(pos) or 0
	local b = pos.board
	local s = pos.side
	local myK = pos.kingSq and pos.kingSq[s]
	local enK = pos.kingSq and pos.kingSq[-s]
	local myKr, myKc, enKr, enKc
	if myK then myKr, myKc = floor((myK - 1) / 8), (myK - 1) % 8 end
	if enK then enKr, enKc = floor((enK - 1) / 8), (enK - 1) % 8 end

	local aggBonus, safetyAdj = 0, 0
	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pc ~= 0 then
			local ps = (pc > 0) and 1 or -1
			local pk = abs(pc)
			if pk ~= 6 then
				local v = PIECE_VAL[pk] or 0
				local r, c = floor((sq - 1) / 8), (sq - 1) % 8
				if pos:isAttacked(sq, -ps) and not pos:isAttacked(sq, ps) then
					if ps == s then safetyAdj -= floor(v * 0.14)
					else aggBonus += floor(v * 0.24) end
				end
				if pk >= 2 and pk <= 5 then
					if ps == s and enKr then
						aggBonus += (14 - (abs(r - enKr) + abs(c - enKc))) * ((pk == 5 and 5) or (pk == 4 and 3) or 2)
					elseif ps == -s and myKr then
						safetyAdj -= (14 - (abs(r - myKr) + abs(c - myKc))) * ((pk == 5 and 5) or (pk == 4 and 3) or 2)
					end
				end
			end
		end
	end

	local contempt = (CFG.ANTI_DRAW == false) and 0 or (CFG.CONTEMPT or 65)
	local bias = rootSide and ((s == rootSide) and contempt or -contempt) or contempt
	return score + aggBonus + safetyAdj + bias
end

local function isDraw(pos)
	return pos.halfmove >= 100 or pos:repetitionCount() >= 3 or pos:insufficientMaterial()
end

local function drawScoreFor(pos, rootSide)
	if CFG.ANTI_DRAW == false then return 0 end
	local pen = CFG.DRAW_PENALTY or 120
	return (pos.side == rootSide) and -pen or pen
end

local function hasNonPawnMaterial(pos)
	local b, s = pos.board, pos.side
	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pc ~= 0 then
			if (s == 1 and pc >= 2 and pc <= 5) or (s == -1 and pc <= -2 and pc >= -5) then
				return true
			end
		end
	end
	return false
end

local function runNativeSearch(pos, opts)
	local e = M.Engine or Engine
	if not e then return nil end
	local mFrom, mTo, mPromo, mFlag = getMoveAccessors()
	if not (mFrom and mTo and mPromo and mFlag) then return nil end

	local startTime = clock()
	local seconds   = math.clamp(opts.seconds or 2.5, 0.05, 45)
	local maxDepth  = math.clamp(floor(opts.depth or 18), 1, 32)
	local maxLines  = math.clamp(floor(opts.lines or 1), 1, 3)
	local slice     = math.clamp(opts.slice or CFG.LOCAL_SLICE or 0.007, 0.002, 0.014)
	local cancelled = opts.cancelled or function() return false end
	local progress  = opts.progress

	local deadline, lastYield = startTime + seconds, startTime
	local nodes, aborted, rootSide = 0, false, pos.side
	local TT, history, killers1, killers2, qBuffers = {}, {}, {}, {}, {}

	local function isQuiet(mv)
		return pos.board[mTo(mv)] == 0 and mFlag(mv) ~= e.F_EP and mPromo(mv) == 0
	end

	local function scoreMoves(moves, ttMove, ply)
		local scores = table.create(#moves)
		local side = pos.side
		for i, mv in ipairs(moves) do
			local cap = abs(pos.board[mTo(mv)])
			if mFlag(mv) == e.F_EP then cap = e.PAWN end
			local promo = mPromo(mv)
			if mv == ttMove then scores[i] = 1000000
			elseif promo ~= 0 then scores[i] = 900000 + (PIECE_VAL[promo] or 0) + (PIECE_VAL[cap] or 0)
			elseif cap == 0 then
				if mv == killers1[ply] then scores[i] = 15000
				elseif mv == killers2[ply] then scores[i] = 14000
				else scores[i] = history[mv * side] or 0 end
			else
				local att = abs(pos.board[mFrom(mv)])
				scores[i] = 20000 + (PIECE_VAL[cap] or 0) * 16 - (PIECE_VAL[att] or 0)
			end
		end
		return scores
	end

	local function pickMove(moves, scores, idx)
		local bi, bs = idx, scores[idx]
		for j = idx + 1, #moves do
			if scores[j] > bs then bs, bi = scores[j], j end
		end
		moves[idx], moves[bi] = moves[bi], moves[idx]
		scores[idx], scores[bi] = scores[bi], scores[idx]
		return moves[idx]
	end

	local function checkTime()
		nodes += 1
		if nodes % 32 ~= 0 then return not aborted end
		local now = clock()
		if (now - lastYield) >= slice and now < deadline then
			task.wait()
			now = clock()
			lastYield = now
		end
		aborted = (now >= deadline) or cancelled()
		return not aborted
	end

	local function quiescence(alpha, beta, ply, qDepth)
		if not checkTime() then return 0 end
		local inChk = pos:inCheck()
		local list
		if inChk then
			list = pos:legalMoves()
			if #list == 0 then return -30000 + ply end
		else
			list = qBuffers[ply]
			if list then table.clear(list) else list = {}; qBuffers[ply] = list end
			local count = pos:genPseudo(list, false)
			local s, ok = pos.side, false
			for i = 1, count do
				pos:makeMove(list[i])
				ok = not pos:isAttacked(pos.kingSq[s], -s)
				pos:undoMove()
				if ok then break end
			end
			if not ok then return drawScoreFor(pos, rootSide) end
		end

		if isDraw(pos) then return drawScoreFor(pos, rootSide) end
		if ply >= 80 then return evalPos(pos, rootSide) end

		if not inChk then
			local stand = evalPos(pos, rootSide)
			if stand >= beta then return stand end
			alpha = max(alpha, stand)
			if qDepth <= 0 then return alpha end
			local w = 0
			for _, mv in ipairs(list) do
				if not isQuiet(mv) then w += 1; list[w] = mv end
			end
			for i = #list, w + 1, -1 do list[i] = nil end
		end

		local scores = scoreMoves(list, nil, ply)
		for i = 1, #list do
			local mv = pickMove(list, scores, i)
			local s = pos.side
			pos:makeMove(mv)
			local sc
			if inChk or not pos:isAttacked(pos.kingSq[s], -s) then
				sc = -quiescence(-beta, -alpha, ply + 1, qDepth - 1)
			end
			pos:undoMove()
			if aborted then return 0 end
			if sc then
				if sc >= beta then return sc end
				alpha = max(alpha, sc)
			end
		end
		return alpha
	end

	local function negamax(depth, alpha, beta, ply, allowNull)
		local inChk = pos:inCheck()
		if inChk and ply < 64 then depth += 1 end
		if depth <= 0 then return quiescence(alpha, beta, ply, 12) end
		if not checkTime() then return 0 end

		local h1, h2, half = pos.h1, pos.h2, pos.halfmove
		local slot = bit32.band(h1, 65535)
		local entry = TT[slot]
		local rep = pos:repetitionCount()
		if entry and (entry.h1 ~= h1 or entry.h2 ~= h2 or entry.half ~= half or rep > 1) then
			entry = nil
		end
		if entry and entry.depth >= depth then
			local s = entry.score
			if s > 29000 then s -= ply elseif s < -29000 then s += ply end
			if entry.bound == 0 or (entry.bound == 1 and s >= beta) or (entry.bound == -1 and s <= alpha) then
				return s
			end
		end

		local moves = pos:legalMoves()
		if #moves == 0 then return inChk and (-30000 + ply) or drawScoreFor(pos, rootSide) end
		if half >= 100 or rep >= 3 or pos:insufficientMaterial() then return drawScoreFor(pos, rootSide) end

		if allowNull and not inChk and depth >= 3 and ply > 0 and hasNonPawnMaterial(pos) then
			if type(pos.makeNullMove) == "function" and type(pos.undoNullMove) == "function" then
				local R = (depth >= 6) and 3 or 2
				pos:makeNullMove()
				local nSc = -negamax(depth - 1 - R, -beta, -beta + 1, ply + 1, false)
				pos:undoNullMove()
				if aborted then return 0 end
				if nSc >= beta and nSc < 29000 then return beta end
			end
		end

		local scores = scoreMoves(moves, entry and entry.best or nil, ply)
		local bestMove, bestScore, origAlpha = moves[1], -32000, alpha

		for i = 1, #moves do
			local mv = pickMove(moves, scores, i)
			local quiet = isQuiet(mv)
			pos:makeMove(mv)
			local sc
			if i == 1 then
				sc = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
			else
				local givesChk = pos:inCheck()
				local canReduce = (depth >= 3 and i >= 4 and quiet and not inChk and not givesChk
					and mv ~= killers1[ply] and mv ~= killers2[ply] and beta == alpha + 1)
				if canReduce then
					local red = (i >= 12 and depth >= 5) and 2 or 1
					sc = -negamax(depth - 1 - red, -alpha - 1, -alpha, ply + 1, true)
				end
				if not aborted and (sc == nil or sc > alpha) then
					sc = -negamax(depth - 1, -alpha - 1, -alpha, ply + 1, true)
					if not aborted and sc > alpha and sc < beta then
						sc = -negamax(depth - 1, -beta, -alpha, ply + 1, true)
					end
				end
			end
			pos:undoMove()
			if aborted then return 0 end

			if sc > bestScore then bestScore, bestMove = sc, mv end
			alpha = max(alpha, sc)
			if alpha >= beta then
				if quiet then
					if killers1[ply] ~= mv then killers2[ply], killers1[ply] = killers1[ply], mv end
					local hk = mv * pos.side
					history[hk] = min(12000, (history[hk] or 0) + depth * depth)
				end
				break
			end
		end

		if rep < 2 and (not entry or entry.depth <= depth) then
			local stored = bestScore
			if stored > 29000 then stored += ply elseif stored < -29000 then stored -= ply end
			local t = TT[slot] or {}
			t.h1, t.h2, t.half, t.depth, t.best, t.score = h1, h2, half, depth, bestMove, stored
			t.bound = (bestScore <= origAlpha) and -1 or ((bestScore >= beta) and 1 or 0)
			TT[slot] = t
		end
		return bestScore
	end

	local rootMoves = pos:legalMoves()
	if #rootMoves == 0 then
		return { terminal = pos:inCheck() and "Checkmate" or "Stalemate", nodes = 0, depth = 0, elapsed = 0, lines = {} }
	end
	if isDraw(pos) then
		return { terminal = "Draw", nodes = 0, depth = 0, elapsed = 0, lines = {} }
	end

	local pvCount = min(maxLines, #rootMoves)
	local bestMove, bestEval = rootMoves[1], -32000
	for _, mv in ipairs(rootMoves) do
		pos:makeMove(mv)
		local sc = -evalPos(pos, rootSide)
		pos:undoMove()
		if sc > bestEval then bestEval, bestMove = sc, mv end
	end

	local result = { best = pos:moveToUci(bestMove), score = bestEval * rootSide, depth = 0, nodes = 0, elapsed = 0, lines = {} }
	local lastScore = bestEval

	for d = 1, maxDepth do
		if clock() >= deadline or cancelled() then break end
		local scores = scoreMoves(rootMoves, bestMove, 0)
		local top = {}
		local win = 45
		local aspAlpha = (pvCount == 1 and d >= 4) and (lastScore - win) or -32000
		local aspBeta  = (pvCount == 1 and d >= 4) and (lastScore + win) or 32000

		for i = 1, #rootMoves do
			local mv = pickMove(rootMoves, scores, i)
			local floorScore = (pvCount == 1) and aspAlpha or ((top[pvCount] and top[pvCount].score) or -32000)
			pos:makeMove(mv)
			local sc = -negamax(d - 1, -aspBeta, -floorScore, 1, true)
			if not aborted and pvCount == 1 and (sc <= aspAlpha or sc >= aspBeta) then
				sc = -negamax(d - 1, -32000, 32000, 1, true)
			end
			pos:undoMove()
			if aborted then break end

			if #top < pvCount or sc > ((top[pvCount] and top[pvCount].score) or -32000) then
				top[#top + 1] = { move = mv, score = sc }
				table.sort(top, function(a, b) return a.score > b.score end)
				if #top > pvCount then table.remove(top) end
			end
		end
		if aborted or #top == 0 then break end

		bestMove, lastScore = top[1].move, top[1].score
		result = {
			best = pos:moveToUci(bestMove),
			score = lastScore * rootSide,
			depth = d,
			nodes = nodes,
			elapsed = clock() - startTime,
			lines = top,
		}
		if progress then progress(result) end
		if abs(lastScore) > 29000 then break end
	end

	if cancelled() then return nil end
	result.nodes = nodes
	result.elapsed = clock() - startTime
	return result
end

local BU = {}
M.BoardUtil = BU

function BU.normFen(fen)
	if type(fen) ~= "string" then return "" end
	local p = string.split(fen, " ")
	return (p[1] or "") .. " " .. (p[2] or "w") .. " " .. (p[3] or "-") .. " " .. (p[4] or "-")
end

function BU.parseFen(fen)
	local e = M.Engine or Engine
	if not e or type(fen) ~= "string" then return nil end
	local ok, pos = pcall(e.new, fen)
	return (ok and pos) or nil
end

function BU.sqToAlg(sq)
	if type(sq) ~= "number" then return "" end
	local i = sq - 1
	return string.char(96 + (i % 8) + 1) .. tostring(9 - (floor(i / 8) + 1))
end

function BU.algToSq(alg)
	local e = M.Engine or Engine
	if e and type(e.algToIndex64) == "function" then return e.algToIndex64(alg) end
	return nil
end

function BU.inCheck(pos) return (pos and pos.inCheck and pos:inCheck()) or false end
function BU.genLegal(pos) return (pos and pos.legalMoves and pos:legalMoves()) or {} end
function BU.isCheckmate(pos) return (pos and pos:inCheck() and #pos:legalMoves() == 0) or false end

function BU.applyMove(pos, uci)
	local e = M.Engine or Engine
	if not e or not pos or type(uci) ~= "string" then return nil end
	local ok, copy = pcall(e.new, pos:getFen())
	if not ok or not copy then return nil end
	local mv = copy:moveFromUci(uci)
	if mv and mv ~= 0 then copy:makeMove(mv); return copy end
	return nil
end

function BU.pretty(_, uci) return tostring(uci or "-") end

function M.scanBoard(pos)
	if not pos or not pos.board then
		return { diff = 0, matCp = 0, phase = "OPENING", hangW = {}, hangB = {} }
	end
	local b, matW, matB, nonPawn = pos.board, 0, 0, 0
	local hangW, hangB = {}, {}
	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pc ~= 0 then
			local k, s = abs(pc), (pc > 0) and 1 or -1
			local v = PIECE_VAL[k] or 0
			if k ~= 6 then
				if s == 1 then matW += v else matB += v end
				if k ~= 1 then nonPawn += v end
				if pos:isAttacked(sq, -s) and not pos:isAttacked(sq, s) then
					local item = { sq = sq, alg = BU.sqToAlg(sq), val = v, undef = true }
					if s == 1 then hangW[#hangW + 1] = item else hangB[#hangB + 1] = item end
				end
			end
		end
	end
	table.sort(hangW, function(a, b2) return a.val > b2.val end)
	table.sort(hangB, function(a, b2) return a.val > b2.val end)
	local phase = (nonPawn <= 1400) and "ENDGAME" or ((nonPawn <= 3400) and "MIDDLEGAME" or "OPENING")
	return {
		diff = floor((matW - matB) / 100 + (matW >= matB and 0.5 or -0.5)),
		matCp = matW - matB,
		phase = phase,
		hangW = hangW,
		hangB = hangB,
	}
end

local ME = {}
M.MiniEngine = ME
function ME.clearTables() end
function ME.evaluate(pos) return pos and evalPos(pos, pos.side) or 0 end

function ME.search(pos, maxDepth, timeBudget)
	if not pos then return nil end
	local r = runNativeSearch(pos, {
		depth = maxDepth or CFG.LOCAL_MAX_DEPTH or 18,
		seconds = timeBudget or CFG.LOCAL_TIME_BUDGET or 2.8,
		lines = 1,
	})
	if not r or not r.best then return nil end
	return {
		best = r.best,
		cp = (r.score or 0) / 100,
		isMate = abs(r.score or 0) > 29000,
		depth = r.depth,
		nodes = r.nodes,
		source = "APEX-NATIVE",
	}
end

function ME.predictThreat(pos, myUci)
	local nb = BU.applyMove(pos, myUci)
	if not nb then return nil end
	local r = ME.search(nb, 3, 0.25)
	if not r or not r.best then return nil end
	return { uci = r.best, pretty = r.best, isMate = r.isMate }
end

function ME.scanTrap(pos, myUci)
	local nb = BU.applyMove(pos, myUci)
	if not nb then return nil end
	if BU.isCheckmate(nb) then return { kind = "MATE", note = "Skakmat paksa!" } end
	if nb:inCheck() then return { kind = "CHECK", note = "Tekanan skak aktif!" } end
	local scan = M.scanBoard(nb)
	local enemyHang = (nb.side == 1) and scan.hangW or scan.hangB
	if enemyHang and #enemyHang > 0 and enemyHang[1].val >= 300 then
		return { kind = "TRAP", note = "Mengancam bidak di " .. enemyHang[1].alg }
	end
	return nil
end

local Ad = {}
M.Adapter = Ad

function Ad.getFen(sess)
	if not sess or not sess.engine then return nil end
	local ok, fen = pcall(function() return sess.engine:getFen() end)
	return (ok and type(fen) == "string") and fen or nil
end

function Ad.isSpectating(sess)
	local e = M.Engine or Engine
	if not sess or not e then return true end
	return sess.kind == "spectate" or (sess.myColor ~= e.WHITE and sess.myColor ~= e.BLACK)
end

function Ad.isFlipped(sess)
	local e = M.Engine or Engine
	return (sess and e) and (sess.myColor == e.BLACK) or false
end

function Ad.isMyTurn(sess)
	if not sess or sess.over then return false end
	local ok, res = pcall(function() return sess:isMyTurn() end)
	return ok and (res == true)
end

print("[RoChess v28.0] 02_core_engine aktif (Native API)")
return M
