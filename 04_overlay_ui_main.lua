-- 04_overlay_ui_main.lua (v28.0: Guaranteed UI Display, Full-Circle Badges, Native Arrow, Competitive Tabs)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = assert(env.RoChessMod, "Load 01, 02 & 03 terlebih dahulu")
local S, CFG, App, Engine = M.Services, M.CFG, M.App, M.Engine
local BU, Ad = M.BoardUtil, M.Adapter

local function getGuiParent()
	if type(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	return M.PlayerGui or S.Players.LocalPlayer:WaitForChild("PlayerGui")
end
local UI_PARENT = getGuiParent()

for _, oldName in ipairs({ "RoChessV24CompOverlay", "RoChessV24CompUI", "RoChessV28Overlay", "RoChessV28UI" }) do
	local old1 = UI_PARENT:FindFirstChild(oldName)
	if old1 then pcall(old1.Destroy, old1) end
	if M.PlayerGui and M.PlayerGui ~= UI_PARENT then
		local old2 = M.PlayerGui:FindFirstChild(oldName)
		if old2 then pcall(old2.Destroy, old2) end
	end
end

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
-- OVERLAY
-- ============================================================================
local Overlay = { gui = nil, badges = {}, highlights = {}, rings = {}, gaps = {}, nativeBoard = nil }
M.Overlay = Overlay

Overlay.gui = Instance.new("ScreenGui")
Overlay.gui.Name = "RoChessV28Overlay"
Overlay.gui.ResetOnSpawn = false
Overlay.gui.IgnoreGuiInset = true
Overlay.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Overlay.gui.DisplayOrder = 990
Overlay.gui.Enabled = true
Overlay.gui.Parent = UI_PARENT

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
	local e = M.Engine or Engine
	local b = (M.App and M.App.board) or App.board
	if not b or not e or type(e.algToIndex64) ~= "function" then return end
	local f = e.algToIndex64(uci:sub(1, 2))
	local t = e.algToIndex64(uci:sub(3, 4))
	if f == nil or t == nil then return end
	local col = CFG.THEME.ARROW or CFG.THEME.ACCENT
	local ok = pcall(function()
		if b.setTint then b:setTint("apex-hint", f, col, 0.30) end
		if b.setArrow then b:setArrow("apex-hint", f, t, col, 0.14) end
	end)
	if ok then Overlay.nativeBoard = b end
end

local function getBoardRoot()
	local b = (M.App and M.App.board) or App.board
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
	local flip = Ad.isFlipped((M.App and M.App.session) or App.session)
	local col = flip and (7 - file) or file
	local row = flip and rank or (7 - rank)
	local w, h = root.AbsoluteSize.X / 8, root.AbsoluteSize.Y / 8
	return { sx = relX + col * w, sy = relY + row * h, w = w, h = h, minDim = math.min(w, h) }
end

local function badgeRect(alg)
	local g = sqGeo(alg); if not g then return nil end
	local d = math.clamp(math.floor(g.minDim * (CFG.BADGE_SCALE or 0.40)), 22, 42)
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

local function addDistinctBox(list, alg, role, badgeCol, zIdx)
	local g = sqGeo(alg); if not g then return end
	local pad = (role == "dest" or role == "check") and 1 or 3
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(g.w - pad * 2, g.h - pad * 2)
	f.Position = UDim2.fromOffset(g.sx + pad, g.sy + pad)
	f.BackgroundColor3 = badgeCol; f.BorderSizePixel = 0; f.ZIndex = zIdx; f.Parent = Overlay.gui
	Instance.new("UICorner", f).CornerRadius = (role == "check") and UDim.new(1, 0) or UDim.new(0, 5)
	f.BackgroundTransparency = (role == "dest") and 0.74 or 0.86
	local st = Instance.new("UIStroke", f)
	st.Color = (role == "check") and Color3.fromRGB(255, 68, 78) or badgeCol
	st.Thickness = (role == "check") and 2.6 or 1.6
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
	for idx, alg in ipairs(squares) do
		local e = addDistinctBox(Overlay.highlights, alg, (idx == 2) and "dest" or "origin", badge.color, 10)
		if e then e.tag = slotTag end
	end
end

function Overlay.updateFatalGaps(gaps)
	clearList(Overlay.gaps)
	if not CFG.SHOW_FATAL_GAPS or not gaps then return end
	for i = 1, math.min(#gaps, 3) do
		local gp = gaps[i]
		local col = (gp.tag == "danger") and Color3.fromRGB(255, 88, 96) or Color3.fromRGB(72, 214, 224)
		addDistinctBox(Overlay.gaps, gp.alg, "gap", col, 7)
	end
end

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
		local lbl = Instance.new("TextLabel", c)
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.TextYAlignment = Enum.TextYAlignment.Center
		lbl.ZIndex = 26
		st = { circle = c, ring = ring, pad = pad, label = lbl }
		Overlay.badges[slotKey] = st
	end
	st.alg, st.badge = alg, badge
	local sym = M.getBadgeSymbol(badge)
	local len = utf8.len(sym) or #sym
	local pH = (len <= 1) and 0.06 or ((len == 2) and 0.04 or 0.02)
	local pV = (len <= 1) and 0.05 or 0.09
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

function Overlay.updateRings(pos, scan)
	clearList(Overlay.rings)
	if not pos then return end
	if CFG.SHOW_CHECK_RING and BU.inCheck(pos) and pos.kingSq then
		local ksq = pos.kingSq[pos.side]
		if ksq then addDistinctBox(Overlay.rings, BU.sqToAlg(ksq), "check", Color3.fromRGB(255, 64, 72), 13) end
	end
	if CFG.SHOW_HANGING_RING and scan then
		for i = 1, math.min(#scan.hangW, 2) do
			addDistinctBox(Overlay.rings, scan.hangW[i].alg, "reason", Color3.fromRGB(255, 182, 58), 12)
		end
		for i = 1, math.min(#scan.hangB, 2) do
			addDistinctBox(Overlay.rings, scan.hangB[i].alg, "reason", Color3.fromRGB(255, 182, 58), 12)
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
-- UI UTAMA (PASTI MUNCUL, DisplayOrder = 999)
-- ============================================================================
local uiGui = Instance.new("ScreenGui")
uiGui.Name = "RoChessV28UI"
uiGui.ResetOnSpawn = false
uiGui.IgnoreGuiInset = true
uiGui.DisplayOrder = 999
uiGui.Enabled = true
uiGui.Parent = UI_PARENT
M.UIGui = uiGui

local T = CFG.THEME
local main = Instance.new("Frame", uiGui)
main.Size = UDim2.fromOffset(320, 254)
main.Position = UDim2.new(0.02, 0, 0.22, 0)
main.BackgroundColor3 = T.BG
main.BorderSizePixel = 0
main.Visible = true
main.Active = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 11)
local mainStroke = Instance.new("UIStroke", main); mainStroke.Color = T.BORDER; mainStroke.Thickness = 1.2; mainStroke.Transparency = 0.15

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

local lblTitle = mkLbl(hdr, UDim2.new(1, -60, 1, 0), UDim2.fromOffset(10, 0), "APEX v28 • STANDBY", T.ACCENT, true, 10)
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
	tabBtns[name] = mkBtn(tabBar, UDim2.new(0.25, -3, 1, -4), UDim2.new((i - 1) * 0.25, 2, 0, 2), name, T.HEADER, T.MUTED)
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
local lblCont   = mkLbl(pEng, UDim2.new(1, -100, 0, 24), UDim2.fromOffset(96, 96), "Contempt: 65", T.MUTED, false, 9)
local lblEngInfo = mkLbl(pEng, UDim2.new(1, -4, 0, 36), UDim2.fromOffset(4, 128), "Native RoChess API • Anti-Draw\nF6: Toggle Auto • F7: Jalan Paksa", T.MUTED, false, 9)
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
mkLbl(pVis, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 158), "RightShift: UI • End: Unload", T.MUTED, false, 8)

-- === TAB: STATS ===
local pStat = tabPages.STATS
local lblStat1 = mkLbl(pStat, UDim2.new(1, -4, 0, 20), UDim2.fromOffset(4, 6),  "Akurasi Lawan: 100% | Est. Elo: -", T.TEXT, true, 10)
local lblStat2 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 28), "Auto Moves: 0 • Games: 0 • Avg CPL: 0", T.ACCENT, true, 10)
local lblStat3 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 50), "!! 0 | ★ 0 | ?! 0 | ? 0 | ?? 0", T.MUTED, false, 9)
local lblStat4 = mkLbl(pStat, UDim2.new(1, -4, 0, 18), UDim2.fromOffset(4, 72), "Engine: APEX-NATIVE • D18", T.TEAL, false, 9)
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
	bQuickA.Text = CFG.AUTOPLAY and "Auto: ON" or "Auto: OFF"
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
	bClock.Text = "Clock Guard: " .. (CFG.CLOCK_AWARE and "ON" or "OFF")
	bStrict.Text = "Strict: " .. (CFG.STRICT_COMPETITIVE and "ON" or "OFF")
	lblDepth.Text = "D" .. CFG.STOCKFISH_DEPTH
	lblCont.Text = "Contempt: " .. CFG.CONTEMPT
	bBdg.Text = "Badges: " .. (CFG.SHOW_BADGES and "ON" or "OFF")
	bArrow.Text = "Native Arrow: " .. (CFG.NATIVE_ARROW and "ON" or "OFF")
	bSq.Text = "Highlights: " .. (CFG.SHOW_SQUARE_HIGHLIGHTS and "ON" or "OFF")
	bGap.Text = "Fatal Gaps: " .. (CFG.SHOW_FATAL_GAPS and "ON" or "OFF")
	bSym.Text = "Symbol: " .. CFG.SYMBOL_MODE
	bSfx.Text = "Sound: " .. (CFG.SOUND_ENABLED and "ON" or "OFF")
	applyTheme()
