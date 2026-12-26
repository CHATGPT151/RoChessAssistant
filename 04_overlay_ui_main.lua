-- 04_overlay_ui_main.lua (v18.6 Full: Distinct Geometric Markers + Clean Minimal UI)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02 & 03 terlebih dahulu")
local S, CFG, App, Engine = M.Services, M.CFG, M.App, M.Engine
local BU, Ad = M.BoardUtil, M.Adapter

-- Audio SFX
local sfxMate = Instance.new("Sound")
sfxMate.SoundId, sfxMate.Volume, sfxMate.Parent = CFG.SFX_CHECKMATE, CFG.SOUND_VOLUME, S.SoundService
local sfxOver = Instance.new("Sound")
sfxOver.SoundId, sfxOver.Volume, sfxOver.Parent = CFG.SFX_GAME_OVER, CFG.SOUND_VOLUME, S.SoundService
local function playSfx(kind)
	if not CFG.SOUND_ENABLED then return end
	local t = (kind == "mate") and sfxMate or sfxOver
	pcall(function() t.Volume = CFG.SOUND_VOLUME; t.TimePosition = 0; t:Play() end)
end

-- ============================================================================
-- OVERLAY: DISTINCT GEOMETRIC HIGHLIGHTS + BADGE PRESISI
-- ============================================================================
local Overlay = {
	gui = nil,
	badges = {},
	highlights = {},
	rings = {},
}

Overlay.gui = Instance.new("ScreenGui")
Overlay.gui.Name = "RoChessV18Overlay"
Overlay.gui.ResetOnSpawn = false
Overlay.gui.IgnoreGuiInset = true
Overlay.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Overlay.gui.DisplayOrder = 15
Overlay.gui.Parent = M.PlayerGui

local function getBoardRoot()
	local b = App.board
	if not b then return nil end
	local root = b.grid or b.squaresFrame or b.boardFrame or b.frame or b.root or b.container or b.gui
	if typeof(root) ~= "Instance" or not root:IsA("GuiObject") then return nil end
	if root.AbsoluteSize.X < 60 or root.AbsoluteSize.Y < 60 then return nil end
	return root
end

local function sqGeo(alg)
	if type(alg) ~= "string" or #alg < 2 then return nil end
	local root = getBoardRoot()
	if not root or not Overlay.gui then return nil end

	local file = string.byte(alg:sub(1, 1):lower()) - 97
	local rank = (tonumber(alg:sub(2, 2)) or 1) - 1
	if file < 0 or file > 7 or rank < 0 or rank > 7 then return nil end

	local bg = root:FindFirstAncestorOfClass("ScreenGui")
	if bg then
		if Overlay.gui.IgnoreGuiInset ~= bg.IgnoreGuiInset then
			Overlay.gui.IgnoreGuiInset = bg.IgnoreGuiInset
		end
		pcall(function()
			if Overlay.gui.ScreenInsets ~= bg.ScreenInsets then
				Overlay.gui.ScreenInsets = bg.ScreenInsets
			end
		end)
	end

	local relX = root.AbsolutePosition.X - Overlay.gui.AbsolutePosition.X
	local relY = root.AbsolutePosition.Y - Overlay.gui.AbsolutePosition.Y

	local flip = Ad.isFlipped(App.session)
	local col = flip and (7 - file) or file
	local row = flip and rank or (7 - rank)
	local w, h = root.AbsoluteSize.X / 8, root.AbsoluteSize.Y / 8
	local sx, sy = relX + col * w, relY + row * h
	return { sx = sx, sy = sy, w = w, h = h, minDim = math.min(w, h) }
end

local function badgeRect(alg)
	local g = sqGeo(alg); if not g then return nil end
	local d = math.clamp(math.floor(g.minDim * 0.36), 20, 38)
	local cx = (g.sx + g.w) - (d * 0.22)
	local cy = g.sy + (d * 0.22)
	return math.floor(cx - d * 0.5), math.floor(cy - d * 0.5), d
end

