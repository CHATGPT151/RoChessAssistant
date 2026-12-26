-- 04_overlay_ui_main.lua (v22.0 APEX-AUTO: Overlay + Live Eval Bar + Official Autoplay ON/OFF + Fixed Accuracy/Elo)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02 & 03 terlebih dahulu")
local S, CFG, App, Engine = M.Services, M.CFG, M.App, M.Engine
local BU, Ad = M.BoardUtil, M.Adapter

local sfxMate = Instance.new("Sound")
sfxMate.SoundId, sfxMate.Volume, sfxMate.Parent = CFG.SFX_CHECKMATE, CFG.SOUND_VOLUME, S.SoundService
local sfxOver = Instance.new("Sound")
sfxOver.SoundId, sfxOver.Volume, sfxOver.Parent = CFG.SFX_GAME_OVER, CFG.SOUND_VOLUME, S.SoundService
local function playSfx(kind)
	if not CFG.SOUND_ENABLED then return end
	local t = (kind == "mate") and sfxMate or sfxOver
	pcall(function() t.Volume = CFG.SOUND_VOLUME; t.TimePosition = 0; t:Play() end)
end

local Overlay = { gui = nil, badges = {}, highlights = {}, rings = {}, gaps = {} }
M.Overlay = Overlay

Overlay.gui = Instance.new("ScreenGui")
Overlay.gui.Name = "RoChessV22ApexOverlay"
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
		if Overlay.gui.IgnoreGuiInset ~= bg.IgnoreGuiInset then Overlay.gui.IgnoreGuiInset = bg.IgnoreGuiInset end
		pcall(function() if Overlay.gui.ScreenInsets ~= bg.ScreenInsets then Overlay.gui.ScreenInsets = bg.ScreenInsets end end)
	end
	local relX = root.AbsolutePosition.X - Overlay.gui.AbsolutePosition.X
	local relY = root.AbsolutePosition.Y - Overlay.gui.AbsolutePosition.Y
	local flip = Ad.isFlipped(App.session)
	local col = flip and (7 - file) or file
	local row = flip and rank or (7 - rank)
	local w, h = root.AbsoluteSize.X / 8, root.AbsoluteSize.Y / 8
	return { sx = relX + col * w, sy = relY + row * h, w = w, h = h, minDim = math.min(w, h) }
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

local function addCornerBrackets(parent, col, thick, len, zIdx)
	local corners = {
		{ UDim2.fromOffset(0, 0),        UDim2.fromOffset(len, thick) },
		{ UDim2.fromOffset(0, 0),        UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 0, 0),      UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 0, 0),    UDim2.fromOffset(thick, len) },
		{ UDim2.new(0, 0, 1, -thick),    UDim2.fromOffset(len, thick) },
		{ UDim2.new(0, 0, 1, -len),      UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 1, -thick), UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 1, -len), UDim2.fromOffset(thick, len) },
	}
	for _, c in ipairs(corners) do
		local bar = Instance.new("Frame", parent)
		bar.Position = c[1]; bar.Size = c[2]; bar.BackgroundColor3 = col
		bar.BorderSizePixel = 0; bar.ZIndex = zIdx
	end
end

