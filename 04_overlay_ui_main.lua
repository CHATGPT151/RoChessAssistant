-- 04_overlay_ui_main.lua (v24.0 APEX-COMPETITIVE: Full-Circle Badge Fit, Dynamic Engine Depth, Tab UI, Official Autoplay)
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

-- ============================================================================
-- OVERLAY + FULL-CIRCLE BADGE FIT + NATIVE ARROW
-- ============================================================================
local Overlay = { gui = nil, badges = {}, highlights = {}, rings = {}, gaps = {}, nativeBoard = nil }
M.Overlay = Overlay

Overlay.gui = Instance.new("ScreenGui")
Overlay.gui.Name = "RoChessV24CompOverlay"
Overlay.gui.ResetOnSpawn = false
Overlay.gui.IgnoreGuiInset = true
Overlay.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Overlay.gui.DisplayOrder = 15
Overlay.gui.Parent = M.PlayerGui

local function clearNativeArrow()
	local b = Overlay.nativeBoard
	Overlay.nativeBoard = nil
	if b then
		pcall(function()
			if b.setArrow then b:setArrow("apex-hint", nil) end
			if b.setTint then b:setTint("apex-hint", nil) end
		end)
	end
end

local function setNativeArrow(uci)
	clearNativeArrow()
	if not CFG.NATIVE_ARROW or not CFG.HINTS_ENABLED or type(uci) ~= "string" or #uci < 4 then return end
	local b = App.board
	if not b or type(Engine.algToIndex64) ~= "function" then return end
	local f = Engine.algToIndex64(uci:sub(1, 2))
	local t = Engine.algToIndex64(uci:sub(3, 4))
	if f == nil or t == nil then return end
	local col = CFG.THEME.ARROW or CFG.THEME.ACCENT
	local ok = pcall(function()
		if b.setTint then b:setTint("apex-hint", f, col, 0.28) end
		if b.setArrow then b:setArrow("apex-hint", f, t, col, 0.14) end
	end)
	if ok then Overlay.nativeBoard = b end
end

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
	if bg and Overlay.gui.IgnoreGuiInset ~= bg.IgnoreGuiInset then
		Overlay.gui.IgnoreGuiInset = bg.IgnoreGuiInset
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
	local d = math.clamp(math.floor(g.minDim * (CFG.BADGE_SCALE or 0.38)), 22, 40)
	local cx = (g.sx + g.w) - (d * 0.24)
	local cy = g.sy + (d * 0.24)
	return math.floor(cx - d * 0.5), math.floor(cy - d * 0.5), d
end

local function clearList(list)
	for i = #list, 1, -1 do
		if list[i].inst then pcall(list[i].inst.Destroy, list[i].inst) end
		list[i] = nil
	end
end

local function addCornerBrackets(parent, col, thick, len, zIdx)
	local cs = {
		{ UDim2.fromOffset(0, 0),        UDim2.fromOffset(len, thick) },
		{ UDim2.fromOffset(0, 0),        UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 0, 0),      UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 0, 0),    UDim2.fromOffset(thick, len) },
		{ UDim2.new(0, 0, 1, -thick),    UDim2.fromOffset(len, thick) },
		{ UDim2.new(0, 0, 1, -len),      UDim2.fromOffset(thick, len) },
		{ UDim2.new(1, -len, 1, -thick), UDim2.fromOffset(len, thick) },
		{ UDim2.new(1, -thick, 1, -len), UDim2.fromOffset(thick, len) },
	}
	for _, c in ipairs(cs) do
		local bar = Instance.new("Frame", parent)
		bar.Position = c[1]; bar.Size = c[2]; bar.BackgroundColor3 = col
		bar.BorderSizePixel = 0; bar.ZIndex = zIdx
	end
end