local function symSize(d, sym)
	local len = utf8.len(sym or "") or #(sym or "")
	local ratio = (len >= 3) and 0.44 or ((len == 2) and 0.54 or 0.66)
	return math.clamp(math.floor(d * ratio * CFG.SYMBOL_SCALE), 12, math.floor(d * 0.86))
end

local function clearList(list)
	for i = #list, 1, -1 do
		if list[i].inst then pcall(list[i].inst.Destroy, list[i].inst) end
		list[i] = nil
	end
end

-- Helper buat 4 siku penjepit di sudut (ciri khas kotak YANG MAU DIGERAKKAN)
local function addCornerBrackets(parent, col, thick, len, zIdx)
	local corners = {
		{ UDim2.fromOffset(0, 0),         UDim2.fromOffset(len, thick) },
		{ UDim2.fromOffset(0, 0),         UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 0, 0),       UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 0, 0),     UDim2.fromOffset(thick, len) },
		{ UDim2.new(0, 0, 1, -thick),     UDim2.fromOffset(len, thick) },
		{ UDim2.new(0, 0, 1, -len),       UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 1, -thick),  UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 1, -len),  UDim2.fromOffset(thick, len) },
	}
	for _, c in ipairs(corners) do
		local bar = Instance.new("Frame", parent)
		bar.Position = c[1]
		bar.Size = c[2]
		bar.BackgroundColor3 = col
		bar.BorderSizePixel = 0
		bar.ZIndex = zIdx
	end
end

