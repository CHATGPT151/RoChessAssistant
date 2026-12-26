-- 01_config_badges.lua (v24.0 APEX-COMPETITIVE: Pure Move-Feedback Badges, Dynamic Engine Config, Themes, Direct Hook)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = env.RoChessMod or {}
env.RoChessMod = M

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

M.Services = {
	Players = Players,
	HttpService = HttpService,
	RunService = RunService,
	UserInputService = UserInputService,
	SoundService = SoundService,
	TweenService = TweenService,
}
M.PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local SETTINGS_FILE = "RoChess_v24_Competitive_Settings.json"

M.THEMES = {
	VIOLET = {
		BG = Color3.fromRGB(15, 14, 22),
		HEADER = Color3.fromRGB(23, 21, 34),
		CARD = Color3.fromRGB(32, 29, 46),
		CARD_ALT = Color3.fromRGB(46, 42, 66),
		BORDER = Color3.fromRGB(98, 78, 152),
		TEXT = Color3.fromRGB(244, 242, 252),
		MUTED = Color3.fromRGB(158, 152, 182),
		ACCENT = Color3.fromRGB(168, 118, 255),
		ACCENT_DARK = Color3.fromRGB(20, 14, 34),
		TEAL = Color3.fromRGB(66, 206, 198),
		AMBER = Color3.fromRGB(248, 192, 76),
		DANGER = Color3.fromRGB(248, 92, 102),
		SPECTATE = Color3.fromRGB(92, 168, 252),
		AUTO_ON = Color3.fromRGB(244, 156, 56),
		ARROW = Color3.fromRGB(178, 128, 255),
	},
	OBSIDIAN = {
		BG = Color3.fromRGB(14, 15, 18),
		HEADER = Color3.fromRGB(22, 23, 28),
		CARD = Color3.fromRGB(30, 32, 38),
		CARD_ALT = Color3.fromRGB(42, 44, 52),
		BORDER = Color3.fromRGB(72, 76, 90),
		TEXT = Color3.fromRGB(242, 244, 248),
		MUTED = Color3.fromRGB(148, 154, 168),
		ACCENT = Color3.fromRGB(122, 214, 96),
		ACCENT_DARK = Color3.fromRGB(16, 26, 14),
		TEAL = Color3.fromRGB(48, 196, 186),
		AMBER = Color3.fromRGB(248, 186, 62),
		DANGER = Color3.fromRGB(248, 92, 92),
		SPECTATE = Color3.fromRGB(72, 158, 242),
		AUTO_ON = Color3.fromRGB(238, 148, 46),
		ARROW = Color3.fromRGB(152, 224, 106),
	},
	EMERALD = {
		BG = Color3.fromRGB(12, 18, 16),
		HEADER = Color3.fromRGB(18, 28, 24),
		CARD = Color3.fromRGB(26, 38, 33),
		CARD_ALT = Color3.fromRGB(36, 54, 46),
		BORDER = Color3.fromRGB(64, 118, 96),
		TEXT = Color3.fromRGB(238, 248, 244),
		MUTED = Color3.fromRGB(142, 172, 160),
		ACCENT = Color3.fromRGB(72, 224, 162),
		ACCENT_DARK = Color3.fromRGB(10, 28, 20),
		TEAL = Color3.fromRGB(78, 212, 224),
		AMBER = Color3.fromRGB(246, 194, 82),
		DANGER = Color3.fromRGB(246, 98, 98),
		SPECTATE = Color3.fromRGB(82, 172, 238),
		AUTO_ON = Color3.fromRGB(242, 162, 58),
		ARROW = Color3.fromRGB(82, 228, 168),
	},
	MONO = {
		BG = Color3.fromRGB(12, 12, 13),
		HEADER = Color3.fromRGB(20, 20, 22),
		CARD = Color3.fromRGB(28, 28, 31),
		CARD_ALT = Color3.fromRGB(44, 44, 48),
		BORDER = Color3.fromRGB(86, 86, 92),
		TEXT = Color3.fromRGB(246, 246, 248),
		MUTED = Color3.fromRGB(154, 154, 162),
		ACCENT = Color3.fromRGB(236, 236, 240),
		ACCENT_DARK = Color3.fromRGB(16, 16, 18),
		TEAL = Color3.fromRGB(196, 196, 204),
		AMBER = Color3.fromRGB(232, 196, 122),
		DANGER = Color3.fromRGB(242, 98, 98),
		SPECTATE = Color3.fromRGB(172, 188, 216),
		AUTO_ON = Color3.fromRGB(242, 164, 72),
		ARROW = Color3.fromRGB(238, 238, 244),
	},
}