local function addDistinctBox(list, alg, role, badgeCol, ownerCol, zIdx)
	local g = sqGeo(alg); if not g then return end
	local pad = (role == "dest" or role == "check") and 1 or 3
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(g.w - pad * 2, g.h - pad * 2)
	f.Position = UDim2.fromOffset(g.sx + pad, g.sy + pad)
	f.BackgroundColor3 = badgeCol; f.BorderSizePixel = 0; f.ZIndex = zIdx; f.Parent = Overlay.gui

	if role == "origin" then
		f.BackgroundTransparency = 0.92
		local bl = math.clamp(math.floor(g.minDim * 0.25), 9, 17)
		addCornerBrackets(f, ownerCol, 2.2, bl, zIdx + 1)
		addCornerBrackets(f, badgeCol, 1.2, math.max(5, bl - 4), zIdx + 2)
	elseif role == "dest" then
		f.BackgroundTransparency = 0.74
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 6)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol; st.Thickness = 2.0; st.Transparency = 0.10
	elseif role == "check" then
		f.BackgroundTransparency = 0.75
		Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
		local st = Instance.new("UIStroke", f)
		st.Color = Color3.fromRGB(255, 68, 78); st.Thickness = 2.8
	elseif role == "gap" then
		f.BackgroundTransparency = 0.88
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 5)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol; st.Thickness = 1.2; st.Transparency = 0.35
	else
		f.BackgroundTransparency = 0.84
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 4)
		local st = Instance.new("UIStroke", f)
		st.Color = badgeCol; st.Thickness = 1.5; st.Transparency = 0.22
	end
	list[#list + 1] = { inst = f, alg = alg, pad = pad }
	return list[#list]
end

function Overlay.showSquareHighlights(squares, badge, slotTag)
	if not CFG.SHOW_SQUARE_HIGHLIGHTS or not badge or not squares then return end
	for i = #Overlay.highlights, 1, -1 do
		if Overlay.highlights[i].tag == slotTag then
			pcall(Overlay.highlights[i].inst.Destroy, Overlay.highlights[i].inst)
			table.remove(Overlay.highlights, i)
		end
	end
	local ownerCol = (slotTag == "me") and Color3.fromRGB(255, 255, 248) or Color3.fromRGB(24, 22, 30)
	local seen = {}
	for idx, alg in ipairs(squares) do
		if alg and not seen[alg] then
			seen[alg] = true
			local role = (idx == 1) and "origin" or ((idx == 2) and "dest" or "reason")
			local e = addDistinctBox(Overlay.highlights, alg, role, badge.color, ownerCol, (slotTag == "me") and 10 or 9)
			if e then e.tag = slotTag end
		end
	end
end

function Overlay.updateFatalGaps(gaps)
	clearList(Overlay.gaps)
	if not CFG.SHOW_FATAL_GAPS or not gaps then return end
	for i = 1, math.min(#gaps, 3) do
		local gp = gaps[i]
		local col = (gp.tag == "danger") and Color3.fromRGB(255, 88, 96) or Color3.fromRGB(72, 214, 224)
		addDistinctBox(Overlay.gaps, gp.alg, "gap", col, col, 7)
	end
end

-- Simbol memenuhi satu lingkaran badge penuh dengan UIPadding presisi
function Overlay.placeBadge(slotKey, uci, badge, isWhite)
	if not CFG.SHOW_BADGES or not uci or #uci < 4 or not badge then return end
	local alg = uci:sub(3, 4)
	local x, y, d = badgeRect(alg); if not x then return end
	local st = Overlay.badges[slotKey]
	if not st or not st.circle or not st.circle.Parent then
		local c = Instance.new("Frame")
		c.BorderSizePixel = 0; c.ZIndex = 25; c.ClipsDescendants = true; c.Parent = Overlay.gui
		Instance.new("UICorner", c).CornerRadius = UDim.new(1, 0)
		local ring = Instance.new("UIStroke", c)
		ring.Thickness = 1.8; ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

		local pad = Instance.new("UIPadding", c)
		pad.PaddingLeft = UDim.new(0.08, 0)
		pad.PaddingRight = UDim.new(0.08, 0)
		pad.PaddingTop = UDim.new(0.06, 0)
		pad.PaddingBottom = UDim.new(0.06, 0)

		local lbl = Instance.new("TextLabel", c)
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.Position = UDim2.fromScale(0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextWrapped = false
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.TextYAlignment = Enum.TextYAlignment.Center
		lbl.ZIndex = 26

		st = { circle = c, ring = ring, pad = pad, label = lbl }
		Overlay.badges[slotKey] = st
	end
	st.alg, st.badge = alg, badge
	local sym = M.getBadgeSymbol(badge)
	local len = utf8.len(sym) or #sym
	-- Sedikit lebih lega untuk simbol 1 karakter agar bulat penuh, rapat rapi untuk 2-3 karakter
	local pH = (len <= 1) and 0.08 or ((len == 2) and 0.06 or 0.04)
	local pV = (len <= 1) and 0.06 or 0.10
	st.pad.PaddingLeft = UDim.new(pH, 0)
	st.pad.PaddingRight = UDim.new(pH, 0)
	st.pad.PaddingTop = UDim.new(pV, 0)
	st.pad.PaddingBottom = UDim.new(pV, 0)

	st.circle.Position = UDim2.fromOffset(x, y)
	st.circle.Size = UDim2.fromOffset(d, d)
	st.circle.BackgroundColor3 = badge.color
	st.ring.Color = isWhite and Color3.fromRGB(255, 255, 248) or Color3.fromRGB(24, 22, 30)
	st.label.Text = sym
	st.label.TextColor3 = badge.darkText and Color3.fromRGB(22, 20, 16) or Color3.new(1, 1, 1)
end

function Overlay.updateRings(bs, scan)
	clearList(Overlay.rings)
	if not bs then return end
	if CFG.SHOW_CHECK_RING then
		if BU.inCheck(bs, 1) and bs.wKing then
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.wKing), "check", Color3.fromRGB(255, 64, 72), Color3.new(1, 1, 1), 13)
		end
		if BU.inCheck(bs, -1) and bs.bKing then
			addDistinctBox(Overlay.rings, BU.sqToAlg(bs.bKing), "check", Color3.fromRGB(255, 64, 72), Color3.new(1, 1, 1), 13)
		end
	end
	if CFG.SHOW_HANGING_RING and scan then
		for i = 1, math.min(#scan.hangW, 2) do
			addDistinctBox(Overlay.rings, scan.hangW[i].alg, "reason", Color3.fromRGB(255, 182, 58), Color3.new(1, 1, 1), 12)
		end
		for i = 1, math.min(#scan.hangB, 2) do
			addDistinctBox(Overlay.rings, scan.hangB[i].alg, "reason", Color3.fromRGB(255, 182, 58), Color3.new(1, 1, 1), 12)
		end
	end
end

function Overlay.syncPositions()
	for _, st in pairs(Overlay.badges) do
		if st.circle and st.circle.Parent and st.alg then
			local x, y, d = badgeRect(st.alg)
			if x then
				st.circle.Position = UDim2.fromOffset(x, y)
				st.circle.Size = UDim2.fromOffset(d, d)
			end
		end
	end
	local function sync(list)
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
	sync(Overlay.highlights); sync(Overlay.rings); sync(Overlay.gaps)
end

function Overlay.clearAll()
	clearNativeArrow()
	clearList(Overlay.highlights); clearList(Overlay.rings); clearList(Overlay.gaps)
	for _, st in pairs(Overlay.badges) do if st.circle then pcall(st.circle.Destroy, st.circle) end end
	Overlay.badges = {}
end

-- ============================================================================
-- MINIMALIST COMPETITIVE UI (v24.0 APEX-COMPETITIVE)
-- ============================================================================
local uiGui = Instance.new("ScreenGui")
uiGui.Name = "RoChessV24CompUI"
uiGui.ResetOnSpawn = false
uiGui.IgnoreGuiInset = true
uiGui.DisplayOrder = 20
uiGui.Parent = M.PlayerGui
M.UIGui = uiGui

local T = CFG.THEME
local main = Instance.new("Frame", uiGui)
main.Size = UDim2.fromOffset(320, 254)
main.Position = UDim2.new(0.015, 0, 0.24, 0)
main.BackgroundColor3 = T.BG
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 11)
local mainStroke = Instance.new("UIStroke", main); mainStroke.Color = T.BORDER; mainStroke.Thickness = 1.1; mainStroke.Transparency = 0.2

local hdr = Instance.new("Frame", main)
hdr.Size = UDim2.new(1, 0, 0, 28); hdr.BackgroundColor3 = T.HEADER; hdr.BorderSizePixel = 0
Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 11)

local function mkLbl(parent, sz, pos, txt, col, bold, ts, align)
	local l = Instance.new("TextLabel", parent)
	l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1
	l.Text = txt; l.TextColor3 = col or T.TEXT
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = ts or 10; l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

local function mkBtn(parent, sz, pos, txt, bg, tc)
	local b = Instance.new("TextButton", parent)
	b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.Text = txt
	b.TextColor3 = tc or T.TEXT; b.Font = Enum.Font.GothamBold
	b.TextSize = 9; b.BorderSizePixel = 0; b.AutoButtonColor = true
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local lblTitle = mkLbl(hdr, UDim2.new(1, -60, 1, 0), UDim2.fromOffset(10, 0), "APEX v24 • STANDBY", T.ACCENT, true, 10)
local btnMin   = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -50, 0.5, -10), "_", T.CARD, T.TEXT)
local btnClose = mkBtn(hdr, UDim2.fromOffset(22, 20), UDim2.new(1, -25, 0.5, -10), "×", Color3.fromRGB(168, 52, 64), Color3.new(1, 1, 1))