-- Buat kotak dengan ciri khas peran (origin / dest / reason) & pemilik
local function addDistinctBox(list, alg, role, badgeCol, ownerCol, isMe, zIdx, miniSym)
	local g = sqGeo(alg); if not g then return end
	local pad = (role == "dest") and 1 or ((role == "origin") and 3 or 2)

	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(g.w - pad * 2, g.h - pad * 2)
	f.Position = UDim2.fromOffset(g.sx + pad, g.sy + pad)
	f.BackgroundColor3 = badgeCol
	f.BorderSizePixel = 0
	f.ZIndex = zIdx
	f.Parent = Overlay.gui

	if role == "origin" then
		-- 1. YANG MAU DIGERAKKAN: Sangat transparan + 4 siku penjepit
		f.BackgroundTransparency = 0.90
		addCornerBrackets(f, ownerCol, 2.4, math.clamp(math.floor(g.minDim * 0.24), 9, 16), zIdx + 2)
		addCornerBrackets(f, badgeCol, 1.2, math.clamp(math.floor(g.minDim * 0.16), 6, 11), zIdx + 3)

	elseif role == "dest" then
		-- 2. TUJUAN GERAK: Transparan sedang + bingkai ganda tegas (owner + warna badge)
		f.BackgroundTransparency = 0.72
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 5)
		local outer = Instance.new("UIStroke", f)
		outer.Color = ownerCol
		outer.Thickness = 2.6
		outer.Transparency = 0.08

		local inner = Instance.new("Frame", f)
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.Position = UDim2.fromOffset(3, 3)
		inner.BackgroundTransparency = 1
		inner.BorderSizePixel = 0
		inner.ZIndex = zIdx + 1
		Instance.new("UICorner", inner).CornerRadius = UDim.new(0, 4)
		local ist = Instance.new("UIStroke", inner)
		ist.Color = badgeCol
		ist.Thickness = 1.6
		ist.Transparency = 0.15

	else
		-- 3. ALASAN / TARGET: Transparan + garis tipis + strip pemilik + berlian + simbol mini
		f.BackgroundTransparency = 0.80
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 3)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol
		st.Thickness = 1.6
		st.Transparency = 0.22

		local strip = Instance.new("Frame", f)
		strip.Size = UDim2.new(1, 0, 0, 3)
		strip.Position = isMe and UDim2.fromOffset(0, 0) or UDim2.new(0, 0, 1, -3)
		strip.BackgroundColor3 = ownerCol
		strip.BackgroundTransparency = 0.15
		strip.BorderSizePixel = 0
		strip.ZIndex = zIdx + 2

		local dia = Instance.new("Frame", f)
		dia.Size = UDim2.fromOffset(9, 9)
		dia.Position = isMe and UDim2.fromOffset(4, 5) or UDim2.new(0, 4, 1, -14)
		dia.BackgroundColor3 = badgeCol
		dia.BorderSizePixel = 0
		dia.Rotation = 45
		dia.ZIndex = zIdx + 3
		local dst = Instance.new("UIStroke", dia)
		dst.Color = ownerCol
		dst.Thickness = 1.2

		if miniSym and miniSym ~= "" then
			local lbl = Instance.new("TextLabel", f)
			lbl.Size = UDim2.fromOffset(26, 12)
			lbl.Position = isMe and UDim2.fromOffset(16, 4) or UDim2.new(0, 16, 1, -16)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextSize = 9
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = ownerCol
			lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
			lbl.TextStrokeTransparency = 0.35
			lbl.Text = miniSym
			lbl.ZIndex = zIdx + 3
		end
	end

	list[#list + 1] = { inst = f, alg = alg, pad = pad }
	return list[#list]
end

local function reasonCode(badge)
	if not badge then return "!" end
	local sym = M.getBadgeSymbol(badge) or badge.alt or "!"
	if #sym > 3 then sym = badge.alt or sym:sub(1, 2) end
	return sym
end

function Overlay.showSquareHighlights(squares, badge, slotTag)
	if not CFG.SHOW_SQUARE_HIGHLIGHTS or not badge or not squares then return end
	for i = #Overlay.highlights, 1, -1 do
		if Overlay.highlights[i].tag == slotTag then
			pcall(Overlay.highlights[i].inst.Destroy, Overlay.highlights[i].inst)
			table.remove(Overlay.highlights, i)
		end
	end

	local isMe = (slotTag == "me")
	local ownerCol = isMe and Color3.fromRGB(255, 255, 248) or Color3.fromRGB(24, 22, 30)
	local rCode = reasonCode(badge)

	local seen = {}
	for idx, alg in ipairs(squares) do
		if alg and not seen[alg] then
			seen[alg] = true
			local role = (idx == 1) and "origin" or ((idx == 2) and "dest" or "reason")
			local zIdx = (role == "dest") and (isMe and 11 or 10) or (isMe and 10 or 9)
			local entry = addDistinctBox(Overlay.highlights, alg, role, badge.color, ownerCol, isMe, zIdx, rCode)
			if entry then entry.tag = slotTag end
		end
	end
end

function Overlay.placeBadge(slotKey, uci, badge, isWhite)
	if not CFG.SHOW_BADGES or not uci or #uci < 4 or not badge then return end
	local alg = uci:sub(3, 4)
	local x, y, d = badgeRect(alg); if not x then return end
	local st = Overlay.badges[slotKey]
	if not st or not st.circle or not st.circle.Parent then
		local c = Instance.new("Frame")
		c.BorderSizePixel = 0; c.ZIndex = 25; c.Parent = Overlay.gui
		Instance.new("UICorner", c).CornerRadius = UDim.new(1, 0)
		local ring = Instance.new("UIStroke", c); ring.Thickness = 1.8
		local lbl = Instance.new("TextLabel", c)
		lbl.Size = UDim2.fromScale(1, 1); lbl.Position = UDim2.fromOffset(0, -1)
		lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamBlack; lbl.ZIndex = 26
		st = { circle = c, ring = ring, label = lbl }
		Overlay.badges[slotKey] = st
	end
	st.alg, st.badge = alg, badge
	local sym = M.getBadgeSymbol(badge)
	st.circle.Position = UDim2.fromOffset(x, y)
	st.circle.Size = UDim2.fromOffset(d, d)
	st.circle.BackgroundColor3 = badge.color
	st.ring.Color = (isWhite == true) and Color3.fromRGB(255, 255, 245) or Color3.fromRGB(28, 26, 32)
	st.label.Text = sym
	st.label.TextColor3 = badge.darkText and Color3.fromRGB(24, 22, 18) or Color3.new(1, 1, 1)
	st.label.TextSize = symSize(d, sym)
end

function Overlay.updateRings(bs, scan)
	clearList(Overlay.rings)
	if not bs then return end
	if CFG.SHOW_CHECK_RING then
		if BU.inCheck(bs, 1) and bs.wKing then
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.wKing), "dest", Color3.fromRGB(255, 48, 48), Color3.fromRGB(255, 230, 230), true, 13, "+")
		end
		if BU.inCheck(bs, -1) and bs.bKing then
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.bKing), "dest", Color3.fromRGB(255, 48, 48), Color3.fromRGB(255, 230, 230), true, 13, "+")
		end
	end
	if CFG.SHOW_HANGING_RING and scan then
		local function mark(arr)
			for i = 1, math.min(#arr, 2) do
				local col = arr[i].undef and Color3.fromRGB(255, 168, 48) or Color3.fromRGB(245, 212, 82)
				addDistinctBox(Overlay.rings, arr[i].alg, "reason", col, Color3.fromRGB(255, 248, 220), false, 12, arr[i].undef and "!" or "?")
			end
		end
		mark(scan.hangW); mark(scan.hangB)
	end
end

function Overlay.syncPositions()
	for _, st in pairs(Overlay.badges) do
		if st.circle and st.circle.Parent and st.alg then
			local x, y, d = badgeRect(st.alg)
			if x then
				st.circle.Position = UDim2.fromOffset(x, y)
				st.circle.Size = UDim2.fromOffset(d, d)
				st.label.TextSize = symSize(d, M.getBadgeSymbol(st.badge))
			end
		end
	end
	local function syncBoxes(list)
		for _, item in ipairs(list) do
			if item.inst and item.inst.Parent then
				local g = sqGeo(item.alg)
				if g then
					item.inst.Position = UDim2.fromOffset(g.sx + item.pad, g.sy + item.pad)
					item.inst.Size = UDim2.fromOffset(g.w - item.pad * 2, g.h - item.pad * 2)
				end
			end
		end
	end
	syncBoxes(Overlay.highlights)
	syncBoxes(Overlay.rings)
end

function Overlay.clearAll()
	clearList(Overlay.highlights); clearList(Overlay.rings)
	for _, st in pairs(Overlay.badges) do if st.circle then pcall(st.circle.Destroy, st.circle) end end
	Overlay.badges = {}
end

-- ============================================================================
-- UI MINIMALIS
-- ============================================================================
local uiGui = Instance.new("ScreenGui")
uiGui.Name = "RoChessV18UI"
uiGui.ResetOnSpawn = false
uiGui.IgnoreGuiInset = true
uiGui.DisplayOrder = 20
uiGui.Parent = M.PlayerGui

local main = Instance.new("Frame", uiGui)
main.Size = UDim2.fromOffset(298, 240)
main.Position = UDim2.new(0.015, 0, 0.25, 0)
main.BackgroundColor3 = CFG.THEME.BG
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)
local mst = Instance.new("UIStroke", main); mst.Color = CFG.THEME.BORDER; mst.Thickness = 1.2

