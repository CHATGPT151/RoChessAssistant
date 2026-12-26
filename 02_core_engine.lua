-- 02_core_engine.lua (v25.0 HYPERION-CORE: PVS, TT, NMP, LMR, Quiescence, Aggressive King-Safety & Gap-Closing Eval)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01_config_badges.lua terlebih dahulu")
local CFG, App, Engine = M.CFG, M.App, M.Engine

local INF = 1000000
local MATE = 900000

-- Nilai materi (centipawns)
local PIECE_VAL = {
	P = 100, N = 325, B = 340, R = 505, Q = 980, K = 20000,
	p = 100, n = 325, b = 340, r = 505, q = 980, k = 20000,
}
local ABS_VAL = { P = 100, N = 325, B = 340, R = 505, Q = 980, K = 20000 }

-- Piece-Square Tables (sudut pandang Putih, index 1..64 dari a8..h1)
local PST_P = {
	 0,  0,  0,  0,  0,  0,  0,  0,
	55, 60, 62, 65, 65, 62, 60, 55,
	18, 22, 28, 38, 38, 28, 22, 18,
	 8, 12, 18, 30, 30, 18, 12,  8,
	 2,  4, 12, 26, 26, 12,  4,  2,
	 4, -4, -6,  4,  4, -6, -4,  4,
	 6, 10, 10,-22,-22, 10, 10,  6,
	 0,  0,  0,  0,  0,  0,  0,  0,
}
local PST_N = {
	-50,-38,-28,-28,-28,-28,-38,-50,
	-38,-18,  2,  6,  6,  2,-18,-38,
	-28,  6, 18, 22, 22, 18,  6,-28,
	-28,  8, 22, 28, 28, 22,  8,-28,
	-28,  4, 22, 28, 28, 22,  4,-28,
	-28,  6, 16, 20, 20, 16,  6,-28,
	-38,-18,  0,  4,  4,  0,-18,-38,
	-50,-38,-28,-28,-28,-28,-38,-50,
}
local PST_B = {
	-22,-12,-12,-12,-12,-12,-12,-22,
	-12,  4,  2,  2,  2,  2,  4,-12,
	-12,  6, 12, 14, 14, 12,  6,-12,
	-12,  8, 12, 16, 16, 12,  8,-12,
	-12,  4, 14, 16, 16, 14,  4,-12,
	-12, 10, 10, 12, 12, 10, 10,-12,
	-12,  8,  2,  2,  2,  2,  8,-12,
	-22,-12,-12,-12,-12,-12,-12,-22,
}
local PST_R = {
	 4,  6,  8, 12, 12,  8,  6,  4,
	16, 22, 22, 24, 24, 22, 22, 16,
	-4,  0,  0,  2,  2,  0,  0, -4,
	-4,  0,  0,  2,  2,  0,  0, -4,
	-4,  0,  0,  2,  2,  0,  0, -4,
	-4,  0,  0,  2,  2,  0,  0, -4,
	-4,  0,  0,  4,  4,  0,  0, -4,
	 0,  0,  4, 10, 10,  4,  0,  0,
}
local PST_Q = {
	-20,-10,-10, -4, -4,-10,-10,-20,
	-10,  2,  2,  2,  2,  2,  2,-10,
	-10,  2,  8,  8,  8,  8,  2,-10,
	 -4,  2,  8, 10, 10,  8,  2, -4,
	  0,  2,  8, 10, 10,  8,  2, -4,
	-10,  6,  8,  8,  8,  8,  2,-10,
	-10,  2,  6,  2,  2,  2,  2,-10,
	-20,-10,-10, -4, -4,-10,-10,-20,
}
local PST_K_MG = {
	-35,-45,-45,-55,-55,-45,-45,-35,
	-35,-45,-45,-55,-55,-45,-45,-35,
	-35,-45,-45,-55,-55,-45,-45,-35,
	-35,-45,-45,-55,-55,-45,-45,-35,
	-25,-35,-35,-45,-45,-35,-35,-25,
	-15,-22,-22,-25,-25,-22,-22,-15,
	 18, 16,  0, -2, -2,  0, 16, 18,
	 22, 32, 10, -2, -2, 10, 32, 22,
}
local PST_K_EG = {
	-45,-30,-20,-15,-15,-20,-30,-45,
	-30,-15,  5, 12, 12,  5,-15,-30,
	-20,  5, 22, 28, 28, 22,  5,-20,
	-15, 12, 28, 36, 36, 28, 12,-15,
	-15, 12, 28, 36, 36, 28, 12,-15,
	-20,  5, 22, 28, 28, 22,  5,-20,
	-30,-15,  0,  0,  0,  0,-15,-30,
	-45,-30,-25,-20,-20,-25,-30,-45,
}

