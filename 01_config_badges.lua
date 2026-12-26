-- 01_config_badges.lua (v22.0 APEX-AUTO: Services, Config, Autoplay, Theme, Badges, Direct Hook)
local env = (type(getgenv) == "function" and getgenv()) or _G
local M = env.RoChessMod or {}
env.RoChessMod = M

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

M.Services = {
	Players = Players,
	HttpService = HttpService,
	RunService = RunService,
	UserInputService = UserInputService,
	SoundService = SoundService,
}
M.PlayerGui = PlayerGui

local SETTINGS_FILE = "RoChess_v22_Apex_Settings.json"

M.CFG = {
	VERSION = "v22.0 APEX",
	HINTS_ENABLED = true,
	SHOW_BADGES = true,
	SHOW_SQUARE_HIGHLIGHTS = true,
	SHOW_CHECK_RING = true,
	SHOW_HANGING_RING = true,
	SHOW_FATAL_GAPS = true,
	AUTO_TRAP_SCAN = true,
	ANTI_DRAW = true,
	CONTEMPT = 55,
	AUTOPLAY = false,
	AUTOPLAY_DELAY = 0.35, -- jeda detik sebelum eksekusi otomatis
	AUTOPLAY_KEY = Enum.KeyCode.F6,
	USE_LICHESS_FALLBACK = true,
	USE_LOCAL_ENGINE = true,
	STOCKFISH_DEPTH = 15,
	LOCAL_MAX_DEPTH = 5,
	LOCAL_MAX_NODES = 28000,
	LOCAL_TIME_BUDGET = 1.25,
	MAX_RETRIES = 2,
	LOOP_INTERVAL = 0.22,
	SYMBOL_MODE = "UNICODE", -- "UNICODE" | "CLASSIC"
	SYMBOL_SCALE = 1.0,
	SOUND_ENABLED = true,
	SOUND_VOLUME = 0.55,
	SFX_CHECKMATE = "rbxassetid://80354357990833",
	SFX_GAME_OVER = "rbxassetid://123441201300096",
	TOGGLE_UI_KEY = Enum.KeyCode.RightShift,
	UNLOAD_KEY = Enum.KeyCode.End,
	THEME = {
		BG = Color3.fromRGB(16, 17, 22),
		HEADER = Color3.fromRGB(24, 26, 34),
		CARD = Color3.fromRGB(32, 34, 44),
		CARD_ALT = Color3.fromRGB(44, 46, 58),
		BORDER = Color3.fromRGB(76, 80, 102),
		TEXT = Color3.fromRGB(242, 244, 250),
		MUTED = Color3.fromRGB(156, 160, 176),
		ACCENT = Color3.fromRGB(118, 204, 86),
		ACCENT_DARK = Color3.fromRGB(18, 30, 14),
		TEAL = Color3.fromRGB(38, 186, 174),
		AMBER = Color3.fromRGB(248, 186, 62),
		PURPLE = Color3.fromRGB(152, 98, 232),
		DANGER = Color3.fromRGB(248, 92, 92),
		SPECTATE = Color3.fromRGB(64, 152, 238),
		AUTO_ON = Color3.fromRGB(232, 146, 42),
	},
}

local function loadSettings()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	if not isfile(SETTINGS_FILE) then return end
	pcall(function()
		local data = HttpService:JSONDecode(readfile(SETTINGS_FILE))
		if type(data) ~= "table" then return end
		for k, v in pairs(data) do
			if M.CFG[k] ~= nil and type(M.CFG[k]) == type(v) then
				M.CFG[k] = v
			end
		end
	end)
end