local hdr = Instance.new("Frame", main)
hdr.Size = UDim2.new(1, 0, 0, 28); hdr.BackgroundColor3 = CFG.THEME.HEADER; hdr.BorderSizePixel = 0
Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 8)

local function mkLbl(parent, sz, pos, txt, col, bold, ts, align)
	local l = Instance.new("TextLabel", parent)
	l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1
	l.Text = txt; l.TextColor3 = col or CFG.THEME.TEXT
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = ts or 10; l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end
local function mkBtn(parent, sz, pos, txt, bg, tc)
	local b = Instance.new("TextButton", parent)
	b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.Text = txt
	b.TextColor3 = tc or Color3.new(1, 1, 1); b.Font = Enum.Font.GothamBold
	b.TextSize = 9; b.BorderSizePixel = 0
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	return b
end

local lblTitle = mkLbl(hdr, UDim2.new(1, -58, 1, 0), UDim2.fromOffset(10, 0), "RoChess " .. CFG.VERSION .. " • STANDBY", CFG.THEME.ACCENT, true, 10)
local btnClose = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -26, 0.5, -10), "×", Color3.fromRGB(178, 56, 56))
local btnMin   = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -51, 0.5, -10), "_", CFG.THEME.CARD, CFG.THEME.TEXT)

local body = Instance.new("Frame", main)
body.Size = UDim2.new(1, 0, 1, -28); body.Position = UDim2.fromOffset(0, 28); body.BackgroundTransparency = 1

