-- 02_core_engine.lua (v21.0 OMEGA: Tapered Eval + Mobility + Open Files + TT/Killer/History/QSearch + Anti-Draw)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01_config_badges.lua terlebih dahulu")
local Engine, App = M.Engine, M.App

local PIECE_MAP = { P=1, N=2, B=3, R=4, Q=5, K=6, p=-1, n=-2, b=-3, r=-4, q=-5, k=-6 }
local PIECE_CHR = { [1]="P",[2]="N",[3]="B",[4]="R",[5]="Q",[6]="K",[-1]="p",[-2]="n",[-3]="b",[-4]="r",[-5]="q",[-6]="k",[0]="." }
local PIECE_VAL = { [0]=0,[1]=1,[2]=3,[3]=3,[4]=5,[5]=9,[6]=0 }
local PIECE_CP  = { [0]=0,[1]=100,[2]=325,[3]=345,[4]=510,[5]=940,[6]=20000 }
local FILES     = { "a","b","c","d","e","f","g","h" }
local KNIGHT_D  = { {1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2} }
local KING_D    = { {-1,-1},{0,-1},{1,-1},{-1,0},{1,0},{-1,1},{0,1},{1,1} }
local BISHOP_D  = { {1,1},{1,-1},{-1,1},{-1,-1} }
local ROOK_D    = { {1,0},{-1,0},{0,1},{0,-1} }
local QUEEN_D   = { {1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1} }

M.PIECE_VAL, M.PIECE_CP = PIECE_VAL, PIECE_CP
M.DIRS = { KNIGHT=KNIGHT_D, KING=KING_D, BISHOP=BISHOP_D, ROOK=ROOK_D, QUEEN=QUEEN_D }

local BU = {}
M.BoardUtil = BU

function BU.algToFR(a)
	if type(a) ~= "string" or #a < 2 then return nil end
	local f, r = string.byte(a:sub(1,1):lower()) - 96, tonumber(a:sub(2,2))
	if not f or not r or f<1 or f>8 or r<1 or r>8 then return nil end
	return f, r
end
function BU.frToSq(f, r) return (r - 1) * 8 + f end
function BU.sqToFR(sq) local i = sq - 1; return (i % 8) + 1, math.floor(i / 8) + 1 end
function BU.sqToAlg(sq)
	if not sq or sq < 1 or sq > 64 then return nil end
	local f, r = BU.sqToFR(sq); return FILES[f] .. tostring(r)