local evalTrack = Instance.new("Frame", main)
evalTrack.Size = UDim2.new(0, 6, 1, -40); evalTrack.Position = UDim2.fromOffset(6, 34)
evalTrack.BackgroundColor3 = Color3.fromRGB(36, 34, 42); evalTrack.BorderSizePixel = 0
Instance.new("UICorner", evalTrack).CornerRadius = UDim.new(1, 0)
local evalFill = Instance.new("Frame", evalTrack)
evalFill.Size = UDim2.new(1, 0, 0.5, 0); evalFill.Position = UDim2.new(0, 0, 0.5, 0)
evalFill.BackgroundColor3 = Color3.fromRGB(242, 242, 246); evalFill.BorderSizePixel = 0
Instance.new("UICorner", evalFill).CornerRadius = UDim.new(1, 0)

local function setEvalBar(cp, isMate)
	local ratio = isMate and ((cp >= 0) and 0.96 or 0.04) or math.clamp(0.5 + (cp or 0) * 0.055, 0.05, 0.95)
	pcall(function()
		S.TweenService:Create(evalFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(1, 0, ratio, 0),
			Position = UDim2.new(0, 0, 1 - ratio, 0),
		}):Play()
	end)
end

local body = Instance.new("Frame", main)
body.Size = UDim2.new(1, -18, 1, -30); body.Position = UDim2.fromOffset(16, 30); body.BackgroundTransparency = 1

local tabBar = Instance.new("Frame", body)
tabBar.Size = UDim2.new(1, -6, 0, 22); tabBar.Position = UDim2.fromOffset(2, 2)
tabBar.BackgroundColor3 = T.HEADER; tabBar.BorderSizePixel = 0
Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 6)

local TAB_NAMES = { "PLAY", "ENGINE", "VISUAL", "STATS" }
local tabBtns, tabPages = {}, {}
local activeTab = "PLAY"

for i, name in ipairs(TAB_NAMES) do
	local tb = mkBtn(tabBar, UDim2.new(0.25, -3, 1, -4), UDim2.new((i - 1) * 0.25, 2, 0, 2), name, T.HEADER, T.MUTED)
	tabBtns[name] = tb
	local pg = Instance.new("Frame", body)
	pg.Size = UDim2.new(1, -6, 1, -30); pg.Position = UDim2.fromOffset(2, 28)
	pg.BackgroundTransparency = 1; pg.Visible = (name == activeTab)
	tabPages[name] = pg
end

-- === TAB: PLAY ===
local pPlay = tabPages.PLAY
local lblBest   = mkLbl(pPlay, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(4, 4),   "Kamu: -", T.ACCENT, true, 14)
local lblBestD  = mkLbl(pPlay, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(4, 28),  "Feedback: -", T.TEXT, false, 9)
local lblThreat = mkLbl(pPlay, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(4, 46),  "Prediksi: -", Color3.fromRGB(255, 138, 148), true, 9)
local lblOpp    = mkLbl(pPlay, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(4, 66),  "Lawan: -", T.AMBER, true, 10)
local lblGaps   = mkLbl(pPlay, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(4, 86),  "Celah: Aman", T.TEAL, false, 9)
local lblEval   = mkLbl(pPlay, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(4, 106), "Eval: 0.0 • Win: 50% • Mat: 0", T.TEXT, true, 10)
local lblStatus = mkLbl(pPlay, UDim2.new(1, 0, 0, 16), UDim2.fromOffset(4, 126), "Menunggu pertandingan...", T.MUTED, false, 9)

