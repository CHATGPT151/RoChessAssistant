-- 03_analyzer_net.lua (v21.0 OMEGA: Multi-PV 5 Anti-Draw Selector + Fatal Gaps + Tactical Classifier)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01 & 02 terlebih dahulu")
local BU, DIRS, VAL = M.BoardUtil, M.DIRS, M.PIECE_VAL
local BADGES, CFG, Http = M.BADGES, M.CFG, M.Services.HttpService

M.ApiHealth = M.ApiHealth or { sfFail = 0, lcFail = 0, cdbFail = 0, lastSource = "-", lastOkAt = 0 }

local function uniqPush(list, seen, alg)
	if alg and #alg == 2 and not seen[alg] then
		seen[alg] = true
		list[#list + 1] = alg
	end
end

M.scanFatalGaps = function(bs, mySide)
	local gaps = {}
	if not bs then return gaps end
	local function inspectKingZone(kingSq, ownerSide, tag)
		if not kingSq then return end
		local kf, kr = BU.sqToFR(kingSq)
		for _, d in ipairs(DIRS.KING) do
			local nf, nr = kf + d[1], kr + d[2]
			if nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 then
				local sq = BU.frToSq(nf, nr)
				if bs.board[sq] == 0 then
					local atks = BU.getAttackers(bs, sq, -ownerSide)
					if #atks > 0 then
						local defs = BU.getAttackers(bs, sq, ownerSide)
						if #atks >= #defs then
							gaps[#gaps + 1] = {
								alg = BU.sqToAlg(sq),
								tag = tag,
								sev = (#atks - #defs) + ((#defs == 0) and 2 or 0),
							}
						end
					end
				end
			end
		end
	end
	inspectKingZone((mySide == 1) and bs.wKing or bs.bKing, mySide, "danger")
	inspectKingZone((mySide == 1) and bs.bKing or bs.wKing, -mySide, "attack")
	table.sort(gaps, function(a, b) return a.sev > b.sev end)
	return gaps
end

M.analyzeMove = function(bs, uci, trapInfo)
	local res = { tags = {}, squares = {}, capVal = 0, movVal = 0 }
	if not bs or type(uci) ~= "string" or #uci < 4 then return res end
	local nb, meta = BU.applyUci(bs, uci)
	if not nb or not meta then return res end

	local seen = {}
	local fromAlg, toAlg = uci:sub(1, 2), uci:sub(3, 4)
	uniqPush(res.squares, seen, fromAlg)
	uniqPush(res.squares, seen, toAlg)

	local side, opp, pt = meta.side, -meta.side, meta.pType
	local toSq = meta.toSq
	local tf, tr = BU.sqToFR(toSq)
	res.movVal = VAL[pt] or 0
	res.capVal = VAL[math.abs(meta.captured or 0)] or 0
	res.isCastle = meta.isCastle
	res.isEP = meta.isEP
	res.promo = meta.promo

	local oppK = (opp == 1) and nb.wKing or nb.bKing
	local checkers = oppK and BU.getAttackers(nb, oppK, side) or {}
	if #checkers > 0 then
		res.givesCheck = true
		uniqPush(res.squares, seen, BU.sqToAlg(oppK))
		for _, csq in ipairs(checkers) do uniqPush(res.squares, seen, BU.sqToAlg(csq)) end
		if #checkers >= 2 then res.isDoubleCheck = true; res.tags[#res.tags + 1] = "Skak Ganda"
		elseif not table.find(checkers, toSq) then res.isDiscovered = true; res.tags[#res.tags + 1] = "Skak Terungkap"
		else res.tags[#res.tags + 1] = "Skak" end
		if #BU.genLegal(nb, false) == 0 then
			res.isMate = true
			res.tags[#res.tags + 1] = "SKAKMAT"
			if pt == 2 then res.isSmothered = true end
			local _, kr = BU.sqToFR(oppK)
			if (pt == 4 or pt == 5) and ((opp == 1 and kr == 1) or (opp == -1 and kr == 8)) then res.isBackRank = true end
		end
	elseif #BU.genLegal(nb, false) == 0 then
		res.isStalemate = true
	end

	local forkTargets = {}
	for sq = 1, 64 do
		local p = nb.board[sq]
		if p * opp > 0 then
			local tpt = math.abs(p)
			local tval = VAL[tpt] or 0
			local atks = BU.getAttackers(nb, sq, side)
			if table.find(atks, toSq) then
				local def = BU.isAttacked(nb, sq, opp)
				if tpt == 6 or tval > res.movVal or (not def and tval >= 3) or (pt == 1 and tval >= 3) then
					forkTargets[#forkTargets + 1] = sq
				end
			end
		end
	end
	if #forkTargets >= 2 then
		res.isFork = true; res.tags[#res.tags + 1] = "Fork"
		for _, fsq in ipairs(forkTargets) do uniqPush(res.squares, seen, BU.sqToAlg(fsq)) end
	end

	if pt >= 3 and pt <= 5 then
		local dirs = (pt == 3) and DIRS.BISHOP or ((pt == 4) and DIRS.ROOK or DIRS.QUEEN)
		for _, d in ipairs(dirs) do
			local nf, nr, firstSq, firstPt = tf + d[1], tr + d[2], nil, nil
			while nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8 do
				local sq = (nr - 1) * 8 + nf
				local occ = nb.board[sq]
				if occ ~= 0 then
					if occ * opp > 0 then
						local opt = math.abs(occ)
						if not firstSq then firstSq, firstPt = sq, opt
						else
							if opt == 6 or (firstPt <= 4 and opt == 5) then
								res.isPin = true; res.tags[#res.tags + 1] = "Pin"
								uniqPush(res.squares, seen, BU.sqToAlg(firstSq))
								uniqPush(res.squares, seen, BU.sqToAlg(sq))
							elseif (firstPt == 6 and opt >= 3) or (firstPt == 5 and opt >= 4) then
								res.isSkewer = true; res.tags[#res.tags + 1] = "Skewer"
								uniqPush(res.squares, seen, BU.sqToAlg(firstSq))
								uniqPush(res.squares, seen, BU.sqToAlg(sq))
							end
							break
						end
					else break end
				end
				nf += d[1]; nr += d[2]
			end
		end
	end

	if trapInfo and trapInfo.squares then
		for _, alg in ipairs(trapInfo.squares) do uniqPush(res.squares, seen, alg) end
		res.tags[#res.tags + 1] = "Trap"
	end

	local atkAfter = BU.isAttacked(nb, toSq, opp)
	local defAfter = BU.isAttacked(nb, toSq, side)
	if atkAfter and not defAfter and res.movVal > res.capVal and res.movVal >= 3 then
		res.isSac = true; res.tags[#res.tags + 1] = "Sacrifice"
	elseif atkAfter and (res.movVal - res.capVal >= 2) and res.movVal >= 3 then
		res.isExchangeSac = true
	end

	if pt == 4 and ((side == 1 and tr == 7) or (side == -1 and tr == 2)) then res.isRook7th = true end
	if res.isCastle then res.tags[#res.tags + 1] = "Castling" end
	if res.isEP then res.tags[#res.tags + 1] = "En Passant" end
	if res.promo then res.tags[#res.tags + 1] = (res.promo == "q") and "Promotion" or "Underpromo" end
	if pt == 3 and res.capVal == 1 and res.givesCheck and ((side == 1 and toAlg == "h7") or (side == -1 and toAlg == "h2")) then
		res.isGreekGift = true; res.tags[#res.tags + 1] = "Greek Gift"
	end
	return res
end

M.scanBoard = function(bs)
	local wPts, bPts, nonPawn = 0, 0, 0
	local hangW, hangB = {}, {}
	for sq = 1, 64 do
		local p = bs.board[sq]
		if p ~= 0 then
			local side, pt = (p > 0) and 1 or -1, math.abs(p)
			local val = VAL[pt] or 0
			if side == 1 then wPts += val else bPts += val end
			if pt == 2 or pt == 3 then nonPawn += 1 elseif pt == 4 then nonPawn += 2 elseif pt == 5 then nonPawn += 4 end
			if pt >= 2 and pt <= 5 then
				local atks = BU.getAttackers(bs, sq, -side)
				if #atks > 0 then
					local defs = BU.getAttackers(bs, sq, side)
					local low = 99
					for _, a in ipairs(atks) do low = math.min(low, VAL[math.abs(bs.board[a])] or 0) end
					if #defs == 0 or low < val then
						local item = { alg = BU.sqToAlg(sq), val = val, undef = (#defs == 0) }
						if side == 1 then hangW[#hangW + 1] = item else hangB[#hangB + 1] = item end
					end
				end
			end
		end
	end
	local phase = (bs.full <= 10 and nonPawn >= 18) and "OPN" or ((nonPawn <= 8) and "END" or "MID")
	return { diff = wPts - bPts, phase = phase, hangW = hangW, hangB = hangB }
end

M.classifyHint = function(bs, uci, cp, isMate, bookE, trapInfo, drawAvoided)
	local m = M.analyzeMove(bs, uci, trapInfo)
	local side = bs.side
	local myEval = (cp or 0) * side
	if m.isSmothered then return BADGES.SMOTHERED, m end
	if m.isBackRank then return BADGES.BACK_RANK, m end
	if m.isMate then return BADGES.CHECKMATE, m end
	if isMate and myEval > 0 then return BADGES.MATE_NET, m end
	if drawAvoided then return BADGES.ANTI_DRAW, m end
	if bookE and bookE.best == uci then
		return (bookE.risk == "Jebakan" and BADGES.OPENING_TRAP or (bookE.risk == "Gambit" and BADGES.GAMBIT or BADGES.BOOK)), m
	end
	if m.isGreekGift and myEval >= -0.2 then return BADGES.GREEK_GIFT, m end
	if m.isSac and myEval >= -0.35 then return (trapInfo and BADGES.POISONED or BADGES.BRILLIANT), m end
	if m.isExchangeSac and myEval >= -0.35 then return BADGES.EXCHANGE_SAC, m end
	if trapInfo and trapInfo.score >= 68 then return BADGES.TRAP, m end
	if m.isDoubleCheck then return BADGES.DOUBLE_CHECK, m end
	if m.isDiscovered then return BADGES.DISCOVERED, m end
	if m.promo then return (m.promo == "q" and BADGES.PROMOTION or BADGES.UNDERPROMO), m end
	if m.isFork and myEval >= 0.3 then return BADGES.FORK, m end
	if m.isSkewer and myEval >= 0.3 then return BADGES.SKEWER, m end
	if m.isPin and myEval >= 0.25 then return BADGES.PIN, m end
	if m.isCastle then return BADGES.CASTLING, m end
	if m.isEP then return BADGES.EN_PASSANT, m end
	if m.givesCheck then return BADGES.CHECK, m end
	if m.isRook7th then return BADGES.ROOK_7TH, m end
	if myEval >= 2.0 then return BADGES.INITIATIVE, m end
	if myEval >= 1.0 then return BADGES.BEST, m end
	if myEval >= 0.25 then return BADGES.EXCELLENT, m end
	return BADGES.GOOD, m
end

M.classifyPlayed = function(bsBefore, uci, prevCp, newCp, prevMate, newMate, bestSug, sideMoved)
	local m = M.analyzeMove(bsBefore, uci, nil)
	local pW = M.Analytics.toWin(prevCp or 0, prevMate, sideMoved)
	local nW = M.Analytics.toWin(newCp or 0, newMate, sideMoved)
	local wLoss = math.max(0, (sideMoved == 1 and pW or (100 - pW)) - (sideMoved == 1 and nW or (100 - nW)))
	local cpLoss = math.max(0, ((prevCp or 0) * sideMoved) - ((newCp or 0) * sideMoved))
	local acc = M.Analytics.acc(wLoss)

	if m.isSmothered then return BADGES.SMOTHERED, 100, 0, m end
	if m.isBackRank then return BADGES.BACK_RANK, 100, 0, m end
	if m.isMate then return BADGES.CHECKMATE, 100, 0, m end
	if bsBefore then
		local be = M.lookupBook(BU.toFen(bsBefore))
		if be and be.best == uci then return (be.risk == "Jebakan" and BADGES.OPENING_TRAP or BADGES.BOOK), 99, 0, m end
	end
	if prevMate and (prevCp or 0) * sideMoved > 50 and not newMate and (newCp or 0) * sideMoved < 6 then
		return BADGES.MISSED_WIN, math.min(acc, 42), cpLoss, m
	end
	if wLoss >= 28 or (not prevMate and newMate and (newCp or 0) * sideMoved < -50) then return BADGES.MEGA_BLUNDER, math.min(acc, 12), cpLoss, m end
	if wLoss >= 18 or cpLoss >= 2.8 then return BADGES.BLUNDER, math.min(acc, 28), cpLoss, m end
	if wLoss >= 12 then return (bestSug and bestSug ~= uci and (prevCp or 0) * sideMoved >= 2) and BADGES.MISS or BADGES.MISTAKE, math.min(acc, 55), cpLoss, m end
	if wLoss >= 6.5 or cpLoss >= 0.9 then return BADGES.MISTAKE, math.min(acc, 68), cpLoss, m end
	if wLoss >= 3.0 or cpLoss >= 0.45 then return BADGES.INACCURACY, math.min(acc, 84), cpLoss, m end

	if newMate and (newCp or 0) * sideMoved > 50 then return BADGES.MATE_NET, 100, 0, m end
	if m.isGreekGift then return BADGES.GREEK_GIFT, 100, 0, m end
	if m.isSac and wLoss <= 2.2 then return BADGES.BRILLIANT, 100, 0, m end
	if m.isDoubleCheck then return BADGES.DOUBLE_CHECK, 99, 0, m end
	if m.isDiscovered then return BADGES.DISCOVERED, 98, 0, m end
	if m.isFork then return BADGES.FORK, 98, 0, m end
	if m.isSkewer then return BADGES.SKEWER, 97, 0, m end
	if m.isPin then return BADGES.PIN, 96, 0, m end
	if m.isCastle then return BADGES.CASTLING, 96, 0, m end
	if m.isEP then return BADGES.EN_PASSANT, 96, 0, m end
	if m.givesCheck then return BADGES.CHECK, 95, 0, m end
	if bestSug and bestSug == uci then return BADGES.BEST, 100, 0, m end
	if wLoss <= 0.8 then return BADGES.EXCELLENT, 96, cpLoss, m end
	return BADGES.GOOD, math.max(85, acc), cpLoss, m
end

local httpReq = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
local function httpGet(url)
	for i = 1, CFG.MAX_RETRIES do
		local body
		if type(httpReq) == "function" then
			local ok, r = pcall(httpReq, { Url = url, Method = "GET", Headers = { ["User-Agent"] = "RoChessOMEGA/21.0" } })
			if ok and r and (r.StatusCode == 200 or r.Success) then body = r.Body end
		else
			local ok, r = pcall(game.HttpGet, game, url)
			if ok then body = r end
		end
		if body and body ~= "" then return body end
		task.wait(0.12 * i)
	end
end

local function querySF(fen, depth)
	local d = math.clamp(depth or 15, 8, 15)
	local body = httpGet(string.format("https://stockfish.online/api/s/v2.php?fen=%s&depth=%d", Http:UrlEncode(fen), d))
	if not body then M.ApiHealth.sfFail += 1; return nil end
	local ok, data = pcall(Http.JSONDecode, Http, body)
	if not ok or type(data) ~= "table" or data.success ~= true then M.ApiHealth.sfFail += 1; return nil end
	local best = type(data.bestmove) == "string" and (data.bestmove:match("bestmove%s+([a-h][1-8][a-h][1-8][qrbn]?)") or data.bestmove:match("^([a-h][1-8][a-h][1-8][qrbn]?)")) or nil
	if not best or #best < 4 then M.ApiHealth.sfFail += 1; return nil end
	local isM = data.mate ~= nil
	local mp = isM and (tonumber(data.mate) or 0) or nil
	local cp = isM and (mp >= 0 and 99 or -99) or (tonumber(data.evaluation) or 0)
	M.ApiHealth.sfFail = 0; M.ApiHealth.lastSource = "Stockfish v2"; M.ApiHealth.lastOkAt = os.time()
	return { best = best, cp = cp, eval = isM and ("M" .. mp) or string.format("%+.1f", cp), isMate = isM, depth = d, source = "Stockfish v2", pv = (data.continuation and data.continuation ~= "" and data.continuation or best) }
end

local function queryLichess(fen, bs, seenFens)
	if not CFG.USE_LICHESS_FALLBACK then return nil end
	local body = httpGet("https://lichess.org/api/cloud-eval?fen=" .. Http:UrlEncode(fen) .. "&multiPv=5")
	if not body then M.ApiHealth.lcFail += 1; return nil end
	local ok, d = pcall(Http.JSONDecode, Http, body)
	if not ok or type(d) ~= "table" or type(d.pvs) ~= "table" or #d.pvs == 0 then M.ApiHealth.lcFail += 1; return nil end

	local chosen, avoided = d.pvs[1], false
	if CFG.ANTI_DRAW and bs then
		for i, pv in ipairs(d.pvs) do
			local first = (pv.moves or ""):match("^(%S+)")
			if first then
				local isDraw = BU.isDrawRiskMove(bs, first, seenFens)
				if not isDraw then
					chosen = pv
					if i > 1 then avoided = true end
					break
				end
			end
		end
	end

	local mv = {}; for s in (chosen.moves or ""):gmatch("%S+") do mv[#mv + 1] = s; if #mv >= 6 then break end end
	if #mv == 0 then M.ApiHealth.lcFail += 1; return nil end
	local isM = chosen.mate ~= nil
	local cp = isM and ((chosen.mate >= 0) and 99 or -99) or ((tonumber(chosen.cp) or 0) / 100)
	M.ApiHealth.lcFail = 0; M.ApiHealth.lastSource = avoided and "Lichess (Anti-Draw)" or "Lichess Cloud"; M.ApiHealth.lastOkAt = os.time()
	return {
		best = mv[1], cp = cp, eval = isM and ("M" .. chosen.mate) or string.format("%+.1f", cp),
		isMate = isM, depth = tonumber(d.depth) or 32, source = M.ApiHealth.lastSource,
		pv = table.concat(mv, " "), drawAvoided = avoided,
	}
end

local function queryChessDB(fen, bs, seenFens)
	local body = httpGet("https://www.chessdb.cn/cdb.php?action=querybest&board=" .. Http:UrlEncode(fen))
	if not body then M.ApiHealth.cdbFail += 1; return nil end
	local uci = body:match("move:([a-h][1-8][a-h][1-8][qrbn]?)")
	if not uci or #uci < 4 then M.ApiHealth.cdbFail += 1; return nil end
	if CFG.ANTI_DRAW and bs and BU.isDrawRiskMove(bs, uci, seenFens) then return nil end
	local nb = bs and BU.applyUci(bs, uci)
	local sc = nb and M.MiniEngine.search(nb, 2, 2400, 0.22, seenFens)
	local cp = sc and sc.cp or 0
	M.ApiHealth.cdbFail = 0; M.ApiHealth.lastSource = "ChessDB GM"; M.ApiHealth.lastOkAt = os.time()
	return { best = uci, cp = cp, eval = string.format("%+.1f", cp), isMate = sc and sc.isMate or false, depth = 22, source = "ChessDB GM", pv = uci }
end

M.analyzePosition = function(fen, depth, bs, seenFens)
	local be = M.lookupBook(fen)
	if be and be.best and bs and (bs.full or 1) <= 10 then
		return { best = be.best, cp = be.cp, eval = be.eval, isMate = false, depth = depth, source = "Book 0ms", pv = be.best, bookEntry = be }
	end
	local res = querySF(fen, depth)
	if res and CFG.ANTI_DRAW and bs then
		local isDraw, reason = BU.isDrawRiskMove(bs, res.best, seenFens)
		if isDraw then
			local alt = queryLichess(fen, bs, seenFens)
				or queryChessDB(fen, bs, seenFens)
				or M.MiniEngine.search(bs, CFG.LOCAL_MAX_DEPTH, CFG.LOCAL_MAX_NODES, CFG.LOCAL_TIME_BUDGET, seenFens)
			if alt and alt.best ~= res.best then
				alt.source = (alt.source or "Alt") .. " [No-" .. reason .. "]"
				alt.drawAvoided = true
				res = alt
				if M.Guardian then M.Guardian.drawsAvoided = (M.Guardian.drawsAvoided or 0) + 1 end
			end
		end
	end
	res = res
		or queryLichess(fen, bs, seenFens)
		or queryChessDB(fen, bs, seenFens)
		or (CFG.USE_LOCAL_ENGINE and bs and M.MiniEngine.search(bs, CFG.LOCAL_MAX_DEPTH, CFG.LOCAL_MAX_NODES, CFG.LOCAL_TIME_BUDGET, seenFens))
	if res then res.bookEntry = be end
	return res
end
return M