local PST_MAP = { P = PST_P, N = PST_N, B = PST_B, R = PST_R, Q = PST_Q }

-- ============================================================================
-- BOARD UTIL
-- ============================================================================
local BU = {}
M.BoardUtil = BU

local function sqToRC(sq)
	local i = sq - 1
	return math.floor(i / 8) + 1, (i % 8) + 1 -- row 1=rank8..8=rank1, col 1=a..8=h
end
local function rcToSq(r, c)
	return (r - 1) * 8 + c
end

function BU.sqToAlg(sq)
	local r, c = sqToRC(sq)
	return string.char(96 + c) .. tostring(9 - r)
end

function BU.algToSq(alg)
	if type(alg) ~= "string" or #alg < 2 then return nil end
	local c = string.byte(alg:sub(1, 1):lower()) - 96
	local rank = tonumber(alg:sub(2, 2))
	if not rank or c < 1 or c > 8 or rank < 1 or rank > 8 then return nil end
	return rcToSq(9 - rank, c)
end

function BU.normFen(fen)
	if type(fen) ~= "string" then return "" end
	local p = string.split(fen, " ")
	return (p[1] or "") .. " " .. (p[2] or "w") .. " " .. (p[3] or "-") .. " " .. (p[4] or "-")
end

local function pieceSide(pc)
	if not pc then return 0 end
	local b = string.byte(pc)
	return (b >= 65 and b <= 90) and 1 or -1
end

local function pieceKind(pc)
	return pc and string.upper(pc) or nil
end

function BU.parseFen(fen)
	if type(fen) ~= "string" then return nil end
	local parts = string.split(fen, " ")
	local placement = parts[1]
	if not placement then return nil end

	local board = {}
	local wKing, bKing
	local sq = 1
	for i = 1, #placement do
		local ch = placement:sub(i, i)
		if ch == "/" then
			-- next rank
		elseif ch >= "1" and ch <= "8" then
			local skip = tonumber(ch) or 0
			for _ = 1, skip do board[sq] = false; sq += 1 end
		else
			board[sq] = ch
			if ch == "K" then wKing = sq
			elseif ch == "k" then bKing = sq end
			sq += 1
		end
	end
	while sq <= 64 do board[sq] = false; sq += 1 end

	local turn = (parts[2] == "b") and -1 or 1
	local castle = parts[3] or "-"
	local ep = (parts[4] and parts[4] ~= "-") and BU.algToSq(parts[4]) or nil
	return {
		board = board,
		turn = turn,
		castle = castle,
		ep = ep,
		wKing = wKing,
		bKing = bKing,
		half = tonumber(parts[5]) or 0,
		full = tonumber(parts[6]) or 1,
	}
end

local KNIGHT_DIRS = { {-2,-1},{-2,1},{-1,-2},{-1,2},{1,-2},{1,2},{2,-1},{2,1} }
local BISHOP_DIRS = { {-1,-1},{-1,1},{1,-1},{1,1} }
local ROOK_DIRS   = { {-1,0},{1,0},{0,-1},{0,1} }
local KING_DIRS   = { {-1,-1},{-1,0},{-1,1},{0,-1},{0,1},{1,-1},{1,0},{1,1} }