local bHint   = mkBtn(pPlay, UDim2.fromOffset(66, 24), UDim2.fromOffset(4, 150),  "Hint: ON", T.ACCENT, T.ACCENT_DARK)
local bAD     = mkBtn(pPlay, UDim2.fromOffset(64, 24), UDim2.fromOffset(74, 150), "NoDraw", T.CARD_ALT, T.TEXT)
local bQuickA = mkBtn(pPlay, UDim2.fromOffset(66, 24), UDim2.fromOffset(142, 150),"Auto: OFF", T.CARD_ALT, T.TEXT)
local bForce  = mkBtn(pPlay, UDim2.fromOffset(48, 24), UDim2.fromOffset(212, 150),"F7 Go", T.CARD_ALT, T.TEXT)
local bScan   = mkBtn(pPlay, UDim2.fromOffset(28, 24), UDim2.fromOffset(264, 150),"↻", T.SPECTATE, Color3.new(1, 1, 1))

-- === TAB: ENGINE ===
local pEng = tabPages.ENGINE
local bAutoMain = mkBtn(pEng, UDim2.new(0.5, -4, 0, 26), UDim2.fromOffset(2, 4), "Autoplay: OFF (F6)", T.CARD_ALT, T.TEXT)
local bProfile  = mkBtn(pEng, UDim2.new(0.5, -4, 0, 26), UDim2.new(0.5, 2, 0, 4), "Mode: SMART", T.CARD, T.ACCENT)
local bDynDepth = mkBtn(pEng, UDim2.new(0.5, -4, 0, 24), UDim2.fromOffset(2, 36), "DynDepth: ON", T.ACCENT, T.ACCENT_DARK)
local bClock    = mkBtn(pEng, UDim2.new(0.5, -4, 0, 24), UDim2.new(0.5, 2, 0, 36), "Clock Guard: ON", T.CARD_ALT, T.TEXT)
local bStrict   = mkBtn(pEng, UDim2.new(0.5, -4, 0, 24), UDim2.fromOffset(2, 66), "Strict: ON", T.TEAL, T.ACCENT_DARK)
local bDm       = mkBtn(pEng, UDim2.fromOffset(34, 24), UDim2.new(0.5, 2, 0, 66), "D-", T.CARD_ALT, T.TEXT)
local bDp       = mkBtn(pEng, UDim2.fromOffset(34, 24), UDim2.new(0.5, 40, 0, 66), "D+", T.CARD_ALT, T.TEXT)
local lblDepth  = mkLbl(pEng, UDim2.fromOffset(66, 24), UDim2.new(0.5, 78, 0, 66), "D18", T.TEXT, true, 10)
local bCm       = mkBtn(pEng, UDim2.fromOffset(42, 24), UDim2.fromOffset(2, 96), "C-", T.CARD_ALT, T.TEXT)
local bCp       = mkBtn(pEng, UDim2.fromOffset(42, 24), UDim2.fromOffset(48, 96), "C+", T.CARD_ALT, T.TEXT)
local lblCont   = mkLbl(pEng, UDim2.new(1, -100, 0, 24), UDim2.fromOffset(96, 96), "Contempt: 75 | PV: 3", T.MUTED, false, 9)
local lblEngInfo = mkLbl(pEng, UDim2.new(1, -4, 0, 36), UDim2.fromOffset(4, 128), "Endgame auto D20 • <45s D12 • <15s D8\nF6: Toggle Auto • F7: Jalan Paksa", T.MUTED, false, 9)
lblEngInfo.TextWrapped = true

-- === TAB: VISUAL ===
local pVis = tabPages.VISUAL
local bTheme = mkBtn(pVis, UDim2.new(1, -4, 0, 28), UDim2.fromOffset(2, 4), "Theme: OBSIDIAN", T.CARD, T.ACCENT)
local bBdg   = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.fromOffset(2, 38), "Badges: ON", T.TEAL, T.ACCENT_DARK)
local bArrow = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.new(0.5, 2, 0, 38), "Native Arrow: ON", T.ACCENT, T.ACCENT_DARK)
local bSq    = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.fromOffset(2, 68), "Highlights: ON", T.CARD, T.TEXT)
local bGap   = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.new(0.5, 2, 0, 68), "Fatal Gaps: ON", T.CARD, T.TEXT)
local bSym   = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.fromOffset(2, 98), "Symbol: UNICODE", T.CARD, T.TEXT)
local bSfx   = mkBtn(pVis, UDim2.new(0.5, -4, 0, 24), UDim2.new(0.5, 2, 0, 98), "Sound: ON", T.CARD, T.TEXT)
mkLbl(pVis, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 158), "RightShift: UI • End: Unload Bersih", T.MUTED, false, 8)

-- === TAB: STATS ===
local pStat = tabPages.STATS
local lblStat1 = mkLbl(pStat, UDim2.new(1, -4, 0, 20), UDim2.fromOffset(4, 6),  "Akurasi Lawan: 100% | Est. Elo: -", T.TEXT, true, 10)
local lblStat2 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 28), "Auto Moves: 0 • Games: 0 • Avg CPL: 0", T.ACCENT, true, 10)
local lblStat3 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 50), "!! 0 | ★ 0 | ?! 0 | ? 0 | ?? 0", T.MUTED, false, 9)
local lblStat4 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 72), "Engine: - • Depth: D18 • Guard: OK", T.TEAL, false, 9)
local bResetSt = mkBtn(pStat, UDim2.new(1, -4, 0, 24), UDim2.fromOffset(2, 110), "Reset Statistik Sesi", T.CARD_ALT, T.TEXT)

local function applyTheme()
	T = CFG.THEME
	main.BackgroundColor3 = T.BG
	mainStroke.Color = T.BORDER
	hdr.BackgroundColor3 = T.HEADER
	tabBar.BackgroundColor3 = T.HEADER
	lblTitle.TextColor3 = CFG.AUTOPLAY and T.AUTO_ON or T.ACCENT
	lblBest.TextColor3 = T.ACCENT
	lblOpp.TextColor3 = T.AMBER
	lblGaps.TextColor3 = T.TEAL
	bProfile.TextColor3 = T.ACCENT
	bTheme.TextColor3 = T.ACCENT
	bTheme.Text = "Theme: " .. CFG.THEME_NAME
	for name, btn in pairs(tabBtns) do
		local act = (name == activeTab)
		btn.BackgroundColor3 = act and T.CARD_ALT or T.HEADER
		btn.TextColor3 = act and T.ACCENT or T.MUTED
		tabPages[name].Visible = act
	end