end
syncVisuals()

-- ============================================================================
-- STATE & MAIN LOOP
-- ============================================================================
local conns, alive = {}, true
local St = {
	sess = nil, fen = nil, autoFen = nil, locked = nil, prevBs = nil, prevCp = nil, prevMate = false,
	prevSug = nil, lastPly = -1, myPlyMarked = -1, myBadge = nil, lastBest = nil, lastBs = nil,
	lastDepth = CFG.STOCKFISH_DEPTH, mateSfx = false, overSfx = false,
	cache = {}, seenFens = {}, accOpp = {}, cplOpp = {},
	autoMoves = 0, games = 0, qual = { br = 0, best = 0, inacc = 0, mist = 0, blun = 0 },
	gen = 0, mini = false, lastBeat = os.clock(),
}
M.State = St

local function resetMatch()
	St.fen, St.autoFen, St.locked, St.prevBs, St.prevCp, St.prevMate = nil, nil, nil, nil, nil, false
	St.prevSug, St.lastPly, St.myPlyMarked, St.myBadge, St.lastBest, St.lastBs = nil, -1, -1, nil, nil, nil
	St.mateSfx, St.overSfx = false, false
	table.clear(St.accOpp); table.clear(St.cplOpp); table.clear(St.seenFens)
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
	if scan and scan.phase == "ENDGAME" then return math.max(d, CFG.ENDGAME_DEPTH) end
	return d