local function isSquareAttacked(bs, sq, bySide)
	local b = bs.board
	local r, c = sqToRC(sq)
	-- Pawns
	local pRow = (bySide == 1) and (r + 1) or (r - 1)
	if pRow >= 1 and pRow <= 8 then
		local pChar = (bySide == 1) and "P" or "p"
		if c > 1 and b[rcToSq(pRow, c - 1)] == pChar then return true end
		if c < 8 and b[rcToSq(pRow, c + 1)] == pChar then return true end
	end
	-- Knights
	local nChar = (bySide == 1) and "N" or "n"
	for i = 1, 8 do
		local nr, nc = r + KNIGHT_DIRS[i][1], c + KNIGHT_DIRS[i][2]
		if nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 then
			if b[rcToSq(nr, nc)] == nChar then return true end
		end
	end
	-- Bishops / Queens
	local bChar = (bySide == 1) and "B" or "b"
	local qChar = (bySide == 1) and "Q" or "q"
	for i = 1, 4 do
		local dr, dc = BISHOP_DIRS[i][1], BISHOP_DIRS[i][2]
		local nr, nc = r + dr, c + dc
		while nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 do
			local pc = b[rcToSq(nr, nc)]
			if pc then
				if pc == bChar or pc == qChar then return true end
				break
			end
			nr += dr; nc += dc
		end
	end
	-- Rooks / Queens
	local rChar = (bySide == 1) and "R" or "r"
	for i = 1, 4 do
		local dr, dc = ROOK_DIRS[i][1], ROOK_DIRS[i][2]
		local nr, nc = r + dr, c + dc
		while nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 do
			local pc = b[rcToSq(nr, nc)]
			if pc then
				if pc == rChar or pc == qChar then return true end
				break
			end
			nr += dr; nc += dc
		end
	end
	-- King
	local kChar = (bySide == 1) and "K" or "k"
	for i = 1, 8 do
		local nr, nc = r + KING_DIRS[i][1], c + KING_DIRS[i][2]
		if nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 then
			if b[rcToSq(nr, nc)] == kChar then return true end
		end
	end
	return false
end

function BU.inCheck(bs, side)
	local ksq = (side == 1) and bs.wKing or bs.bKing
	if not ksq then return false end
	return isSquareAttacked(bs, ksq, -side)
end

local function makeMoveMut(bs, mv)
	local b = bs.board
	local f, t = mv.f, mv.t
	local pc = b[f]
	local cap = b[t]
	local undo = {
		f = f, t = t, pc = pc, cap = cap,
		castle = bs.castle, ep = bs.ep, turn = bs.turn,
		wKing = bs.wKing, bKing = bs.bKing,
		epCapSq = nil, epCapPc = nil,
		rkFrom = nil, rkTo = nil,
	}

	b[f] = false
	if mv.promo then
		b[t] = (bs.turn == 1) and string.upper(mv.promo) or string.lower(mv.promo)
	else
		b[t] = pc
	end

	-- En passant capture
	if mv.ep then
		local er, ec = sqToRC(t)
		local capSq = rcToSq(bs.turn == 1 and er + 1 or er - 1, ec)
		undo.epCapSq = capSq
		undo.epCapPc = b[capSq]
		b[capSq] = false
	end

	-- Castling
	if mv.castle then
		if t == 63 then undo.rkFrom, undo.rkTo = 64, 62
		elseif t == 59 then undo.rkFrom, undo.rkTo = 57, 60
		elseif t == 7 then undo.rkFrom, undo.rkTo = 8, 6
		elseif t == 3 then undo.rkFrom, undo.rkTo = 1, 4 end
		if undo.rkFrom then
			b[undo.rkTo] = b[undo.rkFrom]
			b[undo.rkFrom] = false
		end
	end

	if pc == "K" then bs.wKing = t
	elseif pc == "k" then bs.bKing = t end

	-- Update castling rights
	local cst = bs.castle
	if cst ~= "-" then
		if f == 61 or t == 61 then cst = cst:gsub("[KQ]", "") end
		if f == 5 or t == 5 then cst = cst:gsub("[kq]", "") end
		if f == 64 or t == 64 then cst = cst:gsub("K", "") end
		if f == 57 or t == 57 then cst = cst:gsub("Q", "") end
		if f == 8 or t == 8 then cst = cst:gsub("k", "") end
		if f == 1 or t == 1 then cst = cst:gsub("q", "") end
		bs.castle = (cst == "") and "-" or cst
	end

	-- Update ep target
	bs.ep = nil
	if (pc == "P" or pc == "p") and math.abs(t - f) == 16 then
		bs.ep = math.floor((f + t) * 0.5)
	end

	bs.turn = -bs.turn
	return undo
end

local function undoMoveMut(bs, u)
	local b = bs.board
	b[u.f] = u.pc
	b[u.t] = u.cap
	if u.epCapSq then b[u.epCapSq] = u.epCapPc end
	if u.rkFrom then b[u.rkFrom] = b[u.rkTo]; b[u.rkTo] = false end
	bs.castle = u.castle
	bs.ep = u.ep
	bs.turn = u.turn
	bs.wKing = u.wKing
	bs.bKing = u.bKing
end