M.THEME_ORDER = { "VIOLET", "OBSIDIAN", "EMERALD", "MONO" }
M.AUTO_PROFILES = { "INSTANT", "SMART", "HUMAN" }

M.CFG = {
	VERSION = "v24.0 COMP",
	THEME_NAME = "OBSIDIAN",
	THEME = M.THEMES.OBSIDIAN,

	-- Assist & Visuals
	HINTS_ENABLED = true,
	NATIVE_ARROW = true,
	SHOW_BADGES = true,
	SHOW_SQUARE_HIGHLIGHTS = true,
	SHOW_CHECK_RING = true,
	SHOW_HANGING_RING = true,
	SHOW_FATAL_GAPS = true,
	AUTO_TRAP_SCAN = true,
	SYMBOL_MODE = "UNICODE", -- "UNICODE" | "CLASSIC"
	BADGE_SCALE = 0.38,      -- proporsi lingkaran badge terhadap ukuran petak

	-- Competitive Engine Strategy
	STRICT_COMPETITIVE = true,
	DYNAMIC_DEPTH = true,
	ANTI_DRAW = true,
	CONTEMPT = 75,
	MULTI_PV = 3,
	USE_LICHESS_FALLBACK = true,
	USE_LOCAL_ENGINE = true,
	STOCKFISH_DEPTH = 18,
	ENDGAME_DEPTH = 20,
	TIME_PRESSURE_DEPTH = 12,
	PANIC_DEPTH = 8,
	LOCAL_MAX_DEPTH = 6,
	LOCAL_MAX_NODES = 48000,
	LOCAL_TIME_BUDGET = 1.60,
	MAX_RETRIES = 3,
	LOOP_INTERVAL = 0.16,

	-- Autoplay (tanpa Auto Puzzle & Auto Rematch)
	AUTOPLAY = false,
	AUTOPLAY_PROFILE = "SMART", -- "INSTANT" | "SMART" | "HUMAN"
	AUTOPLAY_MIN = 0.45,
	AUTOPLAY_MAX = 1.65,
	CLOCK_AWARE = true,
	PRESSURE_SECONDS = 45,
	PANIC_SECONDS = 15,

	-- Audio
	SOUND_ENABLED = true,
	SOUND_VOLUME = 0.45,
	SFX_CHECKMATE = "rbxassetid://80354357990833",
	SFX_GAME_OVER = "rbxassetid://123441201300096",

	-- Hotkeys
	AUTOPLAY_KEY = Enum.KeyCode.F6,
	FORCE_MOVE_KEY = Enum.KeyCode.F7,
	TOGGLE_UI_KEY = Enum.KeyCode.RightShift,
	UNLOAD_KEY = Enum.KeyCode.End,
}

local function loadSettings()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	if not isfile(SETTINGS_FILE) then return end
	pcall(function()
		local data = HttpService:JSONDecode(readfile(SETTINGS_FILE))
		if type(data) ~= "table" then return end
		for k, v in pairs(data) do
			if k ~= "THEME" and M.CFG[k] ~= nil and type(M.CFG[k]) == type(v) then
				M.CFG[k] = v
			end
		end
		if M.THEMES[M.CFG.THEME_NAME] then
			M.CFG.THEME = M.THEMES[M.CFG.THEME_NAME]
		end
	end)
end

M.setTheme = function(name)
	if M.THEMES[name] then
		M.CFG.THEME_NAME = name
		M.CFG.THEME = M.THEMES[name]
		return true
	end
	return false
end

