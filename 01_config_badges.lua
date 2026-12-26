-- 01_config_badges.lua (v19.5 Sovereign: Services, Config, Theme, Badges, Auto-Hook)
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

local SETTINGS_FILE = "RoChess_v19_Settings.json"

M.CFG = {
	VERSION = "v19.5",
	HINTS_ENABLED = true,
	SHOW_BADGES = true,
	SHOW_SQUARE_HIGHLIGHTS = true,
	SHOW_CHECK_RING = true,
	SHOW_HANGING_RING = true,
	SHOW_FATAL_GAPS = true,
	AUTO_TRAP_SCAN = true,
	USE_LICHESS_FALLBACK = true,
	USE_LOCAL_ENGINE = true,
	STOCKFISH_DEPTH = 15,
	MAX_RETRIES = 2,
	LOOP_INTERVAL = 0.25,
	SYMBOL_MODE = "UNICODE", -- "UNICODE" | "CLASSIC"
	SYMBOL_SCALE = 1.0,
	SOUND_ENABLED = true,
	SOUND_VOLUME = 0.55,
	SFX_CHECKMATE = "rbxassetid://80354357990833",
	SFX_GAME_OVER = "rbxassetid://123441201300096",
	TOGGLE_UI_KEY = Enum.KeyCode.RightShift,
	UNLOAD_KEY = Enum.KeyCode.End,
	THEME = {
		BG = Color3.fromRGB(20, 20, 24),
		HEADER = Color3.fromRGB(28, 28, 34),
		CARD = Color3.fromRGB(36, 36, 44),
		CARD_ALT = Color3.fromRGB(48, 48, 58),
		BORDER = Color3.fromRGB(72, 72, 88),
		TEXT = Color3.fromRGB(240, 240, 245),
		MUTED = Color3.fromRGB(160, 162, 174),
		ACCENT = Color3.fromRGB(129, 182, 76),
		ACCENT_DARK = Color3.fromRGB(20, 32, 14),
		TEAL = Color3.fromRGB(38, 166, 154),
		AMBER = Color3.fromRGB(244, 180, 62),
		PURPLE = Color3.fromRGB(142, 96, 214),
		SPECTATE = Color3.fromRGB(64, 142, 224),
	},
}

local function loadSettings()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	if not isfile(SETTINGS_FILE) then return end
	pcall(function()
		local raw = readfile(SETTINGS_FILE)
		local data = HttpService:JSONDecode(raw)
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
		local dump = {
			HINTS_ENABLED = M.CFG.HINTS_ENABLED,
			SHOW_BADGES = M.CFG.SHOW_BADGES,
			SHOW_SQUARE_HIGHLIGHTS = M.CFG.SHOW_SQUARE_HIGHLIGHTS,
			SHOW_CHECK_RING = M.CFG.SHOW_CHECK_RING,
			SHOW_HANGING_RING = M.CFG.SHOW_HANGING_RING,
			SHOW_FATAL_GAPS = M.CFG.SHOW_FATAL_GAPS,
			STOCKFISH_DEPTH = M.CFG.STOCKFISH_DEPTH,
			SYMBOL_MODE = M.CFG.SYMBOL_MODE,
			SOUND_ENABLED = M.CFG.SOUND_ENABLED,
		}
		writefile(SETTINGS_FILE, HttpService:JSONEncode(dump))
	end)
end
loadSettings()