M.saveSettings = function()
	if type(writefile) ~= "function" then return end
	pcall(function()
		writefile(SETTINGS_FILE, HttpService:JSONEncode({
			HINTS_ENABLED = M.CFG.HINTS_ENABLED,
			SHOW_BADGES = M.CFG.SHOW_BADGES,
			SHOW_SQUARE_HIGHLIGHTS = M.CFG.SHOW_SQUARE_HIGHLIGHTS,
			SHOW_CHECK_RING = M.CFG.SHOW_CHECK_RING,
			SHOW_HANGING_RING = M.CFG.SHOW_HANGING_RING,
			SHOW_FATAL_GAPS = M.CFG.SHOW_FATAL_GAPS,
			ANTI_DRAW = M.CFG.ANTI_DRAW,
			CONTEMPT = M.CFG.CONTEMPT,
			AUTOPLAY = M.CFG.AUTOPLAY,
			AUTOPLAY_DELAY = M.CFG.AUTOPLAY_DELAY,
			STOCKFISH_DEPTH = M.CFG.STOCKFISH_DEPTH,
			SYMBOL_MODE = M.CFG.SYMBOL_MODE,
			SOUND_ENABLED = M.CFG.SOUND_ENABLED,
		}))
	end)
end
loadSettings()

M.BADGES = {
	BRILLIANT    = { label="BRILLIANT",    sym="!!",  alt="!!",  color=Color3.fromRGB(27, 178, 172),  desc="Pengorbanan brilian!" },
	POISONED     = { label="POISONED",     sym="☠",   alt="TR",  color=Color3.fromRGB(154, 42, 196),  desc="Umpan beracun mematikan!" },
	EXCHANGE_SAC = { label="EXCH SAC",     sym="!?",  alt="XS",  color=Color3.fromRGB(46, 162, 184),  desc="Korban kualitas strategis." },
	GREEK_GIFT   = { label="GREEK GIFT",   sym="⚔",   alt="GG",  color=Color3.fromRGB(232, 92, 42),   desc="Serangan klasik h7/h2!" },
	GREAT        = { label="GREAT",        sym="!",   alt="!",   color=Color3.fromRGB(88, 146, 192),  desc="Langkah sangat kuat." },
	BEST         = { label="BEST",         sym="★",   alt="*",   color=Color3.fromRGB(118, 204, 86),  desc="Langkah terbaik mesin." },
	ANTI_DRAW    = { label="ANTI-DRAW",    sym="↗",   alt="AD",  color=Color3.fromRGB(56, 204, 152),  desc="Hindari seri, jaga peluang menang!" },
	EXCELLENT    = { label="EXCELLENT",    sym="✓",   alt="OK",  color=Color3.fromRGB(148, 192, 76),  desc="Langkah sangat rapi." },
	GOOD         = { label="GOOD",         sym="•",   alt=".",   color=Color3.fromRGB(130, 148, 122), desc="Langkah cukup solid." },
	BOOK         = { label="BOOK",         sym="📖",  alt="BK",  color=Color3.fromRGB(172, 138, 102), desc="Teori pembukaan standar." },
	GAMBIT       = { label="GAMBIT",       sym="⚐",   alt="GB",  color=Color3.fromRGB(204, 132, 56),  desc="Pembukaan agresif." },
	OPENING_TRAP = { label="OPEN TRAP",    sym="⚑",   alt="OT",  color=Color3.fromRGB(206, 82, 142),  desc="Jebakan pembukaan!" },
	INACCURACY   = { label="INACCURACY",   sym="?!",  alt="?!",  color=Color3.fromRGB(244, 196, 92),  desc="Kurang akurat.", darkText=true },
	MISTAKE      = { label="MISTAKE",      sym="?",   alt="?",   color=Color3.fromRGB(232, 144, 42),  desc="Kesalahan cukup fatal." },
	MISS         = { label="MISS",         sym="✕",   alt="X",   color=Color3.fromRGB(242, 108, 102), desc="Peluang besar terlewat." },
	MISSED_WIN   = { label="MISSED WIN",   sym="⊘",   alt="MW",  color=Color3.fromRGB(218, 68, 68),   desc="Skakmat / menang lepas!" },
	BLUNDER      = { label="BLUNDER",      sym="??",  alt="??",  color=Color3.fromRGB(206, 48, 48),   desc="Blunder berat!" },
	MEGA_BLUNDER = { label="MEGA BLUNDER", sym="???", alt="MB",  color=Color3.fromRGB(148, 18, 28),   desc="Kesalahan penghancur game." },
	CHECK        = { label="CHECK",        sym="+",   alt="+",   color=Color3.fromRGB(224, 92, 52),   desc="Memberikan skak." },
	DOUBLE_CHECK = { label="DBL CHECK",    sym="++",  alt="++",  color=Color3.fromRGB(232, 56, 56),   desc="Skak ganda mematikan!" },
	DISCOVERED   = { label="DISCOVERED",   sym="⇄",   alt="DC",  color=Color3.fromRGB(192, 86, 224),  desc="Skak terungkap!" },
	CHECKMATE    = { label="CHECKMATE",    sym="#",   alt="#",   color=Color3.fromRGB(234, 184, 38),  desc="Skakmat! Game selesai.", darkText=true },
	MATE_NET     = { label="MATE NET",     sym="M",   alt="M+",  color=Color3.fromRGB(222, 62, 96),   desc="Jaring skakmat terdeteksi!" },
	SMOTHERED    = { label="SMOTHERED",    sym="♞#",  alt="SM",  color=Color3.fromRGB(242, 198, 48),  desc="Skakmat tercekik!", darkText=true },
	BACK_RANK    = { label="BACK RANK",    sym="♜#",  alt="BR",  color=Color3.fromRGB(224, 64, 64),   desc="Skakmat baris belakang!" },
	FORK         = { label="FORK",         sym="Ψ",   alt="FK",  color=Color3.fromRGB(172, 86, 232),  desc="Serangan bercabang!" },
	PIN          = { label="PIN",          sym="⟐",   alt="PN",  color=Color3.fromRGB(92, 132, 232),  desc="Bidak lawan terkunci." },
	SKEWER       = { label="SKEWER",       sym="⇒",   alt="SK",  color=Color3.fromRGB(82, 168, 236),  desc="Menusuk 2 bidak segaris." },
	TRAP         = { label="TRAP",         sym="⚠",   alt="TR",  color=Color3.fromRGB(224, 64, 158),  desc="Jebakan taktis!" },
	PROMOTION    = { label="PROMOTION",    sym="♛",   alt="PR",  color=Color3.fromRGB(238, 188, 52),  desc="Promosi ke Menteri!", darkText=true },
	UNDERPROMO   = { label="UNDERPROMO",   sym="♞",   alt="UP",  color=Color3.fromRGB(118, 162, 234), desc="Promosi taktis khusus." },
	CASTLING     = { label="CASTLING",     sym="O-O", alt="OO",  color=Color3.fromRGB(86, 184, 134),  desc="Amankan Raja dengan rokade." },
	EN_PASSANT   = { label="EN PASSANT",   sym="EP",  alt="EP",  color=Color3.fromRGB(72, 194, 178),  desc="Tangkapan en passant!" },
	ROOK_7TH     = { label="ROOK 7TH",     sym="R7",  alt="R7",  color=Color3.fromRGB(96, 162, 204),  desc="Benteng kuasai baris 7." },
	INITIATIVE   = { label="INITIATIVE",   sym="↑",   alt="IN",  color=Color3.fromRGB(118, 192, 92),  desc="Tekanan serangan meningkat." },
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

	-- Jalur utama: require langsung modul resmi RoChess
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

	-- Fallback: getgc jika struktur folder berubah
	if type(getgc) ~= "function" then return false end
	pcall(function()
		for _, obj in ipairs(getgc(true)) do
			if type(obj) == "table" then
				if rawget(obj, "session") and rawget(obj, "board") then
					M.App = obj
				end
				if rawget(obj, "WHITE") ~= nil and rawget(obj, "BLACK") ~= nil and rawget(obj, "parseFen") ~= nil then
					M.Engine = obj
				end
			end
		end
	end)
	return M.App.session ~= nil
end

M.tryHookGame = tryHookGame
tryHookGame()
return M