local function addDistinctBox(list, alg, role, badgeCol, ownerCol, isMe, zIdx, miniSym)
	local g = sqGeo(alg); if not g then return end
	local pad = (role == "dest" or role == "check") and 1 or ((role == "origin") and 3 or 2)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(g.w - pad * 2, g.h - pad * 2)
	f.Position = UDim2.fromOffset(g.sx + pad, g.sy + pad)
	f.BackgroundColor3 = badgeCol; f.BorderSizePixel = 0; f.ZIndex = zIdx; f.Parent = Overlay.gui

	if role == "origin" then
		f.BackgroundTransparency = 0.91
		local bLen = math.clamp(math.floor(g.minDim * 0.27), 10, 18)
		addCornerBrackets(f, Color3.fromRGB(16, 14, 18), 4.6, bLen + 1, zIdx + 1)
		addCornerBrackets(f, ownerCol, 2.6, bLen, zIdx + 2)
		addCornerBrackets(f, badgeCol, 1.3, math.max(6, bLen - 4), zIdx + 3)
	elseif role == "dest" then
		f.BackgroundTransparency = 0.72
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 5)
		local outer = Instance.new("UIStroke", f)
		outer.Color = ownerCol; outer.Thickness = 2.8; outer.Transparency = 0.06
		local inner = Instance.new("Frame", f)
		inner.Size = UDim2.new(1, -6, 1, -6); inner.Position = UDim2.fromOffset(3, 3)
		inner.BackgroundTransparency = 1; inner.BorderSizePixel = 0; inner.ZIndex = zIdx + 1
		Instance.new("UICorner", inner).CornerRadius = UDim.new(0, 4)
		local ist = Instance.new("UIStroke", inner)
		ist.Color = badgeCol; ist.Thickness = 1.6; ist.Transparency = 0.14
	elseif role == "check" then
		f.BackgroundTransparency = 0.74
		Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
		local st = Instance.new("UIStroke", f)
		st.Color = Color3.fromRGB(255, 64, 64); st.Thickness = 3.0; st.Transparency = 0.05
		local ticks = {
			{ UDim2.new(0.5, -1, 0, -2), UDim2.fromOffset(2, 9) },
			{ UDim2.new(0.5, -1, 1, -7), UDim2.fromOffset(2, 9) },
			{ UDim2.new(0, -2, 0.5, -1), UDim2.fromOffset(9, 2) },
			{ UDim2.new(1, -7, 0.5, -1), UDim2.fromOffset(9, 2) },
		}
		for _, t in ipairs(ticks) do
			local tk = Instance.new("Frame", f)
			tk.Position = t[1]; tk.Size = t[2]
			tk.BackgroundColor3 = Color3.fromRGB(255, 224, 224)
			tk.BorderSizePixel = 0; tk.ZIndex = zIdx + 2
		end
	elseif role == "gap" then
		f.BackgroundTransparency = 0.87
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 4)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol; st.Thickness = 1.4; st.Transparency = 0.32
		local xLbl = Instance.new("TextLabel", f)
		xLbl.Size = UDim2.fromScale(1, 1); xLbl.BackgroundTransparency = 1
		xLbl.Text = "×"; xLbl.Font = Enum.Font.GothamBlack
		xLbl.TextSize = math.clamp(math.floor(g.minDim * 0.28), 11, 18)
		xLbl.TextColor3 = badgeCol; xLbl.TextTransparency = 0.25; xLbl.ZIndex = zIdx + 1
	else
		f.BackgroundTransparency = 0.80
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 3)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol; st.Thickness = 1.6; st.Transparency = 0.22
		local strip = Instance.new("Frame", f)
		strip.Size = UDim2.new(1, 0, 0, 3)
		strip.Position = isMe and UDim2.fromOffset(0, 0) or UDim2.new(0, 0, 1, -3)
		strip.BackgroundColor3 = ownerCol; strip.BackgroundTransparency = 0.14
		strip.BorderSizePixel = 0; strip.ZIndex = zIdx + 2
		if miniSym and miniSym ~= "" then
			local lbl = Instance.new("TextLabel", f)
			lbl.Size = UDim2.fromOffset(26, 12)
			lbl.Position = isMe and UDim2.fromOffset(4, 4) or UDim2.new(0, 4, 1, -16)
			lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.GothamBlack; lbl.TextSize = 9
			lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextColor3 = ownerCol
			lbl.TextStrokeColor3 = Color3.new(0, 0, 0); lbl.TextStrokeTransparency = 0.35
			lbl.Text = miniSym; lbl.ZIndex = zIdx + 3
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