end

local function syncVisuals()
	local autoTxt = CFG.AUTOPLAY and "Auto: ON" or "Auto: OFF"
	bQuickA.Text = autoTxt
	bQuickA.BackgroundColor3 = CFG.AUTOPLAY and T.AUTO_ON or T.CARD_ALT
	bQuickA.TextColor3 = CFG.AUTOPLAY and Color3.fromRGB(20, 14, 10) or T.TEXT
	bAutoMain.Text = "Autoplay: " .. (CFG.AUTOPLAY and "ON" or "OFF") .. " (F6)"
	bAutoMain.BackgroundColor3 = CFG.AUTOPLAY and T.AUTO_ON or T.CARD_ALT
	bAutoMain.TextColor3 = CFG.AUTOPLAY and Color3.fromRGB(20, 14, 10) or T.TEXT

	bHint.Text = "Hint: " .. (CFG.HINTS_ENABLED and "ON" or "OFF")
	bHint.BackgroundColor3 = CFG.HINTS_ENABLED and T.ACCENT or T.CARD_ALT
	bHint.TextColor3 = CFG.HINTS_ENABLED and T.ACCENT_DARK or T.TEXT
	bAD.BackgroundColor3 = CFG.ANTI_DRAW and T.TEAL or T.CARD_ALT
	bAD.TextColor3 = CFG.ANTI_DRAW and T.ACCENT_DARK or T.TEXT

	bProfile.Text = "Mode: " .. CFG.AUTOPLAY_PROFILE
	bDynDepth.Text = "DynDepth: " .. (CFG.DYNAMIC_DEPTH and "ON" or "OFF")
	bDynDepth.BackgroundColor3 = CFG.DYNAMIC_DEPTH and T.ACCENT or T.CARD_ALT
	bDynDepth.TextColor3 = CFG.DYNAMIC_DEPTH and T.ACCENT_DARK or T.TEXT
	bClock.Text = "Clock Guard: " .. (CFG.CLOCK_AWARE and "ON" or "OFF")
	bClock.BackgroundColor3 = CFG.CLOCK_AWARE and T.CARD_ALT or T.CARD
	bStrict.Text = "Strict: " .. (CFG.STRICT_COMPETITIVE and "ON" or "OFF")
	bStrict.BackgroundColor3 = CFG.STRICT_COMPETITIVE and T.TEAL or T.CARD_ALT
	bStrict.TextColor3 = CFG.STRICT_COMPETITIVE and T.ACCENT_DARK or T.TEXT
	lblDepth.Text = "D" .. CFG.STOCKFISH_DEPTH
	lblCont.Text = string.format("Contempt: %d | PV: %d", CFG.CONTEMPT, CFG.MULTI_PV)

	bBdg.Text = "Badges: " .. (CFG.SHOW_BADGES and "ON" or "OFF")
	bBdg.BackgroundColor3 = CFG.SHOW_BADGES and T.TEAL or T.CARD_ALT
	bBdg.TextColor3 = CFG.SHOW_BADGES and T.ACCENT_DARK or T.TEXT
	bArrow.Text = "Native Arrow: " .. (CFG.NATIVE_ARROW and "ON" or "OFF")
	bArrow.BackgroundColor3 = CFG.NATIVE_ARROW and T.ACCENT or T.CARD_ALT
	bArrow.TextColor3 = CFG.NATIVE_ARROW and T.ACCENT_DARK or T.TEXT
	bSq.Text = "Highlights: " .. (CFG.SHOW_SQUARE_HIGHLIGHTS and "ON" or "OFF")
	bGap.Text = "Fatal Gaps: " .. (CFG.SHOW_FATAL_GAPS and "ON" or "OFF")
	bSym.Text = "Symbol: " .. CFG.SYMBOL_MODE
	bSfx.Text = "Sound: " .. (CFG.SOUND_ENABLED and "ON" or "OFF")
	applyTheme()
end
syncVisuals()

-- ============================================================================
-- STATE & COMPETITIVE ENGINE CONTROL
-- ============================================================================
local conns, alive = {}, true
local St = {
	sess = nil, fen = nil, autoFen = nil, locked = nil, prevBs = nil, prevCp = nil, prevMate = false,
	prevSug = nil, lastPly = -1, myPlyMarked = -1, myBadge = nil, lastBest = nil, lastBs = nil,
	lastDepth = CFG.STOCKFISH_DEPTH, mateSfx = false, overSfx = false,
	cache = {}, seenFens = {}, accMe = {}, accOpp = {}, cplOpp = {},
	autoMoves = 0, games = 0, qual = { br = 0, best = 0, inacc = 0, mist = 0, blun = 0 },
	gen = 0, mini = false, lastBeat = os.clock(),
}
M.State = St

local function resetMatch()
	St.fen, St.autoFen, St.locked, St.prevBs, St.prevCp, St.prevMate = nil, nil, nil, nil, nil, false
	St.prevSug, St.lastPly, St.myPlyMarked, St.myBadge, St.lastBest, St.lastBs = nil, -1, -1, nil, nil, nil
	St.mateSfx, St.overSfx = false, false
	table.clear(St.accMe); table.clear(St.accOpp); table.clear(St.cplOpp); table.clear(St.seenFens)
	if M.MiniEngine and M.MiniEngine.clearTables then M.MiniEngine.clearTables() end
end

local function avg(t, fb)
	if #t == 0 then return fb or 0 end
	local s = 0; for i = 1, #t do s += t[i] end; return s / #t
end

local PROMO_CODE = { q = 5, r = 4, b = 3, n = 2 }