M.saveSettings = function()
	if type(writefile) ~= "function" then return end
	pcall(function()
		writefile(SETTINGS_FILE, HttpService:JSONEncode({
			THEME_NAME = M.CFG.THEME_NAME,
			HINTS_ENABLED = M.CFG.HINTS_ENABLED,
			NATIVE_ARROW = M.CFG.NATIVE_ARROW,
			SHOW_BADGES = M.CFG.SHOW_BADGES,
			SHOW_SQUARE_HIGHLIGHTS = M.CFG.SHOW_SQUARE_HIGHLIGHTS,
			SHOW_CHECK_RING = M.CFG.SHOW_CHECK_RING,
			SHOW_HANGING_RING = M.CFG.SHOW_HANGING_RING,
			SHOW_FATAL_GAPS = M.CFG.SHOW_FATAL_GAPS,
			DYNAMIC_DEPTH = M.CFG.DYNAMIC_DEPTH,
			STRICT_COMPETITIVE = M.CFG.STRICT_COMPETITIVE,
			ANTI_DRAW = M.CFG.ANTI_DRAW,
			CONTEMPT = M.CFG.CONTEMPT,
			AUTOPLAY = M.CFG.AUTOPLAY,
			AUTOPLAY_PROFILE = M.CFG.AUTOPLAY_PROFILE,
			CLOCK_AWARE = M.CFG.CLOCK_AWARE,
			STOCKFISH_DEPTH = M.CFG.STOCKFISH_DEPTH,
			ENDGAME_DEPTH = M.CFG.ENDGAME_DEPTH,
			SYMBOL_MODE = M.CFG.SYMBOL_MODE,
			SOUND_ENABLED = M.CFG.SOUND_ENABLED,
		}))
	end)
end
loadSettings()

