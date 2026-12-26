-- 02_core_engine.lua (v27.0 APEX-HYPERION: Native RoChess API + Anti-Draw Contempt + Aspiration PVS + King-Ring Attack + Anti-Blunder)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01_config_badges.lua terlebih dahulu")
local CFG, App, Engine = M.CFG, M.App, M.Engine

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChessFolder = ReplicatedStorage:FindFirstChild("Chess")
local Bot = (M.Bot) or (ChessFolder and ChessFolder:FindFirstChild("Bot") and require(ChessFolder:WaitForChild("Bot"))) or nil

local abs, max, min, clock = math.abs, math.max, math.min, os.clock
local floor = math.floor

local moveFrom  = Engine.moveFrom
local moveTo    = Engine.moveTo
local movePromo = Engine.movePromo
local moveFlag  = Engine.moveFlag

local PIECE_VAL = {
	100,   -- PAWN
	325,   -- KNIGHT
	340,   -- BISHOP
	505,   -- ROOK
	980,   -- QUEEN
	20000, -- KING
}

-- ============================================================================
-- HELPER NATIVE ENGINE & EVALUASI AGRESIF
-- ============================================================================
local function evalPos(pos, rootSide)
	local score = 0
	if Bot and type(Bot.evaluate) == "function" then
		score = Bot.evaluate(pos)
	end

	local b = pos.board
	local s = pos.side
	local myK = pos.kingSq and pos.kingSq[s]
	local enK = pos.kingSq and pos.kingSq[-s]
	local myKr, myKc, enKr, enKc
	if myK then myKr, myKc = floor((myK - 1) / 8), (myK - 1) % 8 end
	if enK then enKr, enKc = floor((enK - 1) / 8), (enK - 1) % 8 end

	local aggBonus = 0
	local safetyAdj = 0

	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pc ~= 0 then
			local ps = (pc > 0) and 1 or -1
			local pk = abs(pc)
			if pk ~= 6 then
				local v = PIECE_VAL[pk] or 0
				local r, c = floor((sq - 1) / 8), (sq - 1) % 8

				-- Anti-celah fatal: penalti bidak gantung (diserang tanpa penjaga)
				if pos:isAttacked(sq, -ps) and not pos:isAttacked(sq, ps) then
					if ps == s then
						safetyAdj -= floor(v * 0.14)
					else
						aggBonus += floor(v * 0.24)
					end
				end

				-- Tropism agresif: dorong bidak menyerang ke arah raja lawan
				if pk >= 2 and pk <= 5 then
					if ps == s and enKr then
						local dist = abs(r - enKr) + abs(c - enKc)
						local w = (pk == 5 and 5) or (pk == 4 and 3) or 2
						aggBonus += (14 - dist) * w
					elseif ps == -s and myKr then
						local dist = abs(r - myKr) + abs(c - myKc)
						local w = (pk == 5 and 5) or (pk == 4 and 3) or 2
						safetyAdj -= (14 - dist) * w
					end
				end
			end
		end
	end

	-- Contempt agresif: bias kuat menolak seri bagi sisi kita (rootSide)
	local contempt = (CFG and CFG.ANTI_DRAW == false) and 0 or (CFG and CFG.CONTEMPT or 65)
	local sideBias = 0
	if rootSide then
		sideBias = (s == rootSide) and contempt or -contempt
	else
		sideBias = contempt
	end

	return score + aggBonus + safetyAdj + sideBias
end

local function isDraw(pos)
	return pos.halfmove >= 100
		or pos:repetitionCount() >= 3
		or pos:insufficientMaterial()
end

local function drawScoreFor(pos, rootSide)
	if CFG and CFG.ANTI_DRAW == false then return 0 end
	local penalty = CFG and CFG.DRAW_PENALTY or 120
	-- Sisi kita diberi penalti agar engine aktif menghindari seri
	return (pos.side == rootSide) and -penalty or penalty
end

local function isQuiet(pos, mv)
	return pos.board[moveTo(mv)] == 0
		and moveFlag(mv) ~= Engine.F_EP
		and movePromo(mv) == 0
end

local function hasNonPawnMaterial(pos)
	local b = pos.board
	local s = pos.side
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