local function getClockSeconds(sess)
	if not sess or not sess.clocks then return math.huge end
	local ms = sess.clocks[sess.myColor]
	if type(ms) ~= "number" then return math.huge end
	if type(sess.turnStart) == "number" then
		ms = ms - (workspace:GetServerTimeNow() - sess.turnStart) * 1000
	end
	return math.max(0, ms / 1000)
end

local function resolveTargetDepth(sess, scan)
	local d = CFG.STOCKFISH_DEPTH
	if not CFG.DYNAMIC_DEPTH then return d end
	local clk = CFG.CLOCK_AWARE and getClockSeconds(sess) or math.huge
	if clk < CFG.PANIC_SECONDS then return math.min(d, CFG.PANIC_DEPTH) end
	if clk < CFG.PRESSURE_SECONDS then return math.min(d, CFG.TIME_PRESSURE_DEPTH) end
	if scan and (scan.phase == "ENDGAME" or scan.phase == "Endgame") then
		return math.max(d, CFG.ENDGAME_DEPTH)
	end
	return d
end

local function computeDelay(sess, isMate)
	local clk = CFG.CLOCK_AWARE and getClockSeconds(sess) or math.huge
	if clk < CFG.PANIC_SECONDS then return 0.07 end
	if CFG.AUTOPLAY_PROFILE == "INSTANT" then return 0.10 end
	if CFG.AUTOPLAY_PROFILE == "HUMAN" then
		local d = CFG.AUTOPLAY_MIN + math.random() * math.max(0, CFG.AUTOPLAY_MAX - CFG.AUTOPLAY_MIN)
		return math.min(d, clk * 0.10)
	end
	if isMate then return 0.15 end
	local base = 0.24 + math.random() * 0.42
	return math.min(base, clk * 0.08)
end