-- Focused Pure Move-Feedback & Competitive Evaluation Badges
M.BADGES = {
	-- Tier Elite & Kemenangan
	BRILLIANT    = { label="BRILLIANT",    sym="!!",  alt="!!",  color=Color3.fromRGB(27, 178, 172),  desc="Pengorbanan akurat & terbaik." },
	ONLY_MOVE    = { label="ONLY MOVE",    sym="□",   alt="[]",  color=Color3.fromRGB(72, 168, 224),  desc="Satu-satunya langkah penyelamat." },
	CRITICAL     = { label="CRITICAL",     sym="◆",   alt="CR",  color=Color3.fromRGB(168, 108, 238), desc="Langkah penentu arah laga." },
	GREAT        = { label="GREAT",        sym="!",   alt="!",   color=Color3.fromRGB(88, 146, 192),  desc="Langkah sangat kuat & tajam." },
	BEST         = { label="BEST",         sym="★",   alt="*",   color=Color3.fromRGB(118, 204, 86),  desc="Pilihan nomor satu mesin." },
	EXCELLENT    = { label="EXCELLENT",    sym="✓",   alt="OK",  color=Color3.fromRGB(148, 192, 76),  desc="Akurasi tinggi, hampir optimal." },
	GOOD         = { label="GOOD",         sym="•",   alt=".",   color=Color3.fromRGB(130, 148, 122), desc="Solid dan aman." },
	BOOK         = { label="BOOK",         sym="B",   alt="BK",  color=Color3.fromRGB(172, 138, 102), desc="Teori pembukaan kuat." },

	-- Tier Dinamis Kompetitif
	ANTI_DRAW    = { label="ANTI-DRAW",    sym="↗",   alt="AD",  color=Color3.fromRGB(56, 204, 152),  desc="Menjaga tensi menang, tolak seri." },
	SAVING_MOVE  = { label="SAVING",       sym="⊕",   alt="SV",  color=Color3.fromRGB(64, 196, 196),  desc="Menyelamatkan posisi kritis." },
	SHARP        = { label="SHARP",        sym="⚔",   alt="SH",  color=Color3.fromRGB(232, 102, 52),  desc="Posisi sangat tajam & berisiko." },
	COUNTERPLAY  = { label="COUNTER",      sym="⇄",   alt="CP",  color=Color3.fromRGB(92, 186, 224),  desc="Menciptakan serangan balik aktif." },
	FORTRESS     = { label="FORTRESS",     sym="⛨",   alt="FT",  color=Color3.fromRGB(112, 148, 196), desc="Benteng pertahanan kokoh." },
	COMPENSATION = { label="COMP",         sym="∞",   alt="CM",  color=Color3.fromRGB(152, 126, 212), desc="Kompensasi penuh atas materi." },
	INITIATIVE   = { label="INITIATIVE",   sym="↑",   alt="IN",  color=Color3.fromRGB(118, 192, 92),  desc="Tekanan serangan terus naik." },

	-- Tier Penilaian Posisi
	EQUAL        = { label="EQUAL",        sym="=",   alt="=",   color=Color3.fromRGB(142, 148, 158), desc="Posisi seimbang." },
	SLIGHT_ADV   = { label="SLIGHT ADV",   sym="⩲",   alt="+=",  color=Color3.fromRGB(142, 198, 92),  desc="Keunggulan tipis." },
	CLEAR_ADV    = { label="ADVANTAGE",    sym="±",   alt="+/-", color=Color3.fromRGB(96, 204, 104),  desc="Keunggulan jelas." },
	WINNING      = { label="WINNING",      sym="+-",  alt="+-",  color=Color3.fromRGB(62, 212, 118),  desc="Posisi menang mutlak." },
	MATE_NET     = { label="MATE NET",     sym="M+",  alt="M+",  color=Color3.fromRGB(222, 62, 96),   desc="Skakmat paksa terdeteksi." },
	CHECKMATE    = { label="CHECKMATE",    sym="#",   alt="#",   color=Color3.fromRGB(234, 184, 38),  desc="Skakmat! Laga selesai.", darkText=true },

	-- Tier Kesalahan & Evaluasi Negatif
	DUBIOUS      = { label="DUBIOUS",      sym="?!",  alt="?!",  color=Color3.fromRGB(244, 196, 92),  desc="Meragukan, kehilangan presisi.", darkText=true },
	INACCURACY   = { label="INACCURACY",   sym="?!",  alt="?!",  color=Color3.fromRGB(244, 196, 92),  desc="Kurang akurat.", darkText=true },
	MISTAKE      = { label="MISTAKE",      sym="?",   alt="?",   color=Color3.fromRGB(232, 144, 42),  desc="Kesalahan cukup berat." },
	MISS         = { label="MISS",         sym="✕",   alt="X",   color=Color3.fromRGB(242, 108, 102), desc="Peluang besar terlewat." },
	MISSED_WIN   = { label="MISSED WIN",   sym="⊘",   alt="MW",  color=Color3.fromRGB(218, 68, 68),   desc="Kemenangan / mat lepas!" },
	BLUNDER      = { label="BLUNDER",      sym="??",  alt="??",  color=Color3.fromRGB(206, 48, 48),   desc="Blunder berat!" },
	MEGA_BLUNDER = { label="CRITICAL ERR", sym="???", alt="???", color=Color3.fromRGB(148, 18, 28),   desc="Kesalahan penghancur posisi." },

	-- Alias kompatibilitas untuk 03_analyzer_net.lua (tetap memakai badge evaluasi)
	POISONED     = { label="BRILLIANT",    sym="!!",  alt="!!",  color=Color3.fromRGB(27, 178, 172),  desc="Umpan presisi mematikan." },
	EXCHANGE_SAC = { label="COMP",         sym="∞",   alt="CM",  color=Color3.fromRGB(152, 126, 212), desc="Korban kualitas terukur." },
	GREEK_GIFT   = { label="SHARP",        sym="⚔",   alt="SH",  color=Color3.fromRGB(232, 102, 52),  desc="Serangan tajam ke sayap raja." },
	OPENING_TRAP = { label="CRITICAL",     sym="◆",   alt="CR",  color=Color3.fromRGB(168, 108, 238), desc="Jebakan pembukaan tajam." },
	GAMBIT       = { label="SHARP",        sym="⚔",   alt="SH",  color=Color3.fromRGB(232, 102, 52),  desc="Permainan dinamis agresif." },
	CHECK        = { label="CHECK",        sym="+",   alt="+",   color=Color3.fromRGB(224, 92, 52),   desc="Memberikan tekanan skak." },
	DOUBLE_CHECK = { label="CRITICAL",     sym="++",  alt="++",  color=Color3.fromRGB(232, 56, 56),   desc="Skak ganda mematikan." },
	DISCOVERED   = { label="SHARP",        sym="!",   alt="!",   color=Color3.fromRGB(192, 86, 224),  desc="Serangan terungkap kuat." },
	SMOTHERED    = { label="CHECKMATE",    sym="#",   alt="#",   color=Color3.fromRGB(234, 184, 38),  desc="Skakmat paksa.", darkText=true },
	BACK_RANK    = { label="CHECKMATE",    sym="#",   alt="#",   color=Color3.fromRGB(224, 64, 64),   desc="Skakmat baris belakang." },
	FORK         = { label="GREAT",        sym="!",   alt="!",   color=Color3.fromRGB(88, 146, 192),  desc="Langkah taktis unggul." },
	PIN          = { label="INITIATIVE",   sym="↑",   alt="IN",  color=Color3.fromRGB(118, 192, 92),  desc="Tekanan posisi meningkat." },
	SKEWER       = { label="GREAT",        sym="!",   alt="!",   color=Color3.fromRGB(88, 146, 192),  desc="Memenangkan keunggulan." },
	TRAP         = { label="CRITICAL",     sym="◆",   alt="CR",  color=Color3.fromRGB(168, 108, 238), desc="Menjebak posisi lawan." },
	PROMOTION    = { label="WINNING",      sym="+-",  alt="+-",  color=Color3.fromRGB(62, 212, 118),  desc="Keunggulan materi mutlak." },
	UNDERPROMO   = { label="ONLY MOVE",    sym="□",   alt="[]",  color=Color3.fromRGB(72, 168, 224),  desc="Pilihan presisi langka." },
	CASTLING     = { label="GOOD",         sym="•",   alt=".",   color=Color3.fromRGB(130, 148, 122), desc="Posisi raja lebih solid." },
	EN_PASSANT   = { label="SHARP",        sym="!",   alt="!",   color=Color3.fromRGB(72, 194, 178),  desc="Tangkapan tajam." },
	ROOK_7TH     = { label="INITIATIVE",   sym="↑",   alt="IN",  color=Color3.fromRGB(118, 192, 92),  desc="Tekanan aktif sangat kuat." },
}