M.BADGES = {
	BRILLIANT    = { label="BRILLIANT",    sym="!!",  alt="!!",  color=Color3.fromRGB(27, 172, 166),  desc="Pengorbanan brilian!" },
	POISONED     = { label="POISONED",     sym="☠",   alt="TR",  color=Color3.fromRGB(148, 42, 186),  desc="Umpan beracun mematikan!" },
	EXCHANGE_SAC = { label="EXCH SAC",     sym="!?",  alt="XS",  color=Color3.fromRGB(46, 158, 176),  desc="Korban kualitas strategis." },
	GREEK_GIFT   = { label="GREEK GIFT",   sym="⚔",   alt="GG",  color=Color3.fromRGB(224, 92, 42),   desc="Serangan klasik h7/h2!" },
	GREAT        = { label="GREAT",        sym="!",   alt="!",   color=Color3.fromRGB(92, 139, 176),  desc="Langkah sangat kuat." },
	BEST         = { label="BEST",         sym="★",   alt="*",   color=Color3.fromRGB(129, 182, 76),  desc="Langkah terbaik mesin." },
	EXCELLENT    = { label="EXCELLENT",    sym="✓",   alt="OK",  color=Color3.fromRGB(150, 188, 75),  desc="Langkah sangat rapi." },
	GOOD         = { label="GOOD",         sym="•",   alt=".",   color=Color3.fromRGB(130, 148, 118), desc="Langkah cukup solid." },
	BOOK         = { label="BOOK",         sym="📖",  alt="BK",  color=Color3.fromRGB(168, 136, 101), desc="Teori pembukaan standar." },
	GAMBIT       = { label="GAMBIT",       sym="⚐",   alt="GB",  color=Color3.fromRGB(196, 128, 56),  desc="Pembukaan agresif." },
	OPENING_TRAP = { label="OPEN TRAP",    sym="⚑",   alt="OT",  color=Color3.fromRGB(196, 82, 136),  desc="Jebakan pembukaan!" },
	INACCURACY   = { label="INACCURACY",   sym="?!",  alt="?!",  color=Color3.fromRGB(240, 193, 92),  desc="Kurang akurat.", darkText=true },
	MISTAKE      = { label="MISTAKE",      sym="?",   alt="?",   color=Color3.fromRGB(229, 143, 42),  desc="Kesalahan cukup fatal." },
	MISS         = { label="MISS",         sym="✕",   alt="X",   color=Color3.fromRGB(238, 107, 102), desc="Peluang besar terlewat." },
	MISSED_WIN   = { label="MISSED WIN",   sym="⊘",   alt="MW",  color=Color3.fromRGB(214, 72, 72),   desc="Skakmat / menang lepas!" },
	BLUNDER      = { label="BLUNDER",      sym="??",  alt="??",  color=Color3.fromRGB(202, 52, 49),   desc="Blunder berat!" },
	MEGA_BLUNDER = { label="MEGA BLUNDER", sym="???", alt="MB",  color=Color3.fromRGB(142, 18, 28),   desc="Kesalahan penghancur game." },
	CHECK        = { label="CHECK",        sym="+",   alt="+",   color=Color3.fromRGB(218, 92, 52),   desc="Memberikan skak." },
	DOUBLE_CHECK = { label="DBL CHECK",    sym="++",  alt="++",  color=Color3.fromRGB(224, 58, 58),   desc="Skak ganda mematikan!" },
	DISCOVERED   = { label="DISCOVERED",   sym="⇄",   alt="DC",  color=Color3.fromRGB(186, 86, 214),  desc="Skak terungkap!" },
	CHECKMATE    = { label="CHECKMATE",    sym="#",   alt="#",   color=Color3.fromRGB(226, 178, 38),  desc="Skakmat! Game selesai.", darkText=true },
	MATE_NET     = { label="MATE NET",     sym="M",   alt="M+",  color=Color3.fromRGB(216, 62, 92),   desc="Jaring skakmat terdeteksi!" },
	SMOTHERED    = { label="SMOTHERED",    sym="♞#",  alt="SM",  color=Color3.fromRGB(236, 192, 48),  desc="Skakmat tercekik!", darkText=true },
	BACK_RANK    = { label="BACK RANK",    sym="♜#",  alt="BR",  color=Color3.fromRGB(218, 66, 66),   desc="Skakmat baris belakang!" },
	FORK         = { label="FORK",         sym="Ψ",   alt="FK",  color=Color3.fromRGB(168, 86, 224),  desc="Serangan bercabang!" },
	PIN          = { label="PIN",          sym="⟐",   alt="PN",  color=Color3.fromRGB(92, 128, 224),  desc="Bidak lawan terkunci." },
	SKEWER       = { label="SKEWER",       sym="⇒",   alt="SK",  color=Color3.fromRGB(82, 162, 228),  desc="Menusuk 2 bidak segaris." },
	TRAP         = { label="TRAP",         sym="⚠",   alt="TR",  color=Color3.fromRGB(218, 64, 152),  desc="Jebakan taktis!" },
	PROMOTION    = { label="PROMOTION",    sym="♛",   alt="PR",  color=Color3.fromRGB(232, 184, 52),  desc="Promosi ke Menteri!", darkText=true },
	UNDERPROMO   = { label="UNDERPROMO",   sym="♞",   alt="UP",  color=Color3.fromRGB(116, 156, 228), desc="Promosi taktis khusus." },
	CASTLING     = { label="CASTLING",     sym="O-O", alt="OO",  color=Color3.fromRGB(86, 178, 132),  desc="Amankan Raja dengan rokade." },
	EN_PASSANT   = { label="EN PASSANT",   sym="EP",  alt="EP",  color=Color3.fromRGB(72, 188, 174),  desc="Tangkapan en passant!" },
	ROOK_7TH     = { label="ROOK 7TH",     sym="R7",  alt="R7",  color=Color3.fromRGB(96, 158, 198),  desc="Benteng kuasai baris 7." },
	INITIATIVE   = { label="INITIATIVE",   sym="↑",   alt="IN",  color=Color3.fromRGB(116, 184, 92),  desc="Tekanan serangan meningkat." },
}

M.getBadgeSymbol = function(badge)
	if not badge then return "?" end
	return (M.CFG.SYMBOL_MODE == "CLASSIC") and (badge.alt or badge.sym) or (badge.sym or badge.alt)
end

-- Auto-hook Engine & App dari GC jika belum disediakan
M.Engine = M.Engine or { WHITE = 1, BLACK = 2 }
M.App = M.App or {}

local function tryHookGame()
	if M.App.session and M.App.board then return true end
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