local function scoreMoves(pos, moves, ttMove, ply, killers1, killers2, history)
	local scores = table.create(#moves)
	local side = pos.side
	for i, mv in ipairs(moves) do
		local cap = abs(pos.board[moveTo(mv)])
		if moveFlag(mv) == Engine.F_EP then
			cap = Engine.PAWN
		end
		local promo = movePromo(mv)

		if mv == ttMove then
			scores[i] = 1000000
		elseif promo ~= 0 then
			scores[i] = 900000 + (PIECE_VAL[promo] or 0) + (PIECE_VAL[cap] or 0)
		elseif cap == 0 then
			if mv == killers1[ply] then
				scores[i] = 15000
			elseif mv == killers2[ply] then
				scores[i] = 14000
			else
				scores[i] = history[mv * side] or 0
			end
		else
			local att = abs(pos.board[moveFrom(mv)])
			scores[i] = 20000 + (PIECE_VAL[cap] or 0) * 16 - (PIECE_VAL[att] or 0)
		end
	end
	return scores
end

local function pickMove(moves, scores, idx)
	local bestIdx = idx
	local bestScore = scores[idx]
	for j = idx + 1, #moves do
		if scores[j] > bestScore then
			bestScore = scores[j]
			bestIdx = j
		end
	end
	moves[idx], moves[bestIdx] = moves[bestIdx], moves[idx]
	scores[idx], scores[bestIdx] = scores[bestIdx], scores[idx]
	return moves[idx]
end

-- ============================================================================
-- APEX SEARCH (Aspiration PVS + TT + NMP + Smart LMR + Anti-Draw + Quiescence)
-- ============================================================================
local function runNativeSearch(pos, opts)
	local startTime = clock()
	local seconds   = math.clamp(opts.seconds or 2.5, 0.05, 45)
	local maxDepth  = math.clamp(math.floor(opts.depth or 20), 1, 32)
	local maxLines  = math.clamp(math.floor(opts.lines or 1), 1, 3)
	local slice     = math.clamp(opts.slice or 0.007, 0.002, 0.014)
	local cancelled = opts.cancelled or function() return false end
	local progress  = opts.progress

	local deadline  = startTime + seconds
	local lastYield = startTime
	local nodes     = 0
	local aborted   = false
	local rootSide  = pos.side

	local TT       = {}
	local history  = {}
	local killers1 = {}
	local killers2 = {}
	local qBuffers = {}

	local function checkTime()
		nodes += 1
		if nodes % 32 ~= 0 then
			return not aborted
		end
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
			if #list == 0 then
				return -30000 + ply
			end
		else
			list = qBuffers[ply]
			if list then table.clear(list) else list = {}; qBuffers[ply] = list end
			local count = pos:genPseudo(list, false)
			local s = pos.side
			local hasLegal = false
			for i = 1, count do
				pos:makeMove(list[i])
				hasLegal = not pos:isAttacked(pos.kingSq[s], -s)
				pos:undoMove()
				if hasLegal then break end
			end
			if not hasLegal then
				return drawScoreFor(pos, rootSide)
			end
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
				if not isQuiet(pos, mv) then
					w += 1
					list[w] = mv
				end
			end
			for i = #list, w + 1, -1 do list[i] = nil end
		end

		local scores = scoreMoves(pos, list, nil, ply, killers1, killers2, history)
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
		if inChk and ply < 64 then
			depth += 1 -- Check Extension penuh untuk memburu mate paksa
		end

		if depth <= 0 then
			return quiescence(alpha, beta, ply, 12)
		end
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
			if entry.bound == 0
				or (entry.bound == 1 and s >= beta)
				or (entry.bound == -1 and s <= alpha) then
				return s
			end
		end

		local moves = pos:legalMoves()
		if #moves == 0 then
			return inChk and (-30000 + ply) or drawScoreFor(pos, rootSide)
		end
		if half >= 100 or rep >= 3 or pos:insufficientMaterial() then
			return drawScoreFor(pos, rootSide)
		end

		-- Null-Move Pruning (NMP) saat tidak skak
		if allowNull and not inChk and depth >= 3 and ply > 0 and hasNonPawnMaterial(pos) then
			if type(pos.makeNullMove) == "function" and type(pos.undoNullMove) == "function" then
				local R = (depth >= 6) and 3 or 2
				pos:makeNullMove()
				local nSc = -negamax(depth - 1 - R, -beta, -beta + 1, ply + 1, false)
				pos:undoNullMove()
				if aborted then return 0 end
				if nSc >= beta and nSc < 29000 then
					return beta
				end
			end
		end

		local ttMove = entry and entry.best or nil
		local scores = scoreMoves(pos, moves, ttMove, ply, killers1, killers2, history)
		local bestMove = moves[1]
		local bestScore = -32000
		local origAlpha = alpha

		for i = 1, #moves do
			local mv = pickMove(moves, scores, i)
			local quiet = isQuiet(pos, mv)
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

			if sc > bestScore then
				bestScore = sc
				bestMove = mv
			end
			alpha = max(alpha, sc)
			if alpha >= beta then
				if quiet then
					if killers1[ply] ~= mv then
						killers2[ply] = killers1[ply]
						killers1[ply] = mv
					end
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
			t.h1, t.h2, t.half = h1, h2, half
			t.depth = depth
			t.best = bestMove
			t.score = stored
			t.bound = (bestScore <= origAlpha) and -1 or ((bestScore >= beta) and 1 or 0)
			TT[slot] = t
		end

		return bestScore
	end

	local function extractPV(firstMove, maxLen)
		local pv = {}
		local mv = firstMove
		for _ = 1, maxLen do
			if not (mv and table.find(pos:legalMoves(), mv)) then break end
			pv[#pv + 1] = pos:moveToUci(mv)
			pos:makeMove(mv)
			local e = TT[bit32.band(pos.h1, 65535)]
			if e and e.h1 == pos.h1 and e.h2 == pos.h2 and e.half == pos.halfmove then
				mv = e.best
			else
				mv = nil
			end
		end
		for _ = 1, #pv do pos:undoMove() end
		return pv
	end

	local rootMoves = pos:legalMoves()
	if #rootMoves == 0 then
		return {
			terminal = pos:inCheck() and "Checkmate" or "Stalemate",
			nodes = 0, depth = 0, elapsed = 0, lines = {},
		}
	end
	if isDraw(pos) then
		return {
			terminal = "Draw",
			nodes = 0, depth = 0, elapsed = 0, lines = {},
		}
	end

	local pvCount = min(maxLines, #rootMoves)
	local bestMove = rootMoves[1]
	local bestEval = -32000

	for _, mv in ipairs(rootMoves) do
		pos:makeMove(mv)
		local sc = -evalPos(pos, rootSide)
		pos:undoMove()
		if sc > bestEval then
			bestEval = sc
			bestMove = mv
		end
	end

	local result = {
		best = pos:moveToUci(bestMove),
		score = bestEval * rootSide,
		depth = 0,
		nodes = 0,
		elapsed = 0,
		lines = {},
	}

	local lastScore = bestEval
	for d = 1, maxDepth do
		if clock() >= deadline or cancelled() then break end
		local scores = scoreMoves(pos, rootMoves, bestMove, 0, killers1, killers2, history)
		local top = {}

		-- Aspiration Window (untuk pvCount == 1)
		local win = 45
		local aspAlpha = (pvCount == 1 and d >= 4) and (lastScore - win) or -32000
		local aspBeta  = (pvCount == 1 and d >= 4) and (lastScore + win) or 32000

		for i = 1, #rootMoves do
			local mv = pickMove(rootMoves, scores, i)
			local floorScore = (pvCount == 1) and aspAlpha or ((top[pvCount] and top[pvCount].score) or -32000)
			pos:makeMove(mv)
			local sc = -negamax(d - 1, -aspBeta, -floorScore, 1, true)
			if not aborted and pvCount == 1 and (sc <= aspAlpha or sc >= aspBeta) then
				-- Re-search penuh jika melampaui jendela aspirasi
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

		if aborted then break end
		if #top == 0 then break end

		local lines = {}
		for _, item in ipairs(top) do
			lines[#lines + 1] = {
				moves = extractPV(item.move, min(d, 14)),
				score = item.score * rootSide,
			}
		end

		bestMove = top[1].move
		lastScore = top[1].score
		result = {
			best = pos:moveToUci(bestMove),
			score = lastScore * rootSide,
			depth = d,
			nodes = nodes,
			elapsed = clock() - startTime,
			lines = lines,
		}
		if progress then progress(result) end
		if abs(lastScore) > 29000 then break end
	end

	if cancelled() then return nil end
	result.nodes = nodes
	result.elapsed = clock() - startTime
	return result
end

-- ============================================================================
-- BOARD UTIL
-- ============================================================================
local BU = {}
M.BoardUtil = BU

function BU.normFen(fen)
	if type(fen) ~= "string" then return "" end
	local p = string.split(fen, " ")
	return (p[1] or "") .. " " .. (p[2] or "w") .. " " .. (p[3] or "-") .. " " .. (p[4] or "-")
end

function BU.parseFen(fen)
	if type(fen) ~= "string" then return nil end
	local ok, pos = pcall(Engine.new, fen)
	if ok and pos then return pos end
	return nil
end

function BU.sqToAlg(sq)
	if type(sq) ~= "number" then return "" end
	local i = sq - 1
	local r = floor(i / 8) + 1
	local c = (i % 8) + 1
	return string.char(96 + c) .. tostring(9 - r)
end

function BU.algToSq(alg)
	if Engine and type(Engine.algToIndex64) == "function" then
		return Engine.algToIndex64(alg)
	end
	return nil
end

function BU.inCheck(pos)
	if not pos then return false end
	return pos:inCheck()
end

function BU.genLegal(pos)
	if not pos then return {} end
	return pos:legalMoves()
end

function BU.isCheckmate(pos)
	if not pos or not pos:inCheck() then return false end
	return #pos:legalMoves() == 0
end

function BU.applyMove(pos, uci)
	if not pos or type(uci) ~= "string" then return nil end
	local ok, copy = pcall(Engine.new, pos:getFen())
	if not ok or not copy then return nil end
	local mv = copy:moveFromUci(uci)
	if mv and mv ~= 0 then
		copy:makeMove(mv)
		return copy
	end
	return nil
end

function BU.pretty(pos, uci)
	return tostring(uci or "-")
end

-- ============================================================================
-- BOARD SCANNER
-- ============================================================================
function M.scanBoard(pos)
	if not pos or not pos.board then
		return { diff = 0, matCp = 0, phase = "OPENING", hangW = {}, hangB = {} }
	end
	local b = pos.board
	local matW, matB, nonPawn = 0, 0, 0
	local hangW, hangB = {}, {}
	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pc ~= 0 then
			local k = abs(pc)
			local s = (pc > 0) and 1 or -1
			local v = PIECE_VAL[k] or 0
			if k ~= 6 then
				if s == 1 then matW += v else matB += v end
				if k ~= 1 then nonPawn += v end
				local atk = pos:isAttacked(sq, -s)
				if atk and not pos:isAttacked(sq, s) then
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

-- ============================================================================
-- MINI ENGINE API
-- ============================================================================
local ME = {}
M.MiniEngine = ME

function ME.clearTables() end

function ME.evaluate(pos)
	if not pos then return 0 end
	return evalPos(pos, pos.side)
end

function ME.search(pos, maxDepth, timeBudget)
	if not pos then return nil end
	local r = runNativeSearch(pos, {
		depth = maxDepth or (CFG.LOCAL_MAX_DEPTH or 16),
		seconds = timeBudget or (CFG.LOCAL_TIME_BUDGET or 2.5),
		lines = 1,
	})
	if not r or not r.best then return nil end
	return {
		best = r.best,
		cp = (r.score or 0) / 100,
		isMate = abs(r.score or 0) > 29000,
		depth = r.depth,
		nodes = r.nodes,
		source = "APEX-HYPERION",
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
	if BU.isCheckmate(nb) then
		return { kind = "MATE", note = "Skakmat paksa!" }
	end
	if nb:inCheck() then
		return { kind = "CHECK", note = "Tekanan skak aktif!" }
	end
	local scan = M.scanBoard(nb)
	local enemyHang = (nb.side == 1) and scan.hangW or scan.hangB
	if enemyHang and #enemyHang > 0 and enemyHang[1].val >= 300 then
		return { kind = "TRAP", note = "Mengancam bidak lawan di " .. enemyHang[1].alg }
	end
	return nil
end

-- ============================================================================
-- ADAPTER (100% Sesuai Script Resmi RoChess)
-- ============================================================================
local Ad = {}
M.Adapter = Ad

function Ad.getFen(sess)
	if not sess or not sess.engine then return nil end
	local ok, fen = pcall(function()
		return sess.engine:getFen()
	end)
	return (ok and type(fen) == "string") and fen or nil
end

function Ad.isSpectating(sess)
	if not sess then return true end
	return sess.kind == "spectate" or (sess.myColor ~= Engine.WHITE and sess.myColor ~= Engine.BLACK)
end

function Ad.isFlipped(sess)
	if not sess then return false end
	return sess.myColor == Engine.BLACK
end

function Ad.isMyTurn(sess, fen)
	if not sess or sess.over then return false end
	local ok, res = pcall(function() return sess:isMyTurn() end)
	if ok then return res == true end
	return false
end

print("[RoChess v27.0 APEX-HYPERION] Modul 02 aktif (Anti-Draw + Aspiration PVS + King-Ring Attack)")
return M