end

local function tryAutoPlay(sess, uci)
	local appRef = M.App or App
	local engRef = M.Engine or Engine
	if not sess or sess.over or not sess.engine or appRef.session ~= sess then return false end
	if type(uci) ~= "string" or #uci < 4 then return false end
	if type(appRef.onBoardMove) ~= "function" or not engRef or type(engRef.algToIndex64) ~= "function" then return false end
	local f = engRef.algToIndex64(uci:sub(1, 2))
	local t = engRef.algToIndex64(uci:sub(3, 4))
	local p = (#uci >= 5) and (PROMO_CODE[uci:sub(5, 5):lower()] or 0) or 0
	if f == nil or t == nil then return false end
	local ok, res = pcall(appRef.onBoardMove, f, t, p, false)
	if ok and res == true then St.autoMoves += 1; return true end
	return false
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

-- Drag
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
conns[#conns + 1] = bAD.Activated:Connect(function() CFG.ANTI_DRAW = not CFG.ANTI_DRAW; St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bQuickA.Activated:Connect(toggleAutoplay)
conns[#conns + 1] = bAutoMain.Activated:Connect(toggleAutoplay)
conns[#conns + 1] = bForce.Activated:Connect(function() if St.lastBest and M.App.session then tryAutoPlay(M.App.session, St.lastBest) end end)
conns[#conns + 1] = bScan.Activated:Connect(function() if St.fen then St.cache[St.fen] = nil end; St.fen, St.locked, St.autoFen = nil, nil, nil end)
conns[#conns + 1] = bProfile.Activated:Connect(function()
	local idx = table.find(M.AUTO_PROFILES, CFG.AUTOPLAY_PROFILE) or 1
	CFG.AUTOPLAY_PROFILE = M.AUTO_PROFILES[(idx % #M.AUTO_PROFILES) + 1]
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bDynDepth.Activated:Connect(function() CFG.DYNAMIC_DEPTH = not CFG.DYNAMIC_DEPTH; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bClock.Activated:Connect(function() CFG.CLOCK_AWARE = not CFG.CLOCK_AWARE; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bStrict.Activated:Connect(function() CFG.STRICT_COMPETITIVE = not CFG.STRICT_COMPETITIVE; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bDm.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.max(8, CFG.STOCKFISH_DEPTH - 1); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bDp.Activated:Connect(function() CFG.STOCKFISH_DEPTH = math.min(28, CFG.STOCKFISH_DEPTH + 1); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bCm.Activated:Connect(function() CFG.CONTEMPT = math.max(0, CFG.CONTEMPT - 15); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bCp.Activated:Connect(function() CFG.CONTEMPT = math.min(150, CFG.CONTEMPT + 15); St.fen, St.locked = nil, nil; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bTheme.Activated:Connect(function()
	local idx = table.find(M.THEME_ORDER, CFG.THEME_NAME) or 1
	M.setTheme(M.THEME_ORDER[(idx % #M.THEME_ORDER) + 1]); syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bBdg.Activated:Connect(function() CFG.SHOW_BADGES = not CFG.SHOW_BADGES; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bArrow.Activated:Connect(function()
	CFG.NATIVE_ARROW = not CFG.NATIVE_ARROW
	if not CFG.NATIVE_ARROW then clearNativeArrow() elseif St.lastBest then setNativeArrow(St.lastBest) end
	syncVisuals(); M.saveSettings()
end)
conns[#conns + 1] = bSq.Activated:Connect(function() CFG.SHOW_SQUARE_HIGHLIGHTS = not CFG.SHOW_SQUARE_HIGHLIGHTS; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bGap.Activated:Connect(function() CFG.SHOW_FATAL_GAPS = not CFG.SHOW_FATAL_GAPS; syncVisuals(); M.saveSettings() end)
conns[#conns + 1] = bSym.Activated:Connect(function() CFG.SYMBOL_MODE = (CFG.SYMBOL_MODE == "UNICODE") and "CLASSIC" or "UNICODE"; syncVisuals(); M.saveSettings() end)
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
	elseif inp.KeyCode == CFG.FORCE_MOVE_KEY and St.lastBest and M.App.session then tryAutoPlay(M.App.session, St.lastBest) end
end)

conns[#conns + 1] = S.RunService.RenderStepped:Connect(function()
	if alive then Overlay.syncPositions() end
end)

task.spawn(function()
	while alive do
		St.lastBeat = os.clock()
		local ok, err = pcall(function()
			local sess = (M.App and M.App.session) or App.session
			if sess ~= St.sess then
				if sess and sess.engine then St.games += 1 end
				St.sess = sess; resetMatch(); Overlay.clearAll()
			end
			if not sess or not sess.engine then
				Overlay.clearAll()
				lblTitle.Text = "APEX v28 • STANDBY"
				lblTitle.TextColor3 = T.MUTED
				return
			end
			if sess.over then
				if not St.overSfx then St.overSfx = true; playSfx("over"); Overlay.clearAll() end
				lblTitle.Text = "APEX v28 • GAME OVER"; lblTitle.TextColor3 = T.AMBER
				return
			end

			local fen = Ad.getFen(sess); if not fen then return end
			local bs = BU.parseFen(fen); if not bs then return end
			local mySide = (M.Engine and sess.myColor == M.Engine.BLACK) and -1 or 1
			local scan = M.scanBoard(bs)
			local targetDepth = resolveTargetDepth(sess, scan)
			local gaps = M.scanFatalGaps(bs, mySide)
			Overlay.updateRings(bs, scan); Overlay.updateFatalGaps(gaps)

			local curCp = St.prevCp or 0
			local winPct = M.Analytics.toWin(curCp, St.prevMate, mySide)
			setEvalBar(curCp, St.prevMate)
			lblEval.Text = string.format("Eval: %+.1f • Win: %.0f%% • Mat: %+d • %s", curCp, (mySide == 1 and winPct or 100 - winPct), scan.diff, scan.phase)
			lblStat1.Text = string.format("Akurasi Lawan: %.0f%% | Est. Elo: %s", avg(St.accOpp, 100), (#St.cplOpp > 0) and ("~" .. M.Analytics.elo(avg(St.accOpp, 85), avg(St.cplOpp, 35))) or "-")
			lblStat2.Text = string.format("Auto Moves: %d • Games: %d • Avg CPL: %.0f", St.autoMoves, St.games, avg(St.cplOpp, 0))
			lblStat4.Text = string.format("Engine: %s • D%d", tostring(M.ApiHealth.lastSource), St.lastDepth)

			if not Ad.isMyTurn(sess) then
				St.fen, St.locked, St.autoFen = nil, nil, nil
				clearNativeArrow()
				lblStatus.Text = "Giliran lawan..."
				return
			end
			if fen == St.locked or fen == St.fen then return end

			St.fen = fen; St.gen += 1; local g = St.gen
			lblStatus.Text = "Analisis D" .. targetDepth .. "..."
			local res = St.cache[fen] or M.analyzePosition(fen, targetDepth, bs, St.seenFens)
			if not alive or g ~= St.gen or not res then return end

			local trapInfo = CFG.AUTO_TRAP_SCAN and M.MiniEngine.scanTrap(bs, res.best) or nil
			local threat = M.MiniEngine.predictThreat(bs, res.best)
			local badge, myM = M.classifyHint(bs, res.best, res.cp, res.isMate, nil, trapInfo, res.drawAvoided)

			St.cache[fen], St.locked, St.myBadge, St.lastBest, St.lastBs = res, fen, badge, res.best, bs
			St.prevCp, St.prevMate, St.lastDepth = res.cp, res.isMate, res.depth or targetDepth

			lblBest.Text = "Kamu: " .. res.best .. " [" .. badge.label .. "]"
			lblBest.TextColor3 = badge.color
			lblBestD.Text = (trapInfo and trapInfo.note) or badge.desc
			lblThreat.Text = threat and ("Prediksi: " .. threat.pretty) or "Prediksi: -"
			lblStatus.Text = (res.source or "APEX-NATIVE") .. " • D" .. St.lastDepth

			if CFG.HINTS_ENABLED then
				Overlay.placeBadge("slot1", res.best, badge, mySide == 1)
				Overlay.showSquareHighlights(myM.squares, badge, "me")
				setNativeArrow(res.best)
			end
			if CFG.AUTOPLAY and St.autoFen ~= fen then
				St.autoFen = fen
				local targetMove, targetFen = res.best, fen
				task.delay(CFG.AUTOPLAY_PROFILE == "INSTANT" and 0.08 or 0.28, function()
					if alive and CFG.AUTOPLAY and Ad.getFen(sess) == targetFen and Ad.isMyTurn(sess) then
						tryAutoPlay(sess, targetMove)
					end
				end)
			end
		end)
		if not ok then warn("[RoChess v28.0 Loop Error]", err) end
		task.wait(CFG.LOOP_INTERVAL)
	end
end)

print("[RoChess v28.0] 04_overlay_ui_main aktif — UI tampil di DisplayOrder 999")
return M