function Overlay.updateFatalGaps(gaps)
	clearList(Overlay.gaps)
	if not CFG.SHOW_FATAL_GAPS or not gaps then return end
	for i = 1, math.min(#gaps, 4) do
		local gp = gaps[i]
		local col = (gp.tag == "danger") and Color3.fromRGB(255, 86, 86) or Color3.fromRGB(56, 212, 218)
		addDistinctBox(Overlay.gaps, gp.alg, "gap", col, col, gp.tag == "attack", 7, "")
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
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.wKing), "check", Color3.fromRGB(255, 42, 42), Color3.fromRGB(255, 230, 230), true, 13, "+")
		end
		if BU.inCheck(bs, -1) and bs.bKing then
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.bKing), "check", Color3.fromRGB(255, 42, 42), Color3.fromRGB(255, 230, 230), true, 13, "+")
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
	syncBoxes(Overlay.highlights); syncBoxes(Overlay.rings); syncBoxes(Overlay.gaps)
end

function Overlay.clearAll()
	clearList(Overlay.highlights); clearList(Overlay.rings); clearList(Overlay.gaps)
	for _, st in pairs(Overlay.badges) do if st.circle then pcall(st.circle.Destroy, st.circle) end end
	Overlay.badges = {}
end

-- ============================================================================
-- UI v22.0 APEX-AUTO (+ EVAL BAR + OFFICIAL AUTOPLAY ON/OFF + FIXED ACCURACY/ELO)
-- ============================================================================
local uiGui = Instance.new("ScreenGui")
uiGui.Name = "RoChessV22ApexUI"
uiGui.ResetOnSpawn = false
uiGui.IgnoreGuiInset = true
uiGui.DisplayOrder = 20
uiGui.Parent = M.PlayerGui
M.UIGui = uiGui

local main = Instance.new("Frame", uiGui)
main.Size = UDim2.fromOffset(324, 274)
main.Position = UDim2.new(0.014, 0, 0.22, 0)
main.BackgroundColor3 = CFG.THEME.BG
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local mst = Instance.new("UIStroke", main); mst.Color = CFG.THEME.BORDER; mst.Thickness = 1.2

local evalTrack = Instance.new("Frame", main)
evalTrack.Size = UDim2.new(0, 8, 1, -38); evalTrack.Position = UDim2.fromOffset(5, 33)
evalTrack.BackgroundColor3 = Color3.fromRGB(44, 42, 40); evalTrack.BorderSizePixel = 0
Instance.new("UICorner", evalTrack).CornerRadius = UDim.new(0, 4)

local evalFill = Instance.new("Frame", evalTrack)
evalFill.Size = UDim2.new(1, 0, 0.5, 0); evalFill.Position = UDim2.new(0, 0, 0.5, 0)
evalFill.BackgroundColor3 = Color3.fromRGB(242, 244, 238); evalFill.BorderSizePixel = 0
Instance.new("UICorner", evalFill).CornerRadius = UDim.new(0, 4)

local function setEvalBar(cp, isMate)
	local ratio = isMate and ((cp >= 0) and 0.96 or 0.04) or math.clamp(0.5 + (cp or 0) * 0.055, 0.05, 0.95)
	evalFill.Size = UDim2.new(1, 0, ratio, 0)
	evalFill.Position = UDim2.new(0, 0, 1 - ratio, 0)
end

local hdr = Instance.new("Frame", main)
hdr.Size = UDim2.new(1, 0, 0, 28); hdr.BackgroundColor3 = CFG.THEME.HEADER; hdr.BorderSizePixel = 0
Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 10)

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

local lblTitle  = mkLbl(hdr, UDim2.new(1, -58, 1, 0), UDim2.fromOffset(10, 0), "APEX v22.0 • STANDBY", CFG.THEME.ACCENT, true, 10)
local btnClose  = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -26, 0.5, -10), "×", Color3.fromRGB(182, 56, 56))
local btnMin    = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -51, 0.5, -10), "_", CFG.THEME.CARD, CFG.THEME.TEXT)

local body = Instance.new("Frame", main)
body.Size = UDim2.new(1, -16, 1, -28); body.Position = UDim2.fromOffset(16, 28); body.BackgroundTransparency = 1