end
function BU.algToSq(a) local f, r = BU.algToFR(a); return f and BU.frToSq(f, r) or nil end
function BU.splitFen(fen)
	local p = {}; for t in string.gmatch(fen or "", "%S+") do p[#p+1] = t end; return p
end
function BU.normFen(fen)
	local p = BU.splitFen(fen)
	return (#p >= 4) and (p[1].." "..p[2].." "..p[3].." "..p[4]) or (fen or "")
end

function BU.parseFen(fen)
	local p = BU.splitFen(fen)
	if #p < 2 then return nil end
	local g = table.create(64, 0)
	local r, f = 8, 1
	for i = 1, #p[1] do
		local c = p[1]:sub(i, i)
		if c == "/" then r -= 1; f = 1
		else
			local n = tonumber(c)
			if n then f += n
			else
				local v = PIECE_MAP[c]
				if v and f>=1 and f<=8 and r>=1 and r<=8 then g[(r-1)*8+f] = v end
				f += 1
			end
		end
	end
	local cStr, epStr = p[3] or "-", p[4] or "-"
	local wK, bK
	for sq = 1, 64 do if g[sq] == 6 then wK = sq elseif g[sq] == -6 then bK = sq end end
	return {
		board = g, side = (p[2] == "b") and -1 or 1,
		cWK = cStr:find("K",1,true)~=nil, cWQ = cStr:find("Q",1,true)~=nil,
		cBK = cStr:find("k",1,true)~=nil, cBQ = cStr:find("q",1,true)~=nil,
		ep = (epStr ~= "-") and BU.algToSq(epStr) or nil,
		half = tonumber(p[5]) or 0, full = tonumber(p[6]) or 1,
		wKing = wK, bKing = bK,
	}
end

function BU.clone(bs)
	local g = table.create(64, 0); for i = 1, 64 do g[i] = bs.board[i] end
	return {
		board=g, side=bs.side, cWK=bs.cWK, cWQ=bs.cWQ, cBK=bs.cBK, cBQ=bs.cBQ,
		ep=bs.ep, half=bs.half, full=bs.full, wKing=bs.wKing, bKing=bs.bKing,
	}
end

function BU.toFen(bs)
	local ranks = {}
	for r = 8, 1, -1 do
		local e, s = 0, ""
		for f = 1, 8 do
			local p = bs.board[(r-1)*8+f]
			if p == 0 then e += 1 else if e>0 then s..=e; e=0 end; s..=PIECE_CHR[p] end
		end
		if e>0 then s..=e end
		ranks[#ranks+1] = s
	end
	local c = (bs.cWK and "K" or "")..(bs.cWQ and "Q" or "")..(bs.cBK and "k" or "")..(bs.cBQ and "q" or "")
	return string.format("%s %s %s %s %d %d", table.concat(ranks,"/"), bs.side==1 and "w" or "b", c=="" and "-" or c, bs.ep and BU.sqToAlg(bs.ep) or "-", bs.half or 0, bs.full or 1)
end

function BU.fastHash(bs)
	local g = bs.board
	local parts = table.create(66)
	for i = 1, 64 do parts[i] = PIECE_CHR[g[i]] end
	parts[65] = (bs.side == 1) and "w" or "b"
	parts[66] = (bs.ep or 0)
	return table.concat(parts)
end

function BU.getAttackers(bs, sq, by)
	local list, g = {}, bs.board
	local tf, tr = BU.sqToFR(sq)
	local pr = tr - by
	if pr>=1 and pr<=8 then
		if tf>1 and g[(pr-1)*8+(tf-1)]==by then list[#list+1]=(pr-1)*8+(tf-1) end
		if tf<8 and g[(pr-1)*8+(tf+1)]==by then list[#list+1]=(pr-1)*8+(tf+1) end
	end
	for _, d in ipairs(KNIGHT_D) do
		local nf, nr = tf+d[1], tr+d[2]
		if nf>=1 and nf<=8 and nr>=1 and nr<=8 and g[(nr-1)*8+nf]==by*2 then list[#list+1]=(nr-1)*8+nf end
	end
	for _, d in ipairs(KING_D) do
		local nf, nr = tf+d[1], tr+d[2]
		if nf>=1 and nf<=8 and nr>=1 and nr<=8 and g[(nr-1)*8+nf]==by*6 then list[#list+1]=(nr-1)*8+nf end
	end
	for _, d in ipairs(BISHOP_D) do
		local nf, nr = tf+d[1], tr+d[2]
		while nf>=1 and nf<=8 and nr>=1 and nr<=8 do
			local p = g[(nr-1)*8+nf]
			if p ~= 0 then if p==by*3 or p==by*5 then list[#list+1]=(nr-1)*8+nf end; break end
			nf += d[1]; nr += d[2]
		end
	end
	for _, d in ipairs(ROOK_D) do
		local nf, nr = tf+d[1], tr+d[2]
		while nf>=1 and nf<=8 and nr>=1 and nr<=8 do
			local p = g[(nr-1)*8+nf]
			if p ~= 0 then if p==by*4 or p==by*5 then list[#list+1]=(nr-1)*8+nf end; break end
			nf += d[1]; nr += d[2]
		end
	end
	return list
end

function BU.isAttacked(bs, sq, by) return #BU.getAttackers(bs, sq, by) > 0 end
function BU.inCheck(bs, side)
	local k = (side==1) and bs.wKing or bs.bKing
	return k and BU.isAttacked(bs, k, -side) or false
end

function BU.applyUci(bs, uci)
	if not bs or type(uci)~="string" or #uci<4 then return nil end
	local fSq, tSq = BU.algToSq(uci:sub(1,2)), BU.algToSq(uci:sub(3,4))
	if not fSq or not tSq then return nil end
	local promo = (#uci>=5) and uci:sub(5,5):lower() or nil
	local nb = BU.clone(bs)
	local g, moving = nb.board, nb.board[fSq]
	if moving == 0 then return nil end
	local side, pt = (moving>0) and 1 or -1, math.abs(moving)
	local ff, fr = BU.sqToFR(fSq)
	local tf, tr = BU.sqToFR(tSq)
	local cap, isEP, isCastle = g[tSq], false, false

	if pt==1 and nb.ep==tSq and cap==0 and ff~=tf then
		local epCap = (fr-1)*8+tf; cap = g[epCap]; g[epCap] = 0; isEP = true
	end
	g[fSq] = 0
	if pt==1 and (tr==8 or tr==1) then
		g[tSq] = side * (({q=5,r=4,b=3,n=2})[promo or "q"] or 5)
	else
		g[tSq] = moving
	end
	if pt==6 and math.abs(tf-ff)==2 then
		isCastle = true
		if tf==7 then g[(fr-1)*8+6]=g[(fr-1)*8+8]; g[(fr-1)*8+8]=0
		else g[(fr-1)*8+4]=g[(fr-1)*8+1]; g[(fr-1)*8+1]=0 end
	end
	if pt==6 then
		if side==1 then nb.wKing=tSq; nb.cWK=false; nb.cWQ=false
		else nb.bKing=tSq; nb.cBK=false; nb.cBQ=false end
	end
	if fSq==1 or tSq==1 then nb.cWQ=false end; if fSq==8 or tSq==8 then nb.cWK=false end
	if fSq==57 or tSq==57 then nb.cBQ=false end; if fSq==64 or tSq==64 then nb.cBK=false end
	nb.ep = (pt==1 and math.abs(tr-fr)==2) and ((fr+(tr-fr)/2-1)*8+ff) or nil
	nb.half = (pt==1 or cap~=0) and 0 or ((nb.half or 0)+1)
	if side==-1 then nb.full = (nb.full or 1)+1 end
	nb.side = -side
	return nb, { moving=moving, pType=pt, side=side, fromSq=fSq, toSq=tSq, captured=cap, promo=promo, isEP=isEP, isCastle=isCastle, uci=uci }
end

local function pushLegal(bs, list, fSq, tSq, promo)
	local uci = BU.sqToAlg(fSq)..BU.sqToAlg(tSq)..(promo or "")
	local nb, meta = BU.applyUci(bs, uci)
	if nb and not BU.inCheck(nb, bs.side) then
		list[#list+1] = { uci=uci, fromSq=fSq, toSq=tSq, moving=bs.board[fSq], captured=meta.captured, promo=promo, isEP=meta.isEP, isCastle=meta.isCastle }
	end
end

function BU.genLegal(bs, capturesOnly)
	local list, side, g = {}, bs.side, bs.board
	for sq = 1, 64 do
		local p = g[sq]
		if p * side > 0 then
			local pt, f, r = math.abs(p), BU.sqToFR(sq)
			if pt == 1 then
				local nr = r + side
				if nr>=1 and nr<=8 then
					if not capturesOnly then
						local oSq = (nr-1)*8+f
						if g[oSq]==0 then
							if nr==8 or nr==1 then pushLegal(bs,list,sq,oSq,"q"); pushLegal(bs,list,sq,oSq,"n")
							else
								pushLegal(bs,list,sq,oSq,nil)
								if r==(side==1 and 2 or 7) and g[(r+2*side-1)*8+f]==0 then pushLegal(bs,list,sq,(r+2*side-1)*8+f,nil) end
							end
						end
					elseif nr==8 or nr==1 then
						local oSq = (nr-1)*8+f
						if g[oSq]==0 then pushLegal(bs,list,sq,oSq,"q") end
					end
					for _, df in ipairs({-1,1}) do
						local nf = f+df
						if nf>=1 and nf<=8 then
							local cSq = (nr-1)*8+nf
							if g[cSq]*side<0 or (bs.ep and cSq==bs.ep) then
								if nr==8 or nr==1 then pushLegal(bs,list,sq,cSq,"q"); pushLegal(bs,list,sq,cSq,"n")
								else pushLegal(bs,list,sq,cSq,nil) end
							end
						end
					end
				end
			elseif pt == 2 then
				for _, d in ipairs(KNIGHT_D) do
					local nf, nr = f+d[1], r+d[2]
					if nf>=1 and nf<=8 and nr>=1 and nr<=8 then
						local occ = g[(nr-1)*8+nf]
						if (capturesOnly and occ*side<0) or (not capturesOnly and occ*side<=0) then
							pushLegal(bs,list,sq,(nr-1)*8+nf,nil)
						end
					end
				end
			elseif pt>=3 and pt<=5 then
				local dirs = (pt==3) and BISHOP_D or ((pt==4) and ROOK_D or QUEEN_D)
				for _, d in ipairs(dirs) do
					local nf, nr = f+d[1], r+d[2]
					while nf>=1 and nf<=8 and nr>=1 and nr<=8 do
						local tSq, occ = (nr-1)*8+nf, g[(nr-1)*8+nf]
						if occ==0 then
							if not capturesOnly then pushLegal(bs,list,sq,tSq,nil) end
						else
							if occ*side<0 then pushLegal(bs,list,sq,tSq,nil) end
							break
						end
						nf+=d[1]; nr+=d[2]
					end
				end
			elseif pt == 6 then
				for _, d in ipairs(KING_D) do
					local nf, nr = f+d[1], r+d[2]
					if nf>=1 and nf<=8 and nr>=1 and nr<=8 then
						local occ = g[(nr-1)*8+nf]
						if (capturesOnly and occ*side<0) or (not capturesOnly and occ*side<=0) then
							pushLegal(bs,list,sq,(nr-1)*8+nf,nil)
						end
					end
				end
				if not capturesOnly and not BU.inCheck(bs, side) then
					if side==1 and sq==5 then
						if bs.cWK and g[6]==0 and g[7]==0 and g[8]==4 and not BU.isAttacked(bs,6,-1) and not BU.isAttacked(bs,7,-1) then pushLegal(bs,list,5,7,nil) end
						if bs.cWQ and g[4]==0 and g[3]==0 and g[2]==0 and g[1]==4 and not BU.isAttacked(bs,4,-1) and not BU.isAttacked(bs,3,-1) then pushLegal(bs,list,5,3,nil) end
					elseif side==-1 and sq==61 then
						if bs.cBK and g[62]==0 and g[63]==0 and g[64]==-4 and not BU.isAttacked(bs,62,1) and not BU.isAttacked(bs,63,1) then pushLegal(bs,list,61,63,nil) end
						if bs.cBQ and g[60]==0 and g[59]==0 and g[58]==0 and g[57]==-4 and not BU.isAttacked(bs,60,1) and not BU.isAttacked(bs,59,1) then pushLegal(bs,list,61,59,nil) end
					end
				end
			end
		end
	end
	return list
end

function BU.isCheckmate(bs) return bs and BU.inCheck(bs, bs.side) and #BU.genLegal(bs, false)==0 end
function BU.isStalemate(bs) return bs and not BU.inCheck(bs, bs.side) and #BU.genLegal(bs, false)==0 end

-- ===== OMEGA ANTI-DRAW DETECTORS =====
function BU.isInsufficientMaterial(bs)
	local g = bs.board
	local wM, bM = 0, 0
	for sq = 1, 64 do
		local p = g[sq]
		if p ~= 0 then
			local pt = math.abs(p)
			if pt == 1 or pt == 4 or pt == 5 then return false end
			if pt == 2 or pt == 3 then
				if p > 0 then wM += 1 else bM += 1 end
			end
		end
	end
	return (wM <= 1 and bM <= 1)
end

function BU.isDrawRiskMove(bs, uci, seenFens)
	local nb = BU.applyUci(bs, uci)
	if not nb then return true, "illegal" end
	if BU.isStalemate(nb) then return true, "stalemate" end
	if BU.isInsufficientMaterial(nb) then return true, "material" end
	if (nb.half or 0) >= 98 then return true, "50move" end
	if seenFens then
		local h = BU.normFen(BU.toFen(nb))
		if (seenFens[h] or 0) >= 1 then return true, "repetition" end
	end
	return false, nil
end

function BU.pretty(bs, uci)
	if not uci or #uci<4 or not bs then return uci or "-" end
	local fSq, tSq = BU.algToSq(uci:sub(1,2)), BU.algToSq(uci:sub(3,4))
	if not fSq or not tSq then return uci end
	local pt = math.abs(bs.board[fSq])
	local ff = BU.sqToFR(fSq); local tf = BU.sqToFR(tSq)
	local s
	if pt==6 and math.abs(tf-ff)==2 then s = (uci:sub(3,3)=="g") and "O-O" or "O-O-O"
	else
		local cap = bs.board[tSq]~=0 or (pt==1 and bs.ep==tSq)
		if pt==1 then s = cap and (uci:sub(1,1).."x"..uci:sub(3,4)) or uci:sub(3,4)
		else s = (({[2]="N",[3]="B",[4]="R",[5]="Q",[6]="K"})[pt] or "")..(cap and "x" or "")..uci:sub(3,4) end
		if #uci>=5 then s..="="..uci:sub(5,5):upper() end
	end
	local nb = BU.applyUci(bs, uci)
	if nb and BU.inCheck(nb, nb.side) then s..=(#BU.genLegal(nb, false)==0) and "#" or "+" end
	return s
end

M.Adapter = {
	getFen = function(sess)
		if not sess or not sess.engine then return nil end
		local ok, f = pcall(function() return sess.engine:getFen() end)
		return (ok and type(f)=="string" and #f>10) and f or nil
	end,
	isSpectating = function(sess)
		if not sess then return false end
		return sess.spectating==true or sess.isSpectator==true or sess.kind=="spectate" or (sess.kind~="bot" and sess.kind~="online")
	end,
	isMyTurn = function(sess, fen)
		if type(sess.isMyTurn)=="function" then
			local ok, r = pcall(sess.isMyTurn, sess)
			if ok and r==true then return true end
		end
		local c = type(fen)=="string" and fen:match("%s([wb])%s")
		return (c=="w" and sess.myColor==Engine.WHITE) or (c=="b" and sess.myColor==Engine.BLACK)
	end,
	isFlipped = function(sess)
		local b = App.board
		if b and (b.flipped==true or b.orientation=="black") then return true end
		return sess and sess.myColor == Engine.BLACK
	end,
}

-- Tapered Piece-Square Tables
local PST_P = {0,0,0,0,0,0,0,0, 5,10,10,-24,-24,10,10,5, 6,-4,-10,2,2,-10,-4,6, 0,0,0,30,30,0,0,0, 6,6,14,34,34,14,6,6, 16,16,28,42,42,28,16,16, 62,62,62,62,62,62,62,62, 0,0,0,0,0,0,0,0}
local PST_N = {-52,-40,-30,-30,-30,-30,-40,-52,-40,-20,0,8,8,0,-20,-40,-30,8,16,24,24,16,8,-30,-30,8,24,30,30,24,8,-30,-30,8,24,30,30,24,8,-30,-30,8,16,24,24,16,8,-30,-40,-20,0,0,0,0,-20,-40,-52,-40,-30,-30,-30,-30,-40,-52}
local PST_B = {-20,-10,-10,-10,-10,-10,-10,-20,-10,8,0,0,0,0,8,-10,-10,12,12,16,16,12,12,-10,-10,0,16,20,20,16,0,-10,-10,8,12,20,20,12,8,-10,-10,0,12,16,16,12,0,-10,-10,8,0,0,0,0,8,-10,-20,-10,-10,-10,-10,-10,-10,-20}
local PST_R = {0,0,8,14,14,8,0,0,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,-5,0,0,0,0,0,0,-5,14,18,18,18,18,18,18,14,0,0,0,6,6,0,0,0}
local PST_Q = {-20,-10,-10,-5,-5,-10,-10,-20,-10,0,0,0,0,0,0,-10,-10,0,6,6,6,6,0,-10,-5,0,6,10,10,6,0,-5,-5,0,6,10,10,6,0,-5,-10,0,6,6,6,6,0,-10,-10,0,0,0,0,0,0,-10,-20,-10,-10,-5,-5,-10,-10,-20}
local PST_K_MID = {24,36,12,0,0,12,36,24, 22,22,0,0,0,0,22,22, -12,-22,-22,-22,-22,-22,-22,-12, -22,-32,-32,-42,-42,-32,-32,-22, -32,-42,-42,-52,-52,-42,-42,-32, -32,-42,-42,-52,-52,-42,-42,-32, -32,-42,-42,-52,-52,-42,-42,-32, -32,-42,-42,-52,-52,-42,-42,-32}
local PST_K_END = {-50,-30,-30,-30,-30,-30,-30,-50, -30,-30,0,0,0,0,-30,-30, -30,-10,24,34,34,24,-10,-30, -30,-10,34,46,46,34,-10,-30, -30,-10,34,46,46,34,-10,-30, -30,-10,24,34,34,24,-10,-30, -30,-20,-10,0,0,-10,-20,-30, -50,-40,-30,-20,-20,-30,-40,-50}
local PST_MAP = { [1]=PST_P, [2]=PST_N, [3]=PST_B, [4]=PST_R, [5]=PST_Q }

local TT, KILLERS, HISTORY = {}, {}, {}
local TT_MAX, TT_COUNT = 26000, 0

local ME = {}
M.MiniEngine = ME

function ME.clearTables()
	table.clear(TT); table.clear(KILLERS); table.clear(HISTORY); TT_COUNT = 0
end

local function mobilityScore(g, sq, pt, side)
	local f, r = BU.sqToFR(sq)
	local m = 0
	if pt == 2 then
		for _, d in ipairs(KNIGHT_D) do
			local nf, nr = f + d[1], r + d[2]
			if nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 and g[(nr - 1) * 8 + nf] * side <= 0 then
				m += 4
			end
		end
	elseif pt == 3 or pt == 4 then
		local dirs = (pt == 3) and BISHOP_D or ROOK_D
		local wt = (pt == 3) and 4 or 3
		for _, d in ipairs(dirs) do
			local nf, nr = f + d[1], r + d[2]
			while nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 do
				local occ = g[(nr - 1) * 8 + nf]
				if occ == 0 then m += wt
				else if occ * side < 0 then m += wt end; break end
				nf += d[1]; nr += d[2]
			end
		end
	end
	return m
end

function ME.eval(bs)
	local mg, eg, phase = 0, 0, 0
	local wB, bB = 0, 0
	local wPFiles, bPFiles = {0,0,0,0,0,0,0,0}, {0,0,0,0,0,0,0,0}
	local g = bs.board

	for sq = 1, 64 do
		local p = g[sq]
		if p ~= 0 then
			local pt = math.abs(p)
			if pt == 1 then
				local f = ((sq - 1) % 8) + 1
				if p > 0 then wPFiles[f] += 1 else bPFiles[f] += 1 end
			elseif pt == 2 or pt == 3 then phase += 1
			elseif pt == 4 then phase += 2
			elseif pt == 5 then phase += 4 end
		end
	end

	local mgW = math.clamp(phase, 0, 24)
	local egW = 24 - mgW

	for sq = 1, 64 do
		local p = g[sq]
		if p ~= 0 then
			local side, pt = (p > 0) and 1 or -1, math.abs(p)
			local f, r = BU.sqToFR(sq)
			local idx = (side == 1) and ((r - 1) * 8 + f) or ((8 - r) * 8 + f)
			if pt == 3 then if side == 1 then wB += 1 else bB += 1 end end

			if pt == 6 then
				mg += side * (PST_K_MID[idx] or 0)
				eg += side * (PST_K_END[idx] or 0)
				local shieldR = r + side
				if shieldR >= 1 and shieldR <= 8 then
					for df = -1, 1 do
						local ff = f + df
						if ff >= 1 and ff <= 8 then
							local sp = g[(shieldR - 1) * 8 + ff]
							if sp == side then mg += side * 14
							elseif sp == 0 then mg -= side * 16 end
						end
					end
				end
			else
				local val = PIECE_CP[pt] + (PST_MAP[pt][idx] or 0)
				mg += side * val
				eg += side * val

				if pt == 1 then
					-- Passed pawn scaling
					local passed = true
					for rr = r + side, (side == 1 and 8 or 1), side do
						for df = -1, 1 do
							local ff = f + df
							if ff >= 1 and ff <= 8 and g[(rr - 1) * 8 + ff] == -side then
								passed = false; break
							end
						end
						if not passed then break end
					end
					if passed then
						local adv = (side == 1) and r or (9 - r)
						local bonus = adv * adv * 5
						mg += side * (bonus * 0.65)
						eg += side * (bonus * 1.25)
					end
				elseif pt == 2 or pt == 3 then
					local mob = mobilityScore(g, sq, pt, side)
					mg += side * mob
					eg += side * (mob * 0.8)
				elseif pt == 4 then
					local mob = mobilityScore(g, sq, pt, side)
					mg += side * mob
					eg += side * mob
					local ownP = (side == 1) and wPFiles[f] or bPFiles[f]
					local oppP = (side == 1) and bPFiles[f] or wPFiles[f]
					if ownP == 0 then
						local openB = (oppP == 0) and 28 or 14
						mg += side * openB
						eg += side * (openB * 0.6)
					end
					if (side == 1 and r == 7) or (side == -1 and r == 2) then
						mg += side * 22; eg += side * 30
					end
				end
			end
		end
	end

	-- Bishop pair
	if wB >= 2 then mg += 42; eg += 54 end
	if bB >= 2 then mg -= 42; eg -= 54 end

	local score = math.floor((mg * mgW + eg * egW) / 24)
	return score * bs.side
end

local function ord(m, ttBest, ply)
	local k1 = KILLERS[ply] and KILLERS[ply][1]
	local k2 = KILLERS[ply] and KILLERS[ply][2]
	table.sort(m, function(a, b)
		local sa = (a.uci == ttBest and 120000 or 0)
			+ (a.captured ~= 0 and (25000 + PIECE_CP[math.abs(a.captured)] * 10 - PIECE_CP[math.abs(a.moving)]) or 0)
			+ (a.promo and 20000 or 0)
			+ (a.uci == k1 and 9500 or (a.uci == k2 and 8500 or 0))
			+ (HISTORY[a.uci] or 0)
		local sb = (b.uci == ttBest and 120000 or 0)
			+ (b.captured ~= 0 and (25000 + PIECE_CP[math.abs(b.captured)] * 10 - PIECE_CP[math.abs(b.moving)]) or 0)
			+ (b.promo and 20000 or 0)
			+ (b.uci == k1 and 9500 or (b.uci == k2 and 8500 or 0))
			+ (HISTORY[b.uci] or 0)
		return sa > sb
	end)
end

local function qsearch(bs, alpha, beta, cnt, qDepth)
	cnt.n += 1
	local stand = ME.eval(bs)
	if stand >= beta then return beta end
	if stand > alpha then alpha = stand end
	if qDepth <= 0 or cnt.n > cnt.max or os.clock() > cnt.deadline then return stand end
	local caps = BU.genLegal(bs, true)
	if #caps == 0 then return stand end
	ord(caps, nil, 99)
	for _, m in ipairs(caps) do
		-- Delta pruning untuk kecepatan
		local gain = PIECE_CP[math.abs(m.captured or 0)] + (m.promo and 800 or 0) + 180
		if stand + gain < alpha and qDepth <= 2 then
			continue
		end
		local nb = BU.applyUci(bs, m.uci)
		if nb then
			local sc = -qsearch(nb, -beta, -alpha, cnt, qDepth - 1)
			if sc >= beta then return beta end
			if sc > alpha then alpha = sc end
		end
	end
	return alpha
end

local function ab(bs, d, alpha, beta, cnt, ply, seenFens)
	cnt.n += 1
	if cnt.n > cnt.max or os.clock() > cnt.deadline then
		cnt.aborted = true
		return ME.eval(bs)
	end

	local contempt = (M.CFG and M.CFG.ANTI_DRAW and M.CFG.CONTEMPT) or 55
	if BU.isInsufficientMaterial(bs) or (bs.half or 0) >= 100 then
		return -contempt * 2
	end
	if seenFens and ply > 0 then
		local nf = BU.normFen(BU.toFen(bs))
		if (seenFens[nf] or 0) >= 2 then
			return -contempt * 5
		end
	end

	local origAlpha = alpha
	local h = BU.fastHash(bs)
	local tte = TT[h]
	if tte and tte.d >= d then
		if tte.flag == 0 then return tte.sc
		elseif tte.flag == 1 and tte.sc > alpha then alpha = tte.sc
		elseif tte.flag == 2 and tte.sc < beta then beta = tte.sc end
		if alpha >= beta then return tte.sc end
	end

	local inChk = BU.inCheck(bs, bs.side)
	if inChk and d < 6 and ply < 10 then d += 1 end -- Check extension
	if d <= 0 then return qsearch(bs, alpha, beta, cnt, 4) end

	local mv = BU.genLegal(bs, false)
	if #mv == 0 then
		return inChk and (-26000 + ply) or (-contempt * 4)
	end
	ord(mv, tte and tte.best or nil, ply)

	local best, bestUci = -30000, mv[1].uci
	for i, m in ipairs(mv) do
		local nb = BU.applyUci(bs, m.uci)
		if nb then
			local reduction = (i >= 5 and d >= 3 and m.captured == 0 and not m.promo and not inChk) and 1 or 0
			local sc = -ab(nb, d - 1 - reduction, -beta, -alpha, cnt, ply + 1, seenFens)
			if reduction > 0 and sc > alpha and not cnt.aborted then
				sc = -ab(nb, d - 1, -beta, -alpha, cnt, ply + 1, seenFens)
			end
			if (bs.half or 0) >= 65 and (m.captured ~= 0 or math.abs(m.moving) == 1) then
				sc += 42
			end
			if cnt.aborted then return best end
			if sc > best then best = sc; bestUci = m.uci end
			if sc > alpha then alpha = sc end
			if alpha >= beta then
				if m.captured == 0 then
					local kl = KILLERS[ply] or {}
					if kl[1] ~= m.uci then kl[2] = kl[1]; kl[1] = m.uci; KILLERS[ply] = kl end
					HISTORY[m.uci] = (HISTORY[m.uci] or 0) + (d * d)
				end
				break
			end
		end
	end
	if TT_COUNT > TT_MAX then table.clear(TT); TT_COUNT = 0 end
	local flag = (best <= origAlpha) and 2 or ((best >= beta) and 1 or 0)
	if not TT[h] then TT_COUNT += 1 end
	TT[h] = { d = d, sc = best, flag = flag, best = bestUci }
	return best
end

function ME.search(bs, maxDepth, maxNodes, timeBudget, seenFens)
	local mv = bs and BU.genLegal(bs, false)
	if not mv or #mv == 0 then return nil end
	local bestM, bestS, doneDepth = mv[1].uci, -30000, 1
	local deadline = os.clock() + (timeBudget or (M.CFG and M.CFG.LOCAL_TIME_BUDGET) or 1.25)
	local nodeCap = maxNodes or (M.CFG and M.CFG.LOCAL_MAX_NODES) or 28000
	local targetD = maxDepth or (M.CFG and M.CFG.LOCAL_MAX_DEPTH) or 5

	for d = 1, targetD do
		ord(mv, bestM, 0)
		local cnt = { n = 0, max = nodeCap, deadline = deadline, aborted = false }
		local curBestM, curBestS = mv[1].uci, -30000
		for _, m in ipairs(mv) do
			local nb = BU.applyUci(bs, m.uci)
			if nb then
				local sc = -ab(nb, d - 1, -30000, -curBestS, cnt, 1, seenFens)
				if M.CFG and M.CFG.ANTI_DRAW then
					local isDraw = BU.isDrawRiskMove(bs, m.uci, seenFens)
					if isDraw then sc -= 320 end
				end
				if cnt.aborted then break end
				if sc > curBestS then curBestS = sc; curBestM = m.uci end
			end
		end
		if not cnt.aborted then
			bestM, bestS, doneDepth = curBestM, curBestS, d
			if math.abs(bestS) >= 24000 then break end
		else
			break
		end
	end
	local cp = (bestS * bs.side) / 100
	local isM = math.abs(bestS) >= 24000
	return {
		best = bestM, pv = bestM, cp = cp,
		eval = isM and (cp > 0 and "M+" or "M-") or string.format("%+.1f", cp),
		isMate = isM, depth = doneDepth, source = "Omega Local",
	}
end

function ME.predictThreat(bs, myUci, seenFens)
	if not bs or not myUci or #myUci < 4 then return nil end
	local nb = BU.applyUci(bs, myUci)
	if not nb then return nil end
	local rep = ME.search(nb, 2, 3600, 0.22, seenFens)
	if not rep or not rep.best then return nil end
	return { uci = rep.best, pretty = BU.pretty(nb, rep.best), cp = rep.cp, isMate = rep.isMate }
end

function ME.scanTrap(bs, uci, seenFens)
	if not bs or not uci or #uci < 4 then return nil end
	local nb, meta = BU.applyUci(bs, uci)
	if not nb or not meta then return nil end
	local opp = BU.genLegal(nb, false)
	local baits = {}
	for _, om in ipairs(opp) do
		if om.captured ~= 0 and (om.toSq == meta.toSq or PIECE_VAL[math.abs(om.captured)] >= 1) then
			baits[#baits + 1] = om
		end
	end
	if #baits == 0 then return nil end
	ord(baits, nil, 0)
	local best
	for i = 1, math.min(#baits, 4) do
		local bm = baits[i]
		local ab2 = BU.applyUci(nb, bm.uci)
		local rep = ab2 and ME.search(ab2, 2, 3400, 0.20, seenFens)
		if rep then
			local adv = rep.cp * meta.side
			if adv >= 2.2 or rep.isMate then
				local sc = rep.isMate and 98 or math.clamp(math.floor(45 + adv * 11), 50, 96)
				if not best or sc > best.score then
					best = {
						score = sc, baitMove = bm.uci, punishMove = rep.best, adv = adv, isMate = rep.isMate,
						squares = { uci:sub(1,2), uci:sub(3,4), bm.uci:sub(1,2), bm.uci:sub(3,4), rep.best:sub(3,4) },
						note = rep.isMate
							and ("TRAP SKAKMAT: " .. bm.uci .. " -> " .. rep.best)
							or string.format("Umpan %s -> %s (%+.1f)", bm.uci, rep.best, adv),
					}
				end
			end
		end
	end
	return best
end

M.Book = {
	["rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -"] = { eco="A00", name="Posisi Awal", best="e2e4", eval="+0.3", cp=0.3, risk="Aman" },
	["rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3"] = { eco="B00", name="King's Pawn", best="c7c5", eval="+0.2", cp=0.2, risk="Tajam" },
	["rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq -"] = { eco="C40", name="King's Knight", best="b8c6", eval="+0.3", cp=0.3, risk="Aman" },
	["r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq -"] = { eco="C50", name="Italian Game", best="f8c5", eval="+0.3", cp=0.3, risk="Aman" },
	["r1bqkb1r/pppp1ppp/2n2n2/4p1N1/2B1P3/8/PPPP1PPP/RNBQK2R b KQkq -"] = { eco="C57", name="Fried Liver Setup", best="d7d5", eval="+0.7", cp=0.7, risk="Jebakan" },
	["r1bqkbnr/pppp1ppp/8/4p3/2BnP3/5N2/PPPP1PPP/RNBQK2R w KQkq -"] = { eco="C50", name="Blackburne Shilling", best="f3e5", eval="+0.9", cp=0.9, risk="Jebakan" },
	["r1bqkb1r/pppp1ppp/2n2n2/4N3/4P3/8/PPPP1PPP/RNBQKB1R w KQkq -"] = { eco="C42", name="Stafford Gambit", best="e5c6", eval="+1.8", cp=1.8, risk="Jebakan" },
	["rnbqkbnr/pppp1ppp/8/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR b KQkq -"] = { eco="C20", name="Scholar's Attempt", best="b8c6", eval="-0.4", cp=-0.4, risk="Jebakan" },
	["rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR w KQkq c6"] = { eco="B20", name="Sicilian Defense", best="g1f3", eval="+0.3", cp=0.3, risk="Tajam" },
	["rnbqkbnr/pppp1ppp/4p3/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq -"] = { eco="C00", name="French Defense", best="d2d4", eval="+0.3", cp=0.3, risk="Aman" },
	["rnbqkbnr/pp1ppppp/2p5/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq -"] = { eco="B10", name="Caro-Kann Defense", best="d2d4", eval="+0.3", cp=0.3, risk="Aman" },
	["rnbqkbnr/pppp1ppp/8/4p3/3P4/8/PPP1PPPP/RNBQKBNR w KQkq e6"] = { eco="A40", name="Englund Gambit", best="d4e5", eval="+1.9", cp=1.9, risk="Jebakan" },
	["rnbqkbnr/ppp1pppp/8/3p4/2PP4/8/PP2PPPP/RNBQKBNR b KQkq c3"] = { eco="D06", name="Queen's Gambit", best="e7e6", eval="+0.3", cp=0.3, risk="Aman" },
	["rnbqkbnr/ppp1pppp/8/3p4/3P1B2/8/PPP1PPPP/RN1QKBNR b KQkq -"] = { eco="D02", name="London System", best="g8f6", eval="+0.2", cp=0.2, risk="Aman" },
	["rnbqkbnr/ppp1pppp/8/3p4/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq e3"] = { eco="A06", name="ICBM Trap Setup", best="d5e4", eval="-0.6", cp=-0.6, risk="Jebakan" },
	["rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq d3"] = { eco="A40", name="Queen's Pawn", best="g8f6", eval="+0.2", cp=0.2, risk="Tajam" },
}
function M.lookupBook(fen) return fen and M.Book[BU.normFen(fen)] or nil end

M.Analytics = {
	toWin = function(cp, isMate, side)
		if isMate then return (cp>0) and 100 or ((cp<0) and 0 or (side==1 and 100 or 0)) end
		local c = math.clamp((cp or 0)*100, -1600, 1600)
		return math.clamp(50 + 50*(2/(1+math.exp(-0.00368208*c))-1), 0, 100)
	end,
	acc = function(loss)
		loss = math.max(0, loss or 0)
		if loss<=0.4 then return 100 end
		return math.clamp(103.1668*math.exp(-0.04354*loss)-3.1669, 0, 100)
	end,
	elo = function(avgAcc, acpl)
		local byA = 400 + (math.clamp(avgAcc or 80, 10, 100)^2.02)*0.245
		local byC = 2900 - math.max(0, acpl or 35)*19.5
		return math.clamp(math.floor((byA*0.58+byC*0.42)/10)*10, 250, 3200)
	end,
}
return M