M.getBadgeSymbol = function(badge)
	if not badge then return "?" end
	return (M.CFG.SYMBOL_MODE == "CLASSIC") and (badge.alt or badge.sym) or (badge.sym or badge.alt)
end

M.Engine = M.Engine or { WHITE = 1, BLACK = 2 }
M.App = M.App or {}

local function tryHookGame()
	if M.App and M.App.session and type(M.App.onBoardMove) == "function" then
		return true
	end
	local RS = game:GetService("ReplicatedStorage")
	local cc = RS:FindFirstChild("ChessClient")
	local ch = RS:FindFirstChild("Chess")
	if cc and ch then
		local okEng, eng = pcall(function() return require(ch:WaitForChild("Engine")) end)
		local okApp, app = pcall(function() return require(cc:WaitForChild("App")) end)
		if okEng and type(eng) == "table" then M.Engine = eng end
		if okApp and type(app) == "table" then M.App = app end
		if M.App and type(M.App.onBoardMove) == "function" then
			return true
		end
	end
	if type(getgc) ~= "function" then return false end
	pcall(function()
		for _, obj in ipairs(getgc(true)) do
			if type(obj) == "table" then
				if rawget(obj, "session") and rawget(obj, "board") then M.App = obj end
				if rawget(obj, "WHITE") ~= nil and rawget(obj, "BLACK") ~= nil and rawget(obj, "parseFen") ~= nil then M.Engine = obj end
			end
		end
	end)
	return M.App.session ~= nil
end

M.tryHookGame = tryHookGame
tryHookGame()
return M