local lblStatus = mkLbl(body, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 4),   "Menunggu pertandingan...", CFG.THEME.MUTED, false, 9)
local lblBest   = mkLbl(body, UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 20),  "Kamu: -", CFG.THEME.ACCENT, true, 13)
local lblBestD  = mkLbl(body, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 44),  "Alasan: -", CFG.THEME.TEXT, false, 9)
local lblThreat = mkLbl(body, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 62),  "Prediksi Lawan: -", Color3.fromRGB(255, 138, 138), true, 9)
local lblOpp    = mkLbl(body, UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 82),  "Lawan: -", CFG.THEME.AMBER, true, 11)
local lblGaps   = mkLbl(body, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 102), "Celah Fatal: Aman", Color3.fromRGB(86, 224, 232), false, 9)
local lblEval   = mkLbl(body, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 122), "Eval: 0.0 • Win: 50% • Mat: =", CFG.THEME.TEAL, true, 10)
local lblAcc    = mkLbl(body, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 140), "Akurasi Lawan: 100% | Est. Elo: -", CFG.THEME.MUTED, false, 9)

-- Baris tombol 1
local bHint = mkBtn(body, UDim2.fromOffset(56, 24), UDim2.fromOffset(6, 162),  "Hint: ON", CFG.THEME.ACCENT, CFG.THEME.ACCENT_DARK)
local bAD   = mkBtn(body, UDim2.fromOffset(60, 24), UDim2.fromOffset(66, 162), "NoDraw", Color3.fromRGB(52, 184, 138))
local bSq   = mkBtn(body, UDim2.fromOffset(48, 24), UDim2.fromOffset(130, 162),"Kotak", CFG.THEME.PURPLE)
local bGap  = mkBtn(body, UDim2.fromOffset(48, 24), UDim2.fromOffset(182, 162),"Celah", Color3.fromRGB(48, 168, 178))
local bSym  = mkBtn(body, UDim2.fromOffset(36, 24), UDim2.fromOffset(234, 162),"UNI", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
local bScan = mkBtn(body, UDim2.fromOffset(26, 24), UDim2.fromOffset(274, 162),"↻", CFG.THEME.SPECTATE)

-- Baris tombol 2
local bDm   = mkBtn(body, UDim2.fromOffset(28, 22), UDim2.fromOffset(6, 192),  "D-", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
local bDp   = mkBtn(body, UDim2.fromOffset(28, 22), UDim2.fromOffset(38, 192), "D+", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
local bBdg  = mkBtn(body, UDim2.fromOffset(50, 22), UDim2.fromOffset(70, 192), "Badge", CFG.THEME.TEAL)
local bAuto = mkBtn(body, UDim2.fromOffset(74, 22), UDim2.fromOffset(124, 192),"Auto: OFF", CFG.THEME.CARD_ALT, CFG.THEME.TEXT)
mkLbl(body, UDim2.fromOffset(96, 22), UDim2.fromOffset(204, 192), "F6:Auto • RShift:UI", CFG.THEME.MUTED, false, 8)
mkLbl(body, UDim2.new(1, -12, 0, 14), UDim2.fromOffset(6, 222),  "⌜⌝ Asal • Ganda Tujuan • ⊕ Skak • × Celah • End: Unload", CFG.THEME.MUTED, false, 8)

local function syncToggleVisuals()
	bHint.Text = "Hint: " .. (CFG.HINTS_ENABLED and "ON" or "OFF")
	bHint.BackgroundColor3 = CFG.HINTS_ENABLED and CFG.THEME.ACCENT or Color3.fromRGB(85, 52, 50)
	bHint.TextColor3 = CFG.HINTS_ENABLED and CFG.THEME.ACCENT_DARK or CFG.THEME.TEXT
	bAD.BackgroundColor3 = CFG.ANTI_DRAW and Color3.fromRGB(52, 184, 138) or CFG.THEME.CARD_ALT
	bBdg.BackgroundColor3 = CFG.SHOW_BADGES and CFG.THEME.TEAL or CFG.THEME.CARD_ALT
	bSq.BackgroundColor3 = CFG.SHOW_SQUARE_HIGHLIGHTS and CFG.THEME.PURPLE or CFG.THEME.CARD_ALT
	bGap.BackgroundColor3 = CFG.SHOW_FATAL_GAPS and Color3.fromRGB(48, 168, 178) or CFG.THEME.CARD_ALT
	bSym.Text = (CFG.SYMBOL_MODE == "UNICODE") and "UNI" or "ASC"
	bAuto.Text = CFG.AUTOPLAY and "Auto: ON" or "Auto: OFF"
	bAuto.BackgroundColor3 = CFG.AUTOPLAY and CFG.THEME.AUTO_ON or CFG.THEME.CARD_ALT
	bAuto.TextColor3 = CFG.AUTOPLAY and Color3.fromRGB(20, 16, 12) or CFG.THEME.TEXT
end
syncToggleVisuals()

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
	sess = nil, fen = nil, autoFen = nil, locked = nil, prevBs = nil, prevCp = nil, prevMate = false,
	prevSug = nil, lastPly = -1, myPlyMarked = -1, myBadge = nil, myUci = nil,
	mateSfx = false, overSfx = false, cache = {}, seenFens = {},
	accMe = {}, accOpp = {}, cplOpp = {}, gen = 0, mini = false, lastBeat = os.clock(),
}
M.State = St

local function reset()
	St.fen, St.autoFen, St.locked, St.prevBs, St.prevCp, St.prevMate = nil, nil, nil, nil, nil, false
	St.prevSug, St.lastPly, St.myPlyMarked, St.myBadge, St.myUci = nil, -1, -1, nil, nil
	St.mateSfx, St.overSfx = false, false
	table.clear(St.accMe); table.clear(St.accOpp); table.clear(St.cplOpp); table.clear(St.seenFens)
	if M.MiniEngine.clearTables then M.MiniEngine.clearTables() end
end

local function avg(t, fallback)
	if #t == 0 then return fallback or 100 end
	local s = 0; for i = 1, #t do s += t[i] end; return s / #t
end

local PROMO_CODE = { q = 5, r = 4, b = 3, n = 2 }

local function isLivePlayableSession(sess)
	if not sess or sess.over or not sess.engine then return false end
	if sess.kind ~= "bot" and sess.kind ~= "online" then return false end
	if sess.myColor ~= Engine.WHITE and sess.myColor ~= Engine.BLACK then return false end
	if type(sess.ucis) ~= "table" or sess.viewPly ~= #sess.ucis then return false end
	return true
end

local function tryAutoPlay(sess, uci)
	if not isLivePlayableSession(sess) then return false, "bukan sesi aktif" end
	if App.session ~= sess then return false, "sesi berubah" end
	if type(sess.isMyTurn) == "function" and not sess:isMyTurn() then return false, "bukan giliranmu" end
	if type(uci) ~= "string" or #uci < 4 then return false, "uci tidak valid" end

	-- Pastikan langkah legal di engine internal game
	if type(sess.engine.moveFromUci) == "function" then
		local okLeg, mv = pcall(function() return sess.engine:moveFromUci(uci) end)
		if not okLeg or not mv or mv == 0 then
			return false, "langkah ilegal di game"
		end
	end

	-- Eksekusi resmi RoChess: App.onBoardMove(fromIdx64, toIdx64, promoCode, false)
	if type(App.onBoardMove) == "function" and type(Engine.algToIndex64) == "function" then
		local fromIdx = Engine.algToIndex64(uci:sub(1, 2))
		local toIdx = Engine.algToIndex64(uci:sub(3, 4))
		local promo = (#uci >= 5) and (PROMO_CODE[uci:sub(5, 5):lower()] or 0) or 0
		if fromIdx ~= nil and toIdx ~= nil then
			local ok, res = pcall(App.onBoardMove, fromIdx, toIdx, promo, false)
			if ok and res == true then
				return true, "ok"
			end
			return false, "ditolak game"
		end
	end

	return false, "onBoardMove tidak ditemukan"
end

local function toggleAutoplay()
	CFG.AUTOPLAY = not CFG.AUTOPLAY
	St.autoFen = nil
	syncToggleVisuals()
	M.saveSettings()
end

local function unload()
	if not alive then return end
	alive = false; St.gen += 1
	if M.Guardian and M.Guardian.stop then pcall(M.Guardian.stop) end
	Overlay.clearAll(); pcall(Overlay.gui.Destroy, Overlay.gui)
	pcall(sfxMate.Destroy, sfxMate); pcall(sfxOver.Destroy, sfxOver)
	for _, c in ipairs(conns) do if c.Connected then c:Disconnect() end end
	pcall(uiGui.Destroy, uiGui)
	env.__RoChessAssistantCleanup = nil
end
env.__RoChessAssistantCleanup = unload

conns[#conns + 1] = btnClose.Activated:Connect(unload)
conns[#conns + 1] = btnMin.Activated:Connect(function()
	St.mini = not St.mini; body.Visible = not St.mini; evalTrack.Visible = not St.mini
	main.Size = St.mini and UDim2.fromOffset(324, 28) or UDim2.fromOffset(324, 274)
end)
conns[#conns + 1] = bHint.Activated:Connect(function()
	CFG.HINTS_ENABLED = not CFG.HINTS_ENABLED
	if not CFG.HINTS_ENABLED then Overlay.clearAll() end
	syncToggleVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bAD.Activated:Connect(function()
	CFG.ANTI_DRAW = not CFG.ANTI_DRAW
	St.fen, St.locked, St.autoFen = nil, nil, nil
	syncToggleVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bBdg.Activated:Connect(function()
	CFG.SHOW_BADGES = not CFG.SHOW_BADGES
	if not CFG.SHOW_BADGES then
		for _, st in pairs(Overlay.badges) do if st.circle then st.circle:Destroy() end end
		Overlay.badges = {}
	end
	syncToggleVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bSq.Activated:Connect(function()
	CFG.SHOW_SQUARE_HIGHLIGHTS = not CFG.SHOW_SQUARE_HIGHLIGHTS
	if not CFG.SHOW_SQUARE_HIGHLIGHTS then clearList(Overlay.highlights) end
	syncToggleVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bGap.Activated:Connect(function()
	CFG.SHOW_FATAL_GAPS = not CFG.SHOW_FATAL_GAPS
	if not CFG.SHOW_FATAL_GAPS then clearList(Overlay.gaps) end
	syncToggleVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bSym.Activated:Connect(function()
	CFG.SYMBOL_MODE = (CFG.SYMBOL_MODE == "UNICODE") and "CLASSIC" or "UNICODE"
	syncToggleVisuals(); Overlay.syncPositions(); M.saveSettings()
end)
conns[#conns + 1] = bAuto.Activated:Connect(toggleAutoplay)
conns[#conns + 1] = bScan.Activated:Connect(function()
	if St.fen then St.cache[St.fen] = nil end
	St.fen, St.locked, St.autoFen = nil, nil, nil
end)
conns[#conns + 1] = bDm.Activated:Connect(function()
	CFG.STOCKFISH_DEPTH = math.max(5, CFG.STOCKFISH_DEPTH - 1)
	St.fen, St.locked = nil, nil; M.saveSettings()
end)
conns[#conns + 1] = bDp.Activated:Connect(function()
	CFG.STOCKFISH_DEPTH = math.min(15, CFG.STOCKFISH_DEPTH + 1)
	St.fen, St.locked = nil, nil; M.saveSettings()
end)
conns[#conns + 1] = S.UserInputService.InputBegan:Connect(function(inp, gp)
	if not alive or gp then return end
	if inp.KeyCode == CFG.UNLOAD_KEY then unload()
	elseif inp.KeyCode == CFG.TOGGLE_UI_KEY then uiGui.Enabled = not uiGui.Enabled; Overlay.gui.Enabled = uiGui.Enabled
	elseif inp.KeyCode == CFG.AUTOPLAY_KEY then toggleAutoplay() end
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
		St.lastBeat = os.clock()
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
				lblTitle.Text = "APEX v22.0 • GAME OVER"
				lblTitle.TextColor3 = CFG.THEME.AMBER
				return
			end

			if not sess or not sess.engine then
				Overlay.clearAll()
				lblTitle.Text = "APEX v22.0 • STANDBY"
				lblTitle.TextColor3 = CFG.THEME.MUTED
				return
			end

			local fen = Ad.getFen(sess); if not fen then return end
			local bs = BU.parseFen(fen); if not bs then return end
			local nf = BU.normFen(fen)
			if St.fen ~= fen then
				St.seenFens[nf] = (St.seenFens[nf] or 0) + 1
			end

			if not St.mateSfx and BU.isCheckmate(bs) then St.mateSfx = true; playSfx("mate") end

			local spec = Ad.isSpectating(sess)
			local ucis = (type(sess.ucis) == "table") and sess.ucis or {}
			local ply = #ucis
			local mySide = (sess.myColor == Engine.BLACK) and -1 or 1
			local scan = M.scanBoard(bs)
			local gaps = M.scanFatalGaps and M.scanFatalGaps(bs, mySide) or {}
			Overlay.updateRings(bs, scan)
			Overlay.updateFatalGaps(gaps)

			if #gaps > 0 then
				local list = {}
				for i = 1, math.min(#gaps, 3) do
					list[#list + 1] = gaps[i].alg .. (gaps[i].tag == "danger" and "(!)" or "(✦)")
				end
				lblGaps.Text = "Celah Fatal: " .. table.concat(list, "  ")
			else
				lblGaps.Text = "Celah Fatal: Aman"
			end

			local curCp = St.prevCp or 0
			local winPct = M.Analytics.toWin(curCp, St.prevMate, mySide)
			setEvalBar(curCp, St.prevMate)
			lblEval.Text = string.format("Eval: %+.1f • Win: %.0f%% • Mat: %+d • %s", curCp, (mySide == 1 and winPct or 100 - winPct), scan.diff, scan.phase)

			if spec then
				lblTitle.Text = "APEX v22.0 • SPECTATOR"
				lblTitle.TextColor3 = CFG.THEME.SPECTATE
				if fen == St.fen then return end
				local pBs, pSug, pMate = St.prevBs, St.prevSug, St.prevMate
				St.fen = fen; St.gen += 1; local g = St.gen
				local res = St.cache[fen] or M.analyzePosition(fen, CFG.STOCKFISH_DEPTH, bs, St.seenFens)
				if not alive or g ~= St.gen or not res then return end
				St.cache[fen] = res
				if St.prevCp ~= nil and ply > St.lastPly and ply > 0 then
					local lm, wM = ucis[ply], (ply % 2 == 1)
					local badge, acc, _, motifs = M.classifyPlayed(pBs, lm, St.prevCp, res.cp, pMate, res.isMate, pSug, wM and 1 or -1)
					Overlay.placeBadge(wM and "slot1" or "slot2", lm, badge, wM)
					Overlay.showSquareHighlights(motifs.squares, badge, wM and "me" or "opp")
					local pretty = pBs and BU.pretty(pBs, lm) or lm
					if wM then
						St.accMe[#St.accMe + 1] = acc; lblBest.Text = "Putih: " .. pretty .. " [" .. badge.label .. "]"; lblBest.TextColor3 = badge.color; lblBestD.Text = badge.desc
					else
						St.accOpp[#St.accOpp + 1] = acc; lblOpp.Text = "Hitam: " .. pretty .. " [" .. badge.label .. "]"
					end
					lblAcc.Text = string.format("Akurasi: P %.0f%% | H %.0f%%", avg(St.accMe, 100), avg(St.accOpp, 100))
					St.lastPly = ply
				end
				St.prevCp, St.prevMate, St.prevSug, St.prevBs = res.cp, res.isMate, res.best, bs
				lblStatus.Text = "Spectator • " .. (res.source or "API")
				return
			end

			lblTitle.Text = "APEX v22.0 • " .. (CFG.AUTOPLAY and "AUTO" or (CFG.ANTI_DRAW and "NO-DRAW" or "PLAY"))
			lblTitle.TextColor3 = CFG.AUTOPLAY and CFG.THEME.AUTO_ON or CFG.THEME.ACCENT
			local myW = (mySide == 1)

			if not Ad.isMyTurn(sess, fen) then
				St.fen, St.locked, St.autoFen = nil, nil, nil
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
				res = M.analyzePosition(fen, CFG.STOCKFISH_DEPTH, bs, St.seenFens)
				if not alive or g ~= St.gen or not res then return end
			end

			if St.prevCp ~= nil and ply > St.lastPly and ply > 0 then
				local oppMv = ucis[ply]
				local ob, oAcc, oCpl, om = M.classifyPlayed(pBs, oppMv, St.prevCp, res.cp, pMate, res.isMate, nil, myW and -1 or 1)
				St.accOpp[#St.accOpp + 1] = oAcc
				St.cplOpp[#St.cplOpp + 1] = oCpl * 100
				Overlay.placeBadge("slot2", oppMv, ob, not myW)
				Overlay.showSquareHighlights(om.squares, ob, "opp")
				lblOpp.Text = "Lawan: " .. (pBs and BU.pretty(pBs, oppMv) or oppMv) .. " [" .. ob.label .. "]"
				lblOpp.TextColor3 = ob.color
				St.lastPly = ply
			end

			local trapInfo = CFG.AUTO_TRAP_SCAN and M.MiniEngine.scanTrap(bs, res.best, St.seenFens) or nil
			local threat = M.MiniEngine.predictThreat and M.MiniEngine.predictThreat(bs, res.best, St.seenFens) or nil
			local badge, myM = M.classifyHint(bs, res.best, res.cp, res.isMate, res.bookEntry, trapInfo, res.drawAvoided)

			St.cache[fen], St.locked, St.myBadge, St.prevSug, St.prevBs = res, fen, badge, res.best, bs
			St.prevCp, St.prevMate = res.cp, res.isMate

			lblBest.Text = "Kamu: " .. BU.pretty(bs, res.best) .. " [" .. badge.label .. "]"
			lblBest.TextColor3 = badge.color
			lblBestD.Text = (trapInfo and trapInfo.note) or badge.desc
			lblThreat.Text = threat and ("Prediksi Lawan: " .. threat.pretty .. (threat.isMate and " (BAHAYA MAT!)" or "")) or "Prediksi Lawan: -"
			lblStatus.Text = (res.source or "API") .. " • D" .. (res.depth or CFG.STOCKFISH_DEPTH)
			local oppElo = (#St.cplOpp > 0) and M.Analytics.elo(avg(St.accOpp, 85), avg(St.cplOpp, 35)) or nil
			lblAcc.Text = string.format("Akurasi Lawan: %.0f%% | Est. Elo Lawan: %s", avg(St.accOpp, 100), oppElo and ("~" .. oppElo) or "-")

			if CFG.HINTS_ENABLED then
				Overlay.placeBadge("slot1", res.best, badge, myW)
				Overlay.showSquareHighlights(myM.squares, badge, "me")
			end

			if CFG.AUTOPLAY and St.autoFen ~= fen then
				St.autoFen = fen
				local targetMove, targetFen = res.best, fen
				task.delay(CFG.AUTOPLAY_DELAY or 0.35, function()
					if not alive or not CFG.AUTOPLAY then return end
					if App.session ~= sess or sess.over then return end
					if Ad.getFen(sess) ~= targetFen then return end
					if not Ad.isMyTurn(sess, targetFen) then return end

					local played, reason = tryAutoPlay(sess, targetMove)
					lblStatus.Text = played
						and ("Autoplay: " .. BU.pretty(bs, targetMove))
						or ("Autoplay gagal: " .. tostring(reason))
				end)
			end
		end)
		task.wait(CFG.LOOP_INTERVAL)
	end
end)

print("[RoChess v22.0 APEX-AUTO] Modul 04 aktif")
return M