local function genPseudo(bs, capsOnly)
	local moves = {}
	local b, side = bs.board, bs.turn
	for sq = 1, 64 do
		local pc = b[sq]
		if pc and pieceSide(pc) == side then
			local k = pieceKind(pc)
			local r, c = sqToRC(sq)
			if k == "P" then
				local dir = (side == 1) and -1 or 1
				local nr = r + dir
				local startRow = (side == 1) and 7 or 2
				local promoRow = (side == 1) and 1 or 8
				if nr >= 1 and nr <= 8 then
					-- Captures
					for _, dc in ipairs({-1, 1}) do
						local nc = c + dc
						if nc >= 1 and nc <= 8 then
							local tsq = rcToSq(nr, nc)
							local tgt = b[tsq]
							if tgt and pieceSide(tgt) == -side then
								if nr == promoRow then
									for _, pr in ipairs({"q","r","b","n"}) do
										moves[#moves + 1] = { f = sq, t = tsq, promo = pr, cap = tgt }
									end
								else
									moves[#moves + 1] = { f = sq, t = tsq, cap = tgt }
								end
							elseif bs.ep and tsq == bs.ep then
								moves[#moves + 1] = { f = sq, t = tsq, ep = true, cap = (side == 1 and "p" or "P") }
							end
						end
					end
					-- Pushes
					local tsq = rcToSq(nr, c)
					if not b[tsq] then
						if nr == promoRow then
							for _, pr in ipairs({"q","r","b","n"}) do
								moves[#moves + 1] = { f = sq, t = tsq, promo = pr }
							end
						elseif not capsOnly then
							moves[#moves + 1] = { f = sq, t = tsq }
							if r == startRow then
								local tsq2 = rcToSq(r + dir * 2, c)
								if not b[tsq2] then moves[#moves + 1] = { f = sq, t = tsq2 } end
							end
						end
					end
				end
			elseif k == "N" then
				for i = 1, 8 do
					local nr, nc = r + KNIGHT_DIRS[i][1], c + KNIGHT_DIRS[i][2]
					if nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 then
						local tsq = rcToSq(nr, nc)
						local tgt = b[tsq]
						if not tgt then
							if not capsOnly then moves[#moves + 1] = { f = sq, t = tsq } end
						elseif pieceSide(tgt) == -side then
							moves[#moves + 1] = { f = sq, t = tsq, cap = tgt }
						end
					end
				end
			elseif k == "B" or k == "R" or k == "Q" then
				local dirs = (k == "B") and BISHOP_DIRS or ((k == "R") and ROOK_DIRS or KING_DIRS)
				for i = 1, #dirs do
					local dr, dc = dirs[i][1], dirs[i][2]
					local nr, nc = r + dr, c + dc
					while nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 do
						local tsq = rcToSq(nr, nc)
						local tgt = b[tsq]
						if not tgt then
							if not capsOnly then moves[#moves + 1] = { f = sq, t = tsq } end
						else
							if pieceSide(tgt) == -side then
								moves[#moves + 1] = { f = sq, t = tsq, cap = tgt }
							end
							break
						end
						nr += dr; nc += dc
					end
				end
			elseif k == "K" then
				for i = 1, 8 do
					local nr, nc = r + KING_DIRS[i][1], c + KING_DIRS[i][2]
					if nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 then
						local tsq = rcToSq(nr, nc)
						local tgt = b[tsq]
						if not tgt then
							if not capsOnly then moves[#moves + 1] = { f = sq, t = tsq } end
						elseif pieceSide(tgt) == -side then
							moves[#moves + 1] = { f = sq, t = tsq, cap = tgt }
						end
					end
				end
				if not capsOnly and bs.castle ~= "-" and not BU.inCheck(bs, side) then
					if side == 1 and sq == 61 then
						if bs.castle:find("K", 1, true) and not b[62] and not b[63] and b[64] == "R" then
							if not isSquareAttacked(bs, 62, -1) and not isSquareAttacked(bs, 63, -1) then
								moves[#moves + 1] = { f = 61, t = 63, castle = true }
							end
						end
						if bs.castle:find("Q", 1, true) and not b[60] and not b[59] and not b[58] and b[57] == "R" then
							if not isSquareAttacked(bs, 60, -1) and not isSquareAttacked(bs, 59, -1) then
								moves[#moves + 1] = { f = 61, t = 59, castle = true }
							end
						end
					elseif side == -1 and sq == 5 then
						if bs.castle:find("k", 1, true) and not b[6] and not b[7] and b[8] == "r" then
							if not isSquareAttacked(bs, 6, 1) and not isSquareAttacked(bs, 7, 1) then
								moves[#moves + 1] = { f = 5, t = 7, castle = true }
							end
						end
						if bs.castle:find("q", 1, true) and not b[4] and not b[3] and not b[2] and b[1] == "r" then
							if not isSquareAttacked(bs, 4, 1) and not isSquareAttacked(bs, 3, 1) then
								moves[#moves + 1] = { f = 5, t = 3, castle = true }
							end
						end
					end
				end
			end
		end
	end
	return moves
end

function BU.genLegal(bs)
	local pseudo = genPseudo(bs, false)
	local legal = {}
	local mover = bs.turn
	for i = 1, #pseudo do
		local mv = pseudo[i]
		local u = makeMoveMut(bs, mv)
		if not BU.inCheck(bs, mover) then
			mv.uci = BU.sqToAlg(mv.f) .. BU.sqToAlg(mv.t) .. (mv.promo or "")
			legal[#legal + 1] = mv
		end
		undoMoveMut(bs, u)
	end
	return legal
end

function BU.isCheckmate(bs)
	if not BU.inCheck(bs, bs.turn) then return false end
	return #BU.genLegal(bs) == 0
end

function BU.applyMove(bs, uci)
	if not bs or type(uci) ~= "string" or #uci < 4 then return nil end
	local legal = BU.genLegal(bs)
	for i = 1, #legal do
		if legal[i].uci == uci:lower() then
			local nb = {
				board = table.clone(bs.board),
				turn = bs.turn, castle = bs.castle, ep = bs.ep,
				wKing = bs.wKing, bKing = bs.bKing, half = bs.half, full = bs.full,
			}
			makeMoveMut(nb, legal[i])
			return nb
		end
	end
	return nil
end

function BU.pretty(bs, uci)
	if type(uci) ~= "string" or #uci < 4 then return tostring(uci or "-") end
	local f = BU.algToSq(uci:sub(1, 2))
	local t = BU.algToSq(uci:sub(3, 4))
	if not bs or not f or not t then return uci end
	local pc = bs.board[f]
	if not pc then return uci end
	local k = pieceKind(pc)
	if k == "K" and math.abs(t - f) == 2 then
		return (t > f) and "O-O" or "O-O-O"
	end
	local cap = bs.board[t] or (k == "P" and bs.ep == t)
	local promo = (#uci >= 5) and ("=" .. string.upper(uci:sub(5, 5))) or ""
	if k == "P" then
		return (cap and (uci:sub(1, 1) .. "x" .. uci:sub(3, 4)) or uci:sub(3, 4)) .. promo
	end
	return k .. (cap and "x" or "") .. uci:sub(3, 4) .. promo
end

-- ============================================================================
-- BOARD SCANNER (Hanging pieces, Phase, Material Diff)
-- ============================================================================
function M.scanBoard(bs)
	local b = bs.board
	local matW, matB, nonPawn = 0, 0, 0
	local hangW, hangB = {}, {}
	for sq = 1, 64 do
		local pc = b[sq]
		if pc then
			local s = pieceSide(pc)
			local k = pieceKind(pc)
			local v = ABS_VAL[k] or 0
			if k ~= "K" then
				if s == 1 then matW += v else matB += v end
				if k ~= "P" then nonPawn += v end
				local atk = isSquareAttacked(bs, sq, -s)
				if atk then
					local def = isSquareAttacked(bs, sq, s)
					if not def then
						local item = { sq = sq, alg = BU.sqToAlg(sq), val = v, undef = true, pc = pc }
						if s == 1 then hangW[#hangW + 1] = item else hangB[#hangB + 1] = item end
					end
				end
			end
		end
	end
	table.sort(hangW, function(a, b2) return a.val > b2.val end)
	table.sort(hangB, function(a, b2) return a.val > b2.val end)
	local phase = (nonPawn <= 1400) and "ENDGAME" or ((nonPawn <= 3400) and "MIDDLEGAME" or "OPENING")
	return {
		diff = math.floor((matW - matB) / 100 + (matW >= matB and 0.5 or -0.5)),
		matCp = matW - matB,
		phase = phase,
		hangW = hangW,
		hangB = hangB,
	}
end

-- ============================================================================
-- HYPERION-CORE LOCAL ENGINE (PVS + TT + NMP + LMR + Quiescence + Sharp Eval)
-- ============================================================================
local ME = {}
M.MiniEngine = ME

local TT = {}
local KILLERS = {}
local HISTORY = {}
local ttCount = 0
local TT_MAX = 45000

local TT_EXACT, TT_LOWER, TT_UPPER = 0, 1, 2

function ME.clearTables()
	table.clear(TT)
	table.clear(KILLERS)
	table.clear(HISTORY)
	ttCount = 0
end

local function hashPos(bs)
	local parts = {}
	local b = bs.board
	for i = 1, 64 do
		parts[i] = b[i] or "."
	end
	return table.concat(parts) .. (bs.turn == 1 and "w" or "b") .. bs.castle .. tostring(bs.ep or 0)
end

-- Evaluasi tajam, agresif, dan menutup celah fatal & non-fatal
function ME.evaluate(bs)
	local b = bs.board
	local score = 0
	local wBish, bBish = 0, 0
	local nonPawn = 0
	local wPawnsByFile = {0,0,0,0,0,0,0,0}
	local bPawnsByFile = {0,0,0,0,0,0,0,0}
	local wKingSq, bKingSq = bs.wKing, bs.bKing

	for sq = 1, 64 do
		local pc = b[sq]
		if pc then
			local s = pieceSide(pc)
			local k = pieceKind(pc)
			local r, c = sqToRC(sq)
			local val = ABS_VAL[k] or 0
			local psq = (s == 1) and sq or rcToSq(9 - r, c)

			if k ~= "K" then
				local pst = PST_MAP[k] and PST_MAP[k][psq] or 0
				local total = val + pst
				if k == "B" then if s == 1 then wBish += 1 else bBish += 1 end end
				if k == "P" then
					if s == 1 then wPawnsByFile[c] += 1 else bPawnsByFile[c] += 1 end
					-- Bonus Passed Pawn agresif
					local enemyP = (s == 1) and "p" or "P"
					local passed = true
					local step = (s == 1) and -1 or 1
					local rr = r + step
					while rr >= 1 and rr <= 8 do
						for dc = -1, 1 do
							local cc = c + dc
							if cc >= 1 and cc <= 8 and b[rcToSq(rr, cc)] == enemyP then
								passed = false; break
							end
						end
						if not passed then break end
						rr += step
					end
					if passed then
						local adv = (s == 1) and (8 - r) or (r - 1)
						total += adv * adv * 6 + 14
					end
				else
					nonPawn += val
				end

				-- Penalti celah fatal (bidak gantung) & tekanan agresif
				local atk = isSquareAttacked(bs, sq, -s)
				if atk then
					local def = isSquareAttacked(bs, sq, s)
					if not def then
						-- Hukuman berat saat giliran lawan atau setengah saat giliran sendiri
						local mult = (bs.turn == -s) and 0.48 or 0.16
						total -= math.floor(val * mult)
					end
				end

				-- Tropism: dorong bidak menyerang dekat raja lawan
				local enemyK = (s == 1) and bKingSq or wKingSq
				if enemyK and k ~= "P" then
					local kr, kc = sqToRC(enemyK)
					local dist = math.abs(r - kr) + math.abs(c - kc)
					local agg = (k == "Q" and 4) or (k == "R" and 3) or 2
					total += (14 - dist) * agg
				end

				score += s * total
			end
		end
	end

	-- Bishop pair bonus
	if wBish >= 2 then score += 45 end
	if bBish >= 2 then score -= 45 end

	-- Penalti celah non-fatal (pion tumpuk & pion terisolasi)
	for f = 1, 8 do
		if wPawnsByFile[f] > 1 then score -= 18 * (wPawnsByFile[f] - 1) end
		if bPawnsByFile[f] > 1 then score += 18 * (bPawnsByFile[f] - 1) end
		if wPawnsByFile[f] > 0 then
			local l = (f > 1 and wPawnsByFile[f - 1] > 0)
			local r = (f < 8 and wPawnsByFile[f + 1] > 0)
			if not l and not r then score -= 14 end
		end
		if bPawnsByFile[f] > 0 then
			local l = (f > 1 and bPawnsByFile[f - 1] > 0)
			local r = (f < 8 and bPawnsByFile[f + 1] > 0)
			if not l and not r then score += 14 end
		end
	end

	-- King PST & perisai pion (King Safety)
	local isEG = (nonPawn <= 1400)
	local kTable = isEG and PST_K_EG or PST_K_MG
	if wKingSq then
		score += kTable[wKingSq]
		if not isEG then
			local wr, wc = sqToRC(wKingSq)
			if wr >= 7 then
				for dc = -1, 1 do
					local cc = wc + dc
					if cc >= 1 and cc <= 8 and b[rcToSq(wr - 1, cc)] == "P" then score += 14 end
				end
			end
		end
	end
	if bKingSq then
		local br, bc = sqToRC(bKingSq)
		score -= kTable[rcToSq(9 - br, bc)]
		if not isEG then
			if br <= 2 then
				for dc = -1, 1 do
					local cc = bc + dc
					if cc >= 1 and cc <= 8 and b[rcToSq(br + 1, cc)] == "p" then score -= 14 end
				end
			end
		end
	end

	-- Penguasaan pusat (d4, e4, d5, e5)
	for _, cSq in ipairs({28, 29, 36, 37}) do
		if isSquareAttacked(bs, cSq, 1) then score += 8 end
		if isSquareAttacked(bs, cSq, -1) then score -= 8 end
	end

	-- Contempt agresif untuk mencegah seri pasif
	local contempt = (CFG.ANTI_DRAW and (CFG.CONTEMPT or 55)) or 0
	return (bs.turn == 1) and (score + contempt) or (-score + contempt)
end

local function scoreMove(mv, ttUci, ply)
	if ttUci and mv.uci == ttUci then return 1000000 end
	if mv.promo then return 900000 + (ABS_VAL[string.upper(mv.promo)] or 0) end
	if mv.cap then
		local victim = ABS_VAL[pieceKind(mv.cap)] or 100
		return 500000 + victim * 16
	end
	local k = KILLERS[ply]
	if k then
		if k[1] == mv.uci then return 400000 end
		if k[2] == mv.uci then return 390000 end
	end
	return HISTORY[mv.uci] or 0
end

local nodes, deadline, aborted = 0, 0, false

local function quiescence(bs, alpha, beta, qDepth)
	nodes += 1
	if (nodes % 512 == 0) and os.clock() >= deadline then aborted = true; return 0 end

	local stand = ME.evaluate(bs)
	if stand >= beta then return beta end
	if stand > alpha then alpha = stand end
	if qDepth <= 0 then return alpha end

	local caps = genPseudo(bs, true)
	table.sort(caps, function(a, b2)
		local va = a.cap and (ABS_VAL[pieceKind(a.cap)] or 100) or 0
		local vb = b2.cap and (ABS_VAL[pieceKind(b2.cap)] or 100) or 0
		return va > vb
	end)

	local mover = bs.turn
	for i = 1, #caps do
		local mv = caps[i]
		local u = makeMoveMut(bs, mv)
		if not BU.inCheck(bs, mover) then
			local sc = -quiescence(bs, -beta, -alpha, qDepth - 1)
			undoMoveMut(bs, u)
			if aborted then return 0 end
			if sc >= beta then return beta end
			if sc > alpha then alpha = sc end
		else
			undoMoveMut(bs, u)
		end
	end
	return alpha
end

local function negamax(bs, depth, alpha, beta, ply, allowNull)
	nodes += 1
	if (nodes % 512 == 0) and os.clock() >= deadline then aborted = true; return 0 end

	local key = hashPos(bs)
	local tt = TT[key]
	if tt and tt.depth >= depth then
		if tt.flag == TT_EXACT then return tt.score
		elseif tt.flag == TT_LOWER and tt.score > alpha then alpha = tt.score
		elseif tt.flag == TT_UPPER and tt.score < beta then beta = tt.score end
		if alpha >= beta then return tt.score end
	end

	local inChk = BU.inCheck(bs, bs.turn)
	if inChk then depth += 1 end -- Check extension

	if depth <= 0 then
		return quiescence(bs, alpha, beta, 4)
	end

	-- Null-Move Pruning (NMP) saat tidak skak
	if allowNull and not inChk and depth >= 3 and ply > 0 then
		local savedTurn, savedEp = bs.turn, bs.ep
		bs.turn = -bs.turn; bs.ep = nil
		local sc = -negamax(bs, depth - 3, -beta, -beta + 1, ply + 1, false)
		bs.turn = savedTurn; bs.ep = savedEp
		if aborted then return 0 end
		if sc >= beta and sc < MATE - 100 then return beta end
	end

	local moves = BU.genLegal(bs)
	if #moves == 0 then
		return inChk and (-MATE + ply) or 0
	end

	local ttUci = tt and tt.best or nil
	table.sort(moves, function(a, b2)
		return scoreMove(a, ttUci, ply) > scoreMove(b2, ttUci, ply)
	end)

	local origAlpha = alpha
	local bestScore, bestMove = -INF, moves[1].uci

	for i = 1, #moves do
		local mv = moves[i]
		local u = makeMoveMut(bs, mv)
		local sc

		-- PVS + Late Move Reductions (LMR)
		if i == 1 then
			sc = -negamax(bs, depth - 1, -beta, -alpha, ply + 1, true)
		else
			local reduce = 0
			if depth >= 3 and i >= 4 and not inChk and not mv.cap and not mv.promo then
				reduce = 1
			end
			sc = -negamax(bs, depth - 1 - reduce, -alpha - 1, -alpha, ply + 1, true)
			if sc > alpha and (reduce > 0 or sc < beta) then
				sc = -negamax(bs, depth - 1, -beta, -alpha, ply + 1, true)
			end
		end

		undoMoveMut(bs, u)
		if aborted then return 0 end

		if sc > bestScore then
			bestScore = sc
			bestMove = mv.uci
		end
		if sc > alpha then
			alpha = sc
			if not mv.cap then
				HISTORY[mv.uci] = (HISTORY[mv.uci] or 0) + depth * depth
			end
		end
		if alpha >= beta then
			if not mv.cap then
				local k = KILLERS[ply] or {}
				if k[1] ~= mv.uci then k[2] = k[1]; k[1] = mv.uci end
				KILLERS[ply] = k
			end
			break
		end
	end

	if ttCount > TT_MAX then table.clear(TT); ttCount = 0 end
	local flag = (bestScore <= origAlpha) and TT_UPPER or ((bestScore >= beta) and TT_LOWER or TT_EXACT)
	if not TT[key] then ttCount += 1 end
	TT[key] = { depth = depth, score = bestScore, flag = flag, best = bestMove }
	return bestScore
end

function ME.search(bs, maxDepth, timeBudget)
	if not bs then return nil end
	maxDepth = maxDepth or (CFG.LOCAL_MAX_DEPTH or 5)
	timeBudget = timeBudget or (CFG.LOCAL_TIME_BUDGET or 1.40)
	nodes, aborted = 0, false
	deadline = os.clock() + timeBudget

	local legal = BU.genLegal(bs)
	if #legal == 0 then return nil end
	local bestMove, bestScore, completedDepth = legal[1].uci, 0, 1

	for d = 1, maxDepth do
		local sc = negamax(bs, d, -INF, INF, 0, true)
		if aborted then break end
		local tt = TT[hashPos(bs)]
		if tt and tt.best then
			bestMove = tt.best
			bestScore = sc
			completedDepth = d
		end
		if math.abs(sc) >= MATE - 50 then break end
	end

	local cpWhite = (bs.turn == 1) and (bestScore / 100) or (-bestScore / 100)
	return {
		best = bestMove,
		cp = cpWhite,
		isMate = math.abs(bestScore) >= MATE - 100,
		depth = completedDepth,
		nodes = nodes,
		source = "HYPERION-CORE",
	}
end

function ME.predictThreat(bs, myUci)
	local nb = BU.applyMove(bs, myUci)
	if not nb then return nil end
	local r = ME.search(nb, 2, 0.25)
	if not r or not r.best then return nil end
	return { uci = r.best, pretty = BU.pretty(nb, r.best), isMate = r.isMate }
end

function ME.scanTrap(bs, myUci)
	local nb = BU.applyMove(bs, myUci)
	if not nb then return nil end
	if BU.isCheckmate(nb) then
		return { kind = "MATE", note = "Skakmat paksa!" }
	end
	if BU.inCheck(nb, nb.turn) then
		return { kind = "CHECK", note = "Memberi tekanan skak aktif." }
	end
	local scan = M.scanBoard(nb)
	local enemyHang = (nb.turn == 1) and scan.hangW or scan.hangB
	if enemyHang and #enemyHang > 0 and enemyHang[1].val >= 300 then
		return { kind = "TRAP", note = "Mengancam bidak lawan di " .. enemyHang[1].alg }
	end
	return nil
end

-- ============================================================================
-- ADAPTER (Game Integration)
-- ============================================================================
local Ad = {}
M.Adapter = Ad

function Ad.getFen(sess)
	if not sess or not sess.engine then return nil end
	local ok, fen = pcall(function() return sess.engine:toFen() end)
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
	if type(sess.isMyTurn) == "function" then
		local ok, res = pcall(function() return sess:isMyTurn() end)
		if ok then return res == true end
	end
	if type(fen) == "string" then
		local turnW = (string.split(fen, " ")[2] ~= "b")
		local myW = (sess.myColor ~= Engine.BLACK)
		return turnW == myW
	end
	return false
end

print("[RoChess v25.0 HYPERION-CORE] Modul 02 aktif")
return M