local function tryAutoPlay(sess, uci)
	if not sess or sess.over or not sess.engine then return false, "bukan sesi aktif" end
	if sess.kind ~= "bot" and sess.kind ~= "online" then return false, "mode tidak didukung" end
	if App.session ~= sess then return false, "sesi berubah" end
	if type(sess.ucis) == "table" and sess.viewPly ~= #sess.ucis then return false, "sedang melihat riwayat" end
	if type(sess.isMyTurn) == "function" and not sess:isMyTurn() then return false, "bukan giliranmu" end
	if type(uci) ~= "string" or #uci < 4 then return false, "uci tidak valid" end

	if type(sess.engine.moveFromUci) == "function" then
		local okLeg, mv = pcall(function() return sess.engine:moveFromUci(uci) end)
		if not okLeg or not mv or mv == 0 then return false, "langkah ilegal" end
	end

	if type(App.onBoardMove) == "function" and type(Engine.algToIndex64) == "function" then
		local f = Engine.algToIndex64(uci:sub(1, 2))
		local t = Engine.algToIndex64(uci:sub(3, 4))
		local p = (#uci >= 5) and (PROMO_CODE[uci:sub(5, 5):lower()] or 0) or 0
		if f ~= nil and t ~= nil then
			local ok, res = pcall(App.onBoardMove, f, t, p, false)
			if ok and res == true then
				St.autoMoves += 1
				return true, "ok"
			end
			return false, "ditolak game"
		end
	end
	return false, "onBoardMove tidak ditemukan"
end

local function forcePlayNow()
	local sess = App.session
	if not sess or not St.lastBest then return end
	local ok, reason = tryAutoPlay(sess, St.lastBest)
	lblStatus.Text = ok and ("F7 Move: " .. (St.lastBs and BU.pretty(St.lastBs, St.lastBest) or St.lastBest)) or ("F7 Gagal: " .. tostring(reason))
end

local function toggleAutoplay()
	CFG.AUTOPLAY = not CFG.AUTOPLAY
	St.autoFen = nil
	syncVisuals(); M.saveSettings()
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

-- Dragging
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

-- Events
for name, btn in pairs(tabBtns) do
	conns[#conns + 1] = btn.Activated:Connect(function() activeTab = name; applyTheme() end)
end
conns[#conns + 1] = btnClose.Activated:Connect(unload)
conns[#conns + 1] = btnMin.Activated:Connect(function()
	St.mini = not St.mini
	body.Visible = not St.mini; evalTrack.Visible = not St.mini
	main.Size = St.mini and UDim2.fromOffset(320, 28) or UDim2.fromOffset(320, 254)
end)
conns[#conns + 1] = bHint.Activated:Connect(function()
	CFG.HINTS_ENABLED = not CFG.HINTS_ENABLED
	if not CFG.HINTS_ENABLED then Overlay.clearAll() end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bAD.Activated:Connect(function()
	CFG.ANTI_DRAW = not CFG.ANTI_DRAW; St.fen, St.locked, St.autoFen = nil, nil, nil; syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bQuickA.Activated:Connect(toggleAutoplay)
conns[#conns + 1] = bAutoMain.Activated:Connect(toggleAutoplay)
conns[#conns + 1] = bForce.Activated:Connect(forcePlayNow)
conns[#conns + 1] = bScan.Activated:Connect(function()
	if St.fen then St.cache[St.fen] = nil end
	St.fen, St.locked, St.autoFen = nil, nil, nil
end)
conns[#conns + 1] = bProfile.Activated:Connect(function()
	local idx = table.find(M.AUTO_PROFILES, CFG.AUTOPLAY_PROFILE) or 1
	CFG.AUTOPLAY_PROFILE = M.AUTO_PROFILES[(idx % #M.AUTO_PROFILES) + 1]
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bDynDepth.Activated:Connect(function() CFG.DYNAMIC_DEPTH = not CFG.DYNAMIC_DEPTH; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bClock.Activated:Connect(function() CFG.CLOCK_AWARE = not CFG.CLOCK_AWARE; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bStrict.Activated:Connect(function() CFG.STRICT_COMPETITIVE = not CFG.STRICT_COMPETITIVE; St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bDm.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.max(8, CFG.STOCKFISH_DEPTH - 1); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bDp.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.min(22, CFG.STOCKFISH_DEPTH + 1); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bCm.Activated:Connect(function() CFG.CONTEMPT = math.max(0, CFG.CONTEMPT - 15); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bCp.Activated:Connect(function() CFG.CONTEMPT = math.min(150, CFG.CONTEMPT + 15); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bTheme.Activated:Connect(function()
	local idx = table.find(M.THEME_ORDER, CFG.THEME_NAME) or 1
	M.setTheme(M.THEME_ORDER[(idx % #M.THEME_ORDER) + 1])
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bBdg.Activated:Connect(function()
	CFG.SHOW_BADGES = not CFG.SHOW_BADGES
	if not CFG.SHOW_BADGES then for _, st in pairs(Overlay.badges) do if st.circle then st.circle:Destroy() end end; Overlay.badges = {} end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bArrow.Activated:Connect(function()
	CFG.NATIVE_ARROW = not CFG.NATIVE_ARROW
	if not CFG.NATIVE_ARROW then clearNativeArrow() elseif St.lastBest then setNativeArrow(St.lastBest) end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bSq.Activated:Connect(function()
	CFG.SHOW_SQUARE_HIGHLIGHTS = not CFG.SHOW_SQUARE_HIGHLIGHTS
	if not CFG.SHOW_SQUARE_HIGHLIGHTS then clearList(Overlay.highlights) end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bGap.Activated:Connect(function()
	CFG.SHOW_FATAL_GAPS = not CFG.SHOW_FATAL_GAPS
	if not CFG.SHOW_FATAL_GAPS then clearList(Overlay.gaps) end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bSym.Activated:Connect(function()
	CFG.SYMBOL_MODE = (CFG.SYMBOL_MODE == "UNICODE") and "CLASSIC" or "UNICODE"
	syncVisuals(); Overlay.syncPositions(); M.saveSettings()
end)
conns[#conns + 1] = bSfx.Activated:Connect(function() CFG.SOUND_ENABLED = not CFG.SOUND_ENABLED; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bResetSt.Activated:Connect(function()
	St.autoMoves, St.games = 0, 0
	St.qual = { br = 0, best = 0, inacc = 0, mist = 0, blun = 0 }
	table.clear(St.accOpp); table.clear(St.cplOpp)
end)

conns[#conns + 1] = S.UserInputService.InputBegan:Connect(function(inp, gp)
	if not alive or gp then return end
	if inp.KeyCode == CFG.UNLOAD_KEY then unload()
	elseif inp.KeyCode == CFG.TOGGLE_UI_KEY then uiGui.Enabled = not uiGui.Enabled; Overlay.gui.Enabled = uiGui.Enabled
	elseif inp.KeyCode == CFG.AUTOPLAY_KEY then toggleAutoplay()
	elseif inp.KeyCode == CFG.FORCE_MOVE_KEY then forcePlayNow() end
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

-- ============================================================================
-- MAIN LOOP
-- ============================================================================
task.spawn(function()
	while alive do
		St.lastBeat = os.clock()
		pcall(function()
			local sess = App.session
			if sess ~= St.sess then
				if sess and sess.engine then St.games += 1 end
				St.sess = sess; resetMatch(); Overlay.clearAll()
			end

			if sess and sess.over then
				if not St.overSfx then
					St.overSfx = true
					local ef = Ad.getFen(sess); local ebs = ef and BU.parseFen(ef)
					if ebs and BU.isCheckmate(ebs) and not St.mateSfx then St.mateSfx = true; playSfx("mate") end
					playSfx("over"); Overlay.clearAll()
				end
				lblTitle.Text = "APEX v24 • GAME OVER"
				lblTitle.TextColor3 = T.AMBER
				return
			end

			if not sess or not sess.engine then
				Overlay.clearAll()
				lblTitle.Text = "APEX v24 • STANDBY"
				lblTitle.TextColor3 = T.MUTED
				return
			end

			local fen = Ad.getFen(sess); if not fen then return end
			local bs = BU.parseFen(fen); if not bs then return end
			local nf = BU.normFen(fen)
			if St.fen ~= fen then St.seenFens[nf] = (St.seenFens[nf] or 0) + 1 end
			if not St.mateSfx and BU.isCheckmate(bs) then St.mateSfx = true; playSfx("mate") end

			local spec = Ad.isSpectating(sess)
			local ucis = (type(sess.ucis) == "table") and sess.ucis or {}
			local ply = #ucis
			local mySide = (sess.myColor == Engine.BLACK) and -1 or 1
			local scan = M.scanBoard(bs)
			local targetDepth = resolveTargetDepth(sess, scan)
			local gaps = M.scanFatalGaps and M.scanFatalGaps(bs, mySide) or {}
			Overlay.updateRings(bs, scan)
			Overlay.updateFatalGaps(gaps)

			if #gaps > 0 then
				local list = {}
				for i = 1, math.min(#gaps, 3) do list[#list + 1] = gaps[i].alg .. (gaps[i].tag == "danger" and "(!)" or "(✦)") end
				lblGaps.Text = "Celah: " .. table.concat(list, "  ")
			else
				lblGaps.Text = "Celah: Aman"
			end

			local curCp = St.prevCp or 0
			local winPct = M.Analytics.toWin(curCp, St.prevMate, mySide)
			setEvalBar(curCp, St.prevMate)
			lblEval.Text = string.format("Eval: %+.1f • Win: %.0f%% • Mat: %+d • %s", curCp, (mySide == 1 and winPct or 100 - winPct), scan.diff, scan.phase)

			local oppElo = (#St.cplOpp > 0) and M.Analytics.elo(avg(St.accOpp, 85), avg(St.cplOpp, 35)) or nil
			lblStat1.Text = string.format("Akurasi Lawan: %.0f%% | Est. Elo: %s", avg(St.accOpp, 100), oppElo and ("~" .. oppElo) or "-")
			lblStat2.Text = string.format("Auto Moves: %d • Games: %d • Avg CPL: %.0f", St.autoMoves, St.games, avg(St.cplOpp, 0))
			lblStat3.Text = string.format("!! %d | ★ %d | ?! %d | ? %d | ?? %d", St.qual.br, St.qual.best, St.qual.inacc, St.qual.mist, St.qual.blun)
			lblStat4.Text = string.format("Engine: %s • D%d • Guard: %s", tostring(M.ApiHealth and M.ApiHealth.lastSource or "-"), St.lastDepth, (M.Guardian and #M.Guardian.lastIssues == 0) and "OK" or "CHECK")

			if spec then
				lblTitle.Text = "APEX v24 • SPECTATOR"
				lblTitle.TextColor3 = T.SPECTATE
				if fen == St.fen then return end
				local pBs, pSug, pMate = St.prevBs, St.prevSug, St.prevMate
				St.fen = fen; St.gen += 1; local g = St.gen
				local res = St.cache[fen] or M.analyzePosition(fen, targetDepth, bs, St.seenFens)
				if not alive or g ~= St.gen or not res then return end
				St.cache[fen] = res; St.lastDepth = res.depth or targetDepth
				if St.prevCp ~= nil and ply > St.lastPly and ply > 0 then
					local lm, wM = ucis[ply], (ply % 2 == 1)
					local badge, _, _, motifs = M.classifyPlayed(pBs, lm, St.prevCp, res.cp, pMate, res.isMate, pSug, wM and 1 or -1)
					Overlay.placeBadge(wM and "slot1" or "slot2", lm, badge, wM)
					Overlay.showSquareHighlights(motifs.squares, badge, wM and "me" or "opp")
					local pretty = pBs and BU.pretty(pBs, lm) or lm
					if wM then lblBest.Text = "Putih: " .. pretty .. " [" .. badge.label .. "]"; lblBest.TextColor3 = badge.color
					else lblOpp.Text = "Hitam: " .. pretty .. " [" .. badge.label .. "]" end
					St.lastPly = ply
				end
				St.prevCp, St.prevMate, St.prevSug, St.prevBs = res.cp, res.isMate, res.best, bs
				lblStatus.Text = "Spectator • " .. (res.source or "API") .. " • D" .. St.lastDepth
				return
			end

			local myW = (mySide == 1)
			local tag = CFG.AUTOPLAY and ("AUTO:" .. CFG.AUTOPLAY_PROFILE) or ("D" .. targetDepth .. (CFG.ANTI_DRAW and "•AD" or ""))
			lblTitle.Text = St.mini and string.format("%+.1f • %s • D%d", curCp, St.lastBest or "-", targetDepth) or ("APEX v24 • " .. tag)
			lblTitle.TextColor3 = CFG.AUTOPLAY and T.AUTO_ON or T.ACCENT

			if not Ad.isMyTurn(sess, fen) then
				St.fen, St.locked, St.autoFen = nil, nil, nil
				clearNativeArrow()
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
				lblStatus.Text = "Analisis kompetitif D" .. targetDepth .. "..."
				res = M.analyzePosition(fen, targetDepth, bs, St.seenFens)
				if not alive or g ~= St.gen or not res then return end
			end
			St.lastDepth = res.depth or targetDepth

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

			if badge.label == "BRILLIANT" then St.qual.br += 1
			elseif badge.label == "BEST" then St.qual.best += 1
			elseif badge.label == "INACCURACY" or badge.label == "DUBIOUS" then St.qual.inacc += 1
			elseif badge.label == "MISTAKE" then St.qual.mist += 1
			elseif badge.label == "BLUNDER" or badge.label == "CRITICAL ERR" then St.qual.blun += 1 end

			St.cache[fen], St.locked, St.myBadge, St.prevSug, St.prevBs = res, fen, badge, res.best, bs
			St.lastBest, St.lastBs = res.best, bs
			St.prevCp, St.prevMate = res.cp, res.isMate

			lblBest.Text = "Kamu: " .. BU.pretty(bs, res.best) .. " [" .. badge.label .. "]"
			lblBest.TextColor3 = badge.color
			lblBestD.Text = (trapInfo and trapInfo.note) or badge.desc
			lblThreat.Text = threat and ("Prediksi: " .. threat.pretty .. (threat.isMate and " (BAHAYA MAT!)" or "")) or "Prediksi: -"
			lblStatus.Text = (res.source or "API") .. " • D" .. St.lastDepth

			if CFG.HINTS_ENABLED then
				Overlay.placeBadge("slot1", res.best, badge, myW)
				Overlay.showSquareHighlights(myM.squares, badge, "me")
				setNativeArrow(res.best)
			end

			if CFG.AUTOPLAY and St.autoFen ~= fen then
				St.autoFen = fen
				local targetMove, targetFen = res.best, fen
				local delay = computeDelay(sess, res.isMate)
				lblStatus.Text = string.format("Autoplay (%.2fs): %s", delay, BU.pretty(bs, targetMove))
				task.delay(delay, function()
					if not alive or not CFG.AUTOPLAY then return end
					if App.session ~= sess or sess.over then return end
					if Ad.getFen(sess) ~= targetFen then return end
					if not Ad.isMyTurn(sess, targetFen) then return end
					local played, reason = tryAutoPlay(sess, targetMove)
					lblStatus.Text = played and ("Autoplay: " .. BU.pretty(bs, targetMove)) or ("Autoplay gagal: " .. tostring(reason))
				end)
			end
		end)
		task.wait(CFG.LOOP_INTERVAL)
	end
end)

print("[RoChess v24.0 APEX-COMPETITIVE] Modul 04 aktif")
return M