local lblStatus = mkLbl(body, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 4), "Menunggu pertandingan...", CFG.THEME.MUTED, false, 9)
local lblBest   = mkLbl(body, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 22), "Kamu: -", CFG.THEME.ACCENT, true, 13)
local lblBestD  = mkLbl(body, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 45), "Alasan: -", CFG.THEME.TEXT, false, 9)
local lblOpp    = mkLbl(body, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 68), "Lawan: -", CFG.THEME.AMBER, true, 11)
local lblOppD   = mkLbl(body, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 86), "Alasan: -", CFG.THEME.MUTED, false, 9)
local lblEval   = mkLbl(body, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 108), "Eval: 0.0  •  Mat: =  •  Depth: " .. CFG.STOCKFISH_DEPTH, CFG.THEME.TEAL, true, 10)
local lblAcc    = mkLbl(body, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 126), "Akurasi: Kamu 100% | Lawan 100%", CFG.THEME.MUTED, false, 9)

local bHint = mkBtn(body, UDim2.fromOffset(62, 24), UDim2.fromOffset(8, 150),  "Hint: ON", CFG.THEME.ACCENT, CFG.THEME.ACCENT_DARK)
local bBdg  = mkBtn(body, UDim2.fromOffset(68, 24), UDim2.fromOffset(74, 150), "Badge: ON", CFG.THEME.TEAL)
local bSq   = mkBtn(body, UDim2.fromOffset(68, 24), UDim2.fromOffset(146, 150), "Kotak: ON", CFG.THEME.PURPLE)
local bSym  = mkBtn(body, UDim2.fromOffset(36, 24), UDim2.fromOffset(218, 150), "UNI", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
local bScan = mkBtn(body, UDim2.fromOffset(34, 24), UDim2.fromOffset(258, 150), "↻", CFG.THEME.SPECTATE)

local bDm   = mkBtn(body, UDim2.fromOffset(30, 20), UDim2.fromOffset(8, 178),  "D-", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
local bDp   = mkBtn(body, UDim2.fromOffset(30, 20), UDim2.fromOffset(42, 178), "D+", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
mkLbl(body, UDim2.new(1, -86, 0, 20), UDim2.fromOffset(78, 178), "RightShift: UI • End: Unload", CFG.THEME.MUTED, false, 8)
mkLbl(body, UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 198), "⌜⌝ = Asal • Bingkai Ganda = Tujuan • ◆ = Alasan", CFG.THEME.MUTED, false, 8)

-- Drag window
local conns, alive = {}, true
local dragging, dragStart, startPos
conns[#conns + 1] = hdr.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging, dragStart, startPos = true, inp.Position, main.Position
		local cc; cc = inp.Changed:Connect(function()
			if inp.UserInputState == Enum.UserInputState.End then dragging = false; if cc then cc:Disconnect() end end
		end)
	end
end)
conns[#conns + 1] = S.UserInputService.InputChanged:Connect(function(inp)
	if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		local d = inp.Position - dragStart
		main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end)

local St = {
	sess = nil, fen = nil, locked = nil, prevBs = nil, prevCp = nil, prevMate = false,
	prevSug = nil, lastPly = -1, myPlyMarked = -1, myBadge = nil, myUci = nil,
	mateSfx = false, overSfx = false, cache = {}, acc1 = {}, acc2 = {}, gen = 0, mini = false,
}
local function reset()
	St.fen, St.locked, St.prevBs, St.prevCp, St.prevMate = nil, nil, nil, nil, false
	St.prevSug, St.lastPly, St.myPlyMarked, St.myBadge, St.myUci = nil, -1, -1, nil, nil
	St.mateSfx, St.overSfx = false, false
	table.clear(St.acc1); table.clear(St.acc2)
end
local function avg(t) if #t == 0 then return 100 end; local s = 0; for i = 1, #t do s += t[i] end; return s / #t end

local function unload()
	if not alive then return end
	alive = false; St.gen += 1
	Overlay.clearAll(); pcall(Overlay.gui.Destroy, Overlay.gui)
	pcall(sfxMate.Destroy, sfxMate); pcall(sfxOver.Destroy, sfxOver)
	for _, c in ipairs(conns) do if c.Connected then c:Disconnect() end end
	pcall(uiGui.Destroy, uiGui)
	env.__RoChessAssistantCleanup = nil
end
env.__RoChessAssistantCleanup = unload

conns[#conns + 1] = btnClose.Activated:Connect(unload)
conns[#conns + 1] = btnMin.Activated:Connect(function()
	St.mini = not St.mini; body.Visible = not St.mini
	main.Size = St.mini and UDim2.fromOffset(298, 28) or UDim2.fromOffset(298, 240)
end)
conns[#conns + 1] = bHint.Activated:Connect(function()
	CFG.HINTS_ENABLED = not CFG.HINTS_ENABLED
	bHint.Text = "Hint: " .. (CFG.HINTS_ENABLED and "ON" or "OFF")
	bHint.BackgroundColor3 = CFG.HINTS_ENABLED and CFG.THEME.ACCENT or Color3.fromRGB(85, 52, 50)
	if not CFG.HINTS_ENABLED then Overlay.clearAll() end
	M.saveSettings()
end)
conns[#conns + 1] = bBdg.Activated:Connect(function()
	CFG.SHOW_BADGES = not CFG.SHOW_BADGES
	bBdg.Text = "Badge: " .. (CFG.SHOW_BADGES and "ON" or "OFF")
	if not CFG.SHOW_BADGES then
		for _, st in pairs(Overlay.badges) do if st.circle then st.circle:Destroy() end end
		Overlay.badges = {}
	end
	M.saveSettings()
end)
conns[#conns + 1] = bSq.Activated:Connect(function()
	CFG.SHOW_SQUARE_HIGHLIGHTS = not CFG.SHOW_SQUARE_HIGHLIGHTS
	bSq.Text = "Kotak: " .. (CFG.SHOW_SQUARE_HIGHLIGHTS and "ON" or "OFF")
	if not CFG.SHOW_SQUARE_HIGHLIGHTS then clearList(Overlay.highlights) end
	M.saveSettings()
end)
conns[#conns + 1] = bSym.Activated:Connect(function()
	CFG.SYMBOL_MODE = (CFG.SYMBOL_MODE == "UNICODE") and "CLASSIC" or "UNICODE"
	bSym.Text = (CFG.SYMBOL_MODE == "UNICODE") and "UNI" or "ASC"
	Overlay.syncPositions(); M.saveSettings()
end)
conns[#conns + 1] = bScan.Activated:Connect(function()
	if St.fen then St.cache[St.fen] = nil end; St.fen, St.locked = nil, nil
end)
conns[#conns + 1] = bDm.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.max(5, CFG.STOCKFISH_DEPTH - 1); St.fen, St.locked = nil, nil; M.saveSettings() end)
conns[#conns + 1] = bDp.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.min(15, CFG.STOCKFISH_DEPTH + 1); St.fen, St.locked = nil, nil; M.saveSettings() end)
conns[#conns + 1] = S.UserInputService.InputBegan:Connect(function(inp, gp)
	if not alive or gp then return end
	if inp.KeyCode == CFG.UNLOAD_KEY then unload()
	elseif inp.KeyCode == CFG.TOGGLE_UI_KEY then uiGui.Enabled = not uiGui.Enabled; Overlay.gui.Enabled = uiGui.Enabled end
end)

local cam = workspace.CurrentCamera
local lastVP = cam and cam.ViewportSize or Vector2.new(1280, 720)
conns[#conns + 1] = S.RunService.RenderStepped:Connect(function()
	if not alive then return end
	if cam and cam.ViewportSize ~= lastVP then
		lastVP = cam.ViewportSize
		local sz, pos = main.AbsoluteSize, main.AbsolutePosition
		main.Position = UDim2.fromOffset(math.clamp(pos.X, 0, math.max(0, lastVP.X - sz.X)), math.clamp(pos.Y, 0, math.max(0, lastVP.Y - sz.Y)))
	end
	Overlay.syncPositions()
end)

task.spawn(function()
	while alive do
		pcall(function()
			local sess = App.session
			if sess ~= St.sess then St.sess = sess; reset(); Overlay.clearAll() end

			if sess and sess.over then
				if not St.overSfx then
					St.overSfx = true
					local ef = Ad.getFen(sess); local ebs = ef and BU.parseFen(ef)
					if ebs and BU.isCheckmate(ebs) and not St.mateSfx then St.mateSfx = true; playSfx("mate") end
					playSfx("over")
					Overlay.clearAll()
				end
				lblTitle.Text = "RoChess " .. CFG.VERSION .. " • GAME OVER"
				lblTitle.TextColor3 = CFG.THEME.AMBER
				return
			end

			if not sess or not sess.engine then
				Overlay.clearAll()
				lblTitle.Text = "RoChess " .. CFG.VERSION .. " • STANDBY"
				lblTitle.TextColor3 = CFG.THEME.MUTED
				return
			end

			local fen = Ad.getFen(sess); if not fen then return end
			local bs = BU.parseFen(fen); if not bs then return end
			if not St.mateSfx and BU.isCheckmate(bs) then St.mateSfx = true; playSfx("mate") end

			local spec = Ad.isSpectating(sess)
			local ucis = (type(sess.ucis) == "table") and sess.ucis or {}
			local ply = #ucis
			local scan = M.scanBoard(bs)
			Overlay.updateRings(bs, scan)
			lblEval.Text = string.format("Eval: %s • Mat: %+d • %s • D%d", St.prevCp and string.format("%+.1f", St.prevCp) or "0.0", scan.diff, scan.phase, CFG.STOCKFISH_DEPTH)

			if spec then
				lblTitle.Text = "RoChess " .. CFG.VERSION .. " • SPECTATOR"
				lblTitle.TextColor3 = CFG.THEME.SPECTATE
				if fen == St.fen then return end
				local pBs, pSug, pMate = St.prevBs, St.prevSug, St.prevMate
				St.fen = fen; St.gen += 1; local g = St.gen
				local res = St.cache[fen] or M.analyzePosition(fen, CFG.STOCKFISH_DEPTH, bs)
				if not alive or g ~= St.gen or not res then return end
				St.cache[fen] = res
				if St.prevCp ~= nil and ply > St.lastPly and ply > 0 then
					local lm, wM = ucis[ply], (ply % 2 == 1)
					local badge, acc, _, motifs = M.classifyPlayed(pBs, lm, St.prevCp, res.cp, pMate, res.isMate, pSug, wM and 1 or -1)
					Overlay.placeBadge(wM and "slot1" or "slot2", lm, badge, wM)
					Overlay.showSquareHighlights(motifs.squares, badge, wM and "me" or "opp")
					local pretty = pBs and BU.pretty(pBs, lm) or lm
					if wM then
						St.acc1[#St.acc1 + 1] = acc; lblBest.Text = "Putih: " .. pretty .. " [" .. badge.label .. "]"; lblBest.TextColor3 = badge.color; lblBestD.Text = badge.desc
					else
						St.acc2[#St.acc2 + 1] = acc; lblOpp.Text = "Hitam: " .. pretty .. " [" .. badge.label .. "]"; lblOppD.Text = badge.desc
					end
					lblAcc.Text = string.format("Akurasi: P %.0f%% | H %.0f%%", avg(St.acc1), avg(St.acc2))
					St.lastPly = ply
				end
				St.prevCp, St.prevMate, St.prevSug, St.prevBs = res.cp, res.isMate, res.best, bs
				lblStatus.Text = "Spectator • " .. (res.source or "API")
				return
			end

			lblTitle.Text = "RoChess " .. CFG.VERSION .. " • PLAYING"
			lblTitle.TextColor3 = CFG.THEME.ACCENT
			local myW = (sess.myColor ~= Engine.BLACK)

			if not Ad.isMyTurn(sess, fen) then
				St.fen, St.locked = nil, nil
				if ply > St.myPlyMarked and ply > 0 and St.myBadge then
					local mv = ucis[ply]
					St.myPlyMarked = ply
					Overlay.placeBadge("slot1", mv, St.myBadge, myW)
					local mm = St.prevBs and M.analyzeMove(St.prevBs, mv, nil) or { squares = { mv:sub(1, 2), mv:sub(3, 4) } }
					Overlay.showSquareHighlights(mm.squares, St.myBadge, "me")
				end
				lblStatus.Text = "Giliran lawan..."
				return
			end

			if fen == St.locked or fen == St.fen then return end
			local pBs, pMate = St.prevBs, St.prevMate
			St.fen = fen; St.gen += 1; local g = St.gen

			local res = St.cache[fen]
			if not res then
				lblStatus.Text = "Menganalisis..."
				res = M.analyzePosition(fen, CFG.STOCKFISH_DEPTH, bs)
				if not alive or g ~= St.gen or not res then return end
			end

			if St.prevCp ~= nil and ply > St.lastPly and ply > 0 then
				local oppMv = ucis[ply]
				local ob, oAcc, _, om = M.classifyPlayed(pBs, oppMv, St.prevCp, res.cp, pMate, res.isMate, nil, myW and -1 or 1)
				St.acc2[#St.acc2 + 1] = oAcc
				Overlay.placeBadge("slot2", oppMv, ob, not myW)
				Overlay.showSquareHighlights(om.squares, ob, "opp")
				lblOpp.Text = "Lawan: " .. (pBs and BU.pretty(pBs, oppMv) or oppMv) .. " [" .. ob.label .. "]"
				lblOpp.TextColor3 = ob.color
				lblOppD.Text = ob.desc
				St.lastPly = ply
			end

			local trapInfo = CFG.AUTO_TRAP_SCAN and M.MiniEngine.scanTrap(bs, res.best) or nil
			local badge, myM = M.classifyHint(bs, res.best, res.cp, res.isMate, res.bookEntry, trapInfo)
			St.cache[fen], St.locked, St.myBadge, St.prevSug, St.prevBs = res, fen, badge, res.best, bs
			St.prevCp, St.prevMate = res.cp, res.isMate

			lblBest.Text = "Kamu: " .. BU.pretty(bs, res.best) .. " [" .. badge.label .. "]"
			lblBest.TextColor3 = badge.color
			lblBestD.Text = (trapInfo and trapInfo.note) or badge.desc
			lblStatus.Text = (res.source or "API") .. " • D" .. (res.depth or CFG.STOCKFISH_DEPTH)
			lblAcc.Text = string.format("Akurasi: Kamu %.0f%% | Lawan %.0f%%", avg(St.acc1), avg(St.acc2))

			if CFG.HINTS_ENABLED then
				Overlay.placeBadge("slot1", res.best, badge, myW)
				Overlay.showSquareHighlights(myM.squares, badge, "me")
			end
		end)
		task.wait(CFG.LOOP_INTERVAL)
	end
end)

print("[RoChess v18.6 Modular] Aktif | Distinct Geometric Markers")
return M
