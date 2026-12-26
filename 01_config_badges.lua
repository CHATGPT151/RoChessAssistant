-- 01_config_badges.lua
local Services = {
	Players = game:GetService("Players"),
	ReplicatedStorage = game:GetService("ReplicatedStorage"),
	HttpService = game:GetService("HttpService"),
	UserInputService = game:GetService("UserInputService"),
	TweenService = game:GetService("TweenService"),
	RunService = game:GetService("RunService"),
	SoundService = game:GetService("SoundService"),
	GuiService = game:GetService("GuiService"),
}

local chessClient = Services.ReplicatedStorage:FindFirstChild("ChessClient")
local chessFolder = Services.ReplicatedStorage:FindFirstChild("Chess")
if game.PlaceId ~= 130878180532794 or not chessFolder or not chessClient then
	warn("[RoChess v18] Buka game RoChess terlebih dahulu.")
	error("PlaceId/Module tidak cocok")
end

local env = (type(getgenv) == "function" and getgenv()) or _G
local M = env.RoChessMod or {}
env.RoChessMod = M

M.Services = Services
M.Engine = require(chessFolder:WaitForChild("Engine"))
M.App = require(chessClient:WaitForChild("App"))
M.Player = Services.Players.LocalPlayer
M.PlayerGui = M.Player:WaitForChild("PlayerGui")

M.THEMES = {
	CHESS_DARK = {
		NAME = "Chess.com Dark",
		BG = Color3.fromRGB(28, 26, 23), CARD = Color3.fromRGB(40, 38, 35),
		CARD_ALT = Color3.fromRGB(48, 45, 41), HEADER = Color3.fromRGB(20, 19, 17),
		BORDER = Color3.fromRGB(66, 63, 57), ACCENT = Color3.fromRGB(129, 182, 76),
		ACCENT_DARK = Color3.fromRGB(22, 32, 16), SPECTATE = Color3.fromRGB(88, 162, 238),
		AMBER = Color3.fromRGB(246, 188, 66), RED = Color3.fromRGB(218, 72, 66),
		PURPLE = Color3.fromRGB(158, 96, 206), TEAL = Color3.fromRGB(27, 178, 170),
		TEXT = Color3.fromRGB(240, 240, 236), MUTED = Color3.fromRGB(156, 152, 146),
		EVAL_WHITE = Color3.fromRGB(244, 244, 241), EVAL_BLACK = Color3.fromRGB(50, 48, 45),
	},
	AMETHYST = {
		NAME = "Amethyst Purple",
		BG = Color3.fromRGB(22, 19, 30), CARD = Color3.fromRGB(34, 29, 46),
		CARD_ALT = Color3.fromRGB(44, 37, 59), HEADER = Color3.fromRGB(16, 14, 23),
		BORDER = Color3.fromRGB(84, 68, 114), ACCENT = Color3.fromRGB(168, 112, 242),
		ACCENT_DARK = Color3.fromRGB(24, 16, 38), SPECTATE = Color3.fromRGB(108, 176, 250),
		AMBER = Color3.fromRGB(248, 196, 82), RED = Color3.fromRGB(232, 82, 98),
		PURPLE = Color3.fromRGB(190, 128, 255), TEAL = Color3.fromRGB(56, 206, 194),
		TEXT = Color3.fromRGB(242, 238, 252), MUTED = Color3.fromRGB(162, 150, 184),
		EVAL_WHITE = Color3.fromRGB(244, 240, 252), EVAL_BLACK = Color3.fromRGB(44, 36, 62),
	},
	MIDNIGHT = {
		NAME = "Midnight Cyan",
		BG = Color3.fromRGB(17, 22, 28), CARD = Color3.fromRGB(25, 33, 42),
		CARD_ALT = Color3.fromRGB(33, 44, 56), HEADER = Color3.fromRGB(12, 16, 21),
		BORDER = Color3.fromRGB(56, 78, 98), ACCENT = Color3.fromRGB(56, 198, 214),
		ACCENT_DARK = Color3.fromRGB(12, 30, 34), SPECTATE = Color3.fromRGB(116, 172, 255),
		AMBER = Color3.fromRGB(246, 192, 74), RED = Color3.fromRGB(228, 84, 84),
		PURPLE = Color3.fromRGB(154, 118, 238), TEAL = Color3.fromRGB(48, 212, 178),
		TEXT = Color3.fromRGB(232, 242, 248), MUTED = Color3.fromRGB(142, 164, 180),
		EVAL_WHITE = Color3.fromRGB(236, 244, 248), EVAL_BLACK = Color3.fromRGB(34, 46, 58),
	},
	OBSIDIAN_GOLD = {
		NAME = "Obsidian Gold",
		BG = Color3.fromRGB(20, 19, 18), CARD = Color3.fromRGB(31, 29, 27),
		CARD_ALT = Color3.fromRGB(41, 38, 34), HEADER = Color3.fromRGB(14, 13, 12),
		BORDER = Color3.fromRGB(98, 82, 48), ACCENT = Color3.fromRGB(232, 188, 72),
		ACCENT_DARK = Color3.fromRGB(34, 26, 10), SPECTATE = Color3.fromRGB(98, 168, 235),
		AMBER = Color3.fromRGB(250, 206, 94), RED = Color3.fromRGB(224, 78, 70),
		PURPLE = Color3.fromRGB(168, 106, 224), TEAL = Color3.fromRGB(46, 188, 172),
		TEXT = Color3.fromRGB(246, 242, 232), MUTED = Color3.fromRGB(166, 156, 138),
		EVAL_WHITE = Color3.fromRGB(248, 244, 230), EVAL_BLACK = Color3.fromRGB(42, 38, 32),
	},
}
M.THEME_ORDER = { "CHESS_DARK", "AMETHYST", "MIDNIGHT", "OBSIDIAN_GOLD" }

M.CFG = {
	VERSION = "v18.0",
	SETTINGS_FILE = "RoChess_v18_Settings.json",
	HINTS_ENABLED = true,
	SHOW_BADGES = true,
	SHOW_SQUARE_HIGHLIGHTS = true, -- Pengganti arrow: warnai kotak penuh!
	SHOW_CHECK_RING = true,
	SHOW_HANGING_RING = true,
	SOUND_ENABLED = true,
	SOUND_VOLUME = 0.85,
	USE_LICHESS_FALLBACK = true,
	USE_LOCAL_ENGINE = true,
	AUTO_TRAP_SCAN = true,
	AUTO_SAVE = true,
	HIGHLIGHT_TIME = 2.0,
	SYMBOL_SCALE = 1.08,
	SYMBOL_MODE = "UNICODE", -- "UNICODE" | "CLASSIC"
	STOCKFISH_DEPTH = 15,
	MAX_RETRIES = 3,
	LOOP_INTERVAL = 0.16,
	TOGGLE_UI_KEY = Enum.KeyCode.RightShift,
	UNLOAD_KEY = Enum.KeyCode.End,
	SFX_CHECKMATE = "rbxassetid://80354357990833",
	SFX_GAME_OVER = "rbxassetid://123441201300096",
	THEME_KEY = "CHESS_DARK",
	THEME = M.THEMES.CHESS_DARK,
}

-- Format ringkas: { sym, alt, label, cat, key, dark, rgb, desc }
local function B(id, sym, alt, label, cat, key, dark, r, g, b, desc)
	return {
		id = id, sym = sym, alt = alt, label = label,
		cat = cat, key = key, darkText = dark,
		color = Color3.fromRGB(r, g, b), desc = desc,
	}
end

local RAW_BADGES = {
	-- Mate & Victory (5)
	B("CHECKMATE",     "#",  "#",  "Checkmate",      "mate",     "brilliant", true,  255,214,24,  "SKAKMAT! Raja terkunci tanpa jalan keluar."),
	B("SMOTHERED",     "♞#", "N#", "Smothered Mate", "mate",     "brilliant", true,  255,194,18,  "Skakmat sesak oleh Kuda."),
	B("BACK_RANK",     "♜#", "R#", "Back-Rank Mate", "mate",     "brilliant", true,  246,178,36,  "Skakmat baris belakang."),
	B("MATE_NET",      "♛",  "M!", "Mate Net",       "mate",     "brilliant", true,  224,172,42,  "Jaring skakmat paksa terdeteksi."),
	B("MATE_DEFENSE",  "⛨#", "D#", "Mate Saved",     "mate",     "great",     false, 58,168,196,  "Mematahkan jaring skakmat lawan."),
	-- Brilliance & Traps (15)
	B("BRILLIANT",     "!!", "!!", "Brilliant",      "tactic",   "brilliant", false, 26,176,170,  "Pengorbanan taktis luar biasa."),
	B("OPENING_TRAP",  "☠",  "TP", "Opening Trap",   "trap",     "brilliant", false, 168,72,214,  "Jebakan pembukaan mematikan."),
	B("TRAP",          "⚔",  "TR", "Trap",           "trap",     "brilliant", false, 152,84,198,  "Umpan beracun memicu jebakan taktis."),
	B("POISONED",      "⚠",  "!P", "Poisoned Bait",  "trap",     "brilliant", true,  244,178,36,  "Bidak umpan beracun."),
	B("GAMBIT",        "❖",  "GB", "Gambit",         "trap",     "great",     false, 186,118,62,  "Korban pion demi tempo & serangan."),
	B("SACRIFICE",     "†",  "SC", "Sacrifice",      "tactic",   "brilliant", false, 22,162,158,  "Pengorbanan materi terukur."),
	B("EXCHANGE_SAC",  "⇄†", "ES", "Exchange Sac",   "tactic",   "brilliant", false, 34,158,178,  "Korban kualitas Benteng demi kompensasi."),
	B("GREEK_GIFT",    "♝!", "GG", "Greek Gift",     "trap",     "brilliant", false, 196,86,188,  "Bxh7+/Bxh2+ membongkar rokade."),
	B("ZWISCHENZUG",   "↻!", "ZW", "Zwischenzug",    "tactic",   "brilliant", false, 48,176,198,  "Langkah sela taktis."),
	B("DESPERADO",     "✦!", "DP", "Desperado",      "tactic",   "brilliant", false, 64,156,212,  "Bidak terjebak menukar nilai maksimal."),
	B("DECOY",         "◇",  "DC", "Decoy",          "trap",     "great",     false, 142,108,224, "Memancing bidak lawan ke petak buruk."),
	B("DEFLECTION",    "↱",  "DF", "Deflection",     "trap",     "great",     false, 122,104,214, "Mengalihkan penjaga utama lawan."),
	B("OVERLOAD",      "⊗",  "OV", "Overload",       "trap",     "great",     false, 178,92,168,  "Membebani satu penjaga dua tugas."),
	B("CLEARANCE",     "⇒",  "CL", "Clearance",      "tactic",   "great",     false, 58,164,186,  "Mengosongkan jalur untuk perwira kunci."),
	B("COUNTER_ATK",   "⚔⇄", "CA", "Counterattack",  "tactic",   "great",     false, 228,96,124,  "Serangan balik mematikan ke ancaman lawan."),
	-- Tactical Motifs (9)
	B("INTERFERENCE",  "⊥",  "IF", "Interference",   "tactic",   "great",     false, 118,128,214, "Memutus koordinasi dua perwira lawan."),
	B("FORK",          "⑂",  "FK", "Fork",           "tactic",   "great",     false, 234,118,52,  "Satu bidak menyerang dua+ target."),
	B("PIN",           "⟐",  "PN", "Pin",            "tactic",   "great",     false, 72,148,212,  "Mengunci bidak ke Raja/Menteri."),
	B("SKEWER",        "⟶",  "SK", "Skewer",         "tactic",   "great",     false, 228,102,72,  "Tusuk sate memaksa perwira mahal minggir."),
	B("DISCOVERED",    "↗",  "DA", "Discovered",     "tactic",   "brilliant", false, 36,174,148,  "Geser bidak membuka serangan belakang."),
	B("DOUBLE_CHECK",  "++", "++", "Double Check",   "tactic",   "brilliant", true,  252,198,52,  "Skak ganda: Raja wajib pindah."),
	B("CHECK",         "+",  "+",  "Check",          "tactic",   "great",     false, 74,162,228,  "Skak langsung menekan Raja lawan."),
	B("TEMPO",         "⚡",  "TP", "Tempo",          "tactic",   "great",     false, 52,152,224,  "Mencuri tempo dengan serangan cepat."),
	B("KING_ATTACK",   "♛!", "KA", "King Attack",    "tactic",   "great",     false, 226,86,86,   "Menambah tekanan ke zona Raja lawan."),
	-- Strategic & Critical (13)
	B("GREAT",         "!",  "!",  "Great",          "strategy", "great",     false, 92,142,184,  "Langkah penentu perubahan evaluasi."),
	B("ONLY_MOVE",     "①",  "1!", "Only Move",      "strategy", "great",     false, 84,156,206,  "Satu-satunya langkah terbaik."),
	B("QUIET_MOVE",    "·!", "QM", "Quiet Move",     "strategy", "great",     false, 96,172,198,  "Langkah tenang tapi mematikan."),
	B("DEFENSE",       "⛨",  "DF", "Defense",        "strategy", "best",      false, 88,168,152,  "Pertahanan akurat."),
	B("COUNTERPLAY",   "⇄",  "CP", "Counterplay",    "strategy", "great",     false, 68,178,168,  "Serangan balik aktif."),
	B("INITIATIVE",    "▲",  "IN", "Initiative",     "strategy", "great",     false, 28,188,148,  "Menekan ruang gerak lawan."),
	B("SPACE",         "▤",  "SP", "Space",          "strategy", "best",      false, 58,186,128,  "Menguasai ruang lebih luas."),
	B("CENTER",        "⊞",  "CT", "Center",         "strategy", "best",      false, 46,198,114,  "Dominasi petak pusat."),
	B("DEVELOPMENT",   "♞↗", "DV", "Develop",        "strategy", "best",      false, 112,184,92,  "Pengembangan perwira cepat."),
	B("CASTLING",      "O-O","OO", "Castling",       "strategy", "best",      false, 84,186,124,  "Mengamankan Raja & menghubungkan Benteng."),
	B("EN_PASSANT",    "e.p","EP", "En Passant",     "strategy", "great",     false, 74,178,196,  "Tangkapan pion khusus en passant."),
	B("PROPHYLAXIS",   "⊘",  "PR", "Prophylaxis",    "strategy", "best",      false, 108,148,166, "Langkah pencegahan sebelum ancaman datang."),
	B("OUTPOST",       "⬟",  "OP", "Outpost",        "strategy", "best",      false, 78,176,118,  "Pos permanen Kuda/Gajah."),
	-- Positional & Structural (10)
	B("WEAK_SQ",       "◌",  "WS", "Weak Square",    "position", "best",      false, 128,152,142, "Mengeksploitasi petak lemah lawan."),
	B("FILE_CTRL",     "║",  "FC", "File Control",   "position", "best",      false, 98,162,144,  "Benteng kuasai lajur terbuka."),
	B("ROOK_7TH",      "R7", "R7", "7th Rank Rook",  "position", "great",     false, 68,184,158,  "Benteng menusuk baris ke-7/ke-2."),
	B("BATTERY",       "⧗",  "BT", "Battery",        "position", "best",      false, 84,172,186,  "Menumpuk perwira jarak jauh satu jalur."),
	B("BISHOP_PAIR",   "♝♝", "BB", "Bishop Pair",    "position", "best",      false, 118,168,148, "Mempertahankan keunggulan sepasang Gajah."),
	B("BLOCKADE",      "■",  "BK", "Blockade",       "position", "best",      false, 120,138,158, "Memblokir pion bebas lawan."),
	B("PASSED_PAWN",   "↑",  "PP", "Passed Pawn",    "position", "best",      false, 108,198,92,  "Pion bebas melaju promosi."),
	B("PROMOTION",     "♔",  "PR", "Promotion",      "position", "brilliant", true,  246,206,56,  "Pion promosi menjadi Menteri."),
	B("UNDERPROMO",    "♘↑", "UP", "Underpromo",     "position", "brilliant", false, 206,154,54,  "Promosi cerdas ke Kuda/Benteng/Gajah."),
	B("PAWN_BREAK",    "▲!", "PB", "Pawn Break",     "position", "great",     false, 76,188,134,  "Dobrak struktur pion lawan."),
	-- Endgame Mastery (5)
	B("ENDGAME_PRO",   "⚖",  "EG", "Endgame Pro",    "endgame",  "great",     false, 116,176,148, "Teknik akhir permainan presisi."),
	B("OPPOSITION",    "↔",  "OX", "Opposition",     "endgame",  "great",     false, 98,168,162,  "Oposisi Raja dikuasai."),
	B("ZUGZWANG",      "ZZ", "ZZ", "Zugzwang",       "endgame",  "brilliant", false, 146,98,214,  "Setiap langkah lawan justru merugikan."),
	B("FORTRESS",      "▣",  "FT", "Fortress",       "endgame",  "best",      false, 116,138,152, "Benteng pertahanan kokoh."),
	B("STALEMATE_TRP", "½!", "ST", "Stalemate Trap", "endgame",  "brilliant", true,  238,198,86,  "Jebakan remis stalemate."),
	-- Standard & Theory (7)
	B("BEST",          "★",  "*",  "Best",           "std",      "best",      false, 150,188,72,  "Langkah terbaik engine."),
	B("EXCELLENT",     "✦",  "OK", "Excellent",      "std",      "best",      false, 129,182,76,  "Kehilangan evaluasi hampir nol."),
	B("GOOD",          "✓",  "GD", "Good",           "std",      "best",      false, 148,182,118, "Langkah aman dan wajar."),
	B("BOOK",          "B",  "B",  "Book",           "theory",   "book",      false, 172,136,98,  "Teori pembukaan instan 0 ms."),
	B("NOVELTY",       "N",  "N",  "Novelty",        "theory",   "book",      false, 192,146,86,  "Langkah baru keluar teori."),
	B("MANEUVER",      "⟳",  "MN", "Maneuver",       "std",      "best",      false, 124,138,144, "Reposisi strategis perwira."),
	B("SIMPLIFY",      "=",  "=",  "Simplify",       "endgame",  "best",      false, 134,162,138, "Tukar perwira saat unggul."),
	-- Errors (6)
	B("INACCURACY",    "?!", "?!", "Inaccuracy",     "error",    "inaccuracy",true,  246,200,52,  "Kurang presisi ringan."),
	B("MISTAKE",       "?",  "?",  "Mistake",        "error",    "mistake",   false, 230,142,42,  "Kesalahan memberi peluang lawan."),
	B("MISS",          "✖",  "X",  "Miss",           "error",    "mistake",   false, 248,96,88,   "Melewatkan taktik penting."),
	B("MISSED_WIN",    "✖!", "X!", "Missed Win",     "error",    "mistake",   false, 234,72,72,   "Melewatkan kemenangan/skakmat."),
	B("BLUNDER",       "??", "??", "Blunder",        "error",    "blunder",   false, 204,52,48,   "Blunder fatal kehilangan materi/keunggulan."),
	B("MEGA_BLUNDER",  "???", "???", "Mega Blunder", "error",    "blunder",   false, 162,24,34,   "Bencana membuka skakmat/menteri gratis."),
}

M.BADGES, M.BADGE_ORDER = {}, {}
for _, b in ipairs(RAW_BADGES) do
	M.BADGES[b.id] = b
	table.insert(M.BADGE_ORDER, b.id)
end

function M.getBadgeSymbol(badge)
	if not badge then return "?" end
	return (M.CFG.SYMBOL_MODE == "CLASSIC") and (badge.alt or badge.sym) or (badge.sym or badge.alt)
end

function M.loadSettings()
	if type(readfile) ~= "function" or type(isfile) ~= "function" then return end
	local okE, exists = pcall(isfile, M.CFG.SETTINGS_FILE)
	if not okE or not exists then return end
	local okR, raw = pcall(readfile, M.CFG.SETTINGS_FILE)
	if not okR or type(raw) ~= "string" then return end
	local okD, data = pcall(Services.HttpService.JSONDecode, Services.HttpService, raw)
	if not okD or type(data) ~= "table" then return end
	for k, v in pairs(data) do
		if M.CFG[k] ~= nil and type(M.CFG[k]) == type(v) then M.CFG[k] = v end
	end
	if type(data.THEME_KEY) == "string" and M.THEMES[data.THEME_KEY] then
		M.CFG.THEME_KEY = data.THEME_KEY
		M.CFG.THEME = M.THEMES[data.THEME_KEY]
	end
end

function M.saveSettings()
	if not M.CFG.AUTO_SAVE or type(writefile) ~= "function" then return end
	local keys = {
		"HINTS_ENABLED", "SHOW_BADGES", "SHOW_SQUARE_HIGHLIGHTS", "SHOW_CHECK_RING",
		"SHOW_HANGING_RING", "SOUND_ENABLED", "SOUND_VOLUME", "USE_LICHESS_FALLBACK",
		"USE_LOCAL_ENGINE", "AUTO_TRAP_SCAN", "HIGHLIGHT_TIME", "SYMBOL_SCALE",
		"SYMBOL_MODE", "STOCKFISH_DEPTH", "THEME_KEY",
	}
	local out = {}
	for _, k in ipairs(keys) do out[k] = M.CFG[k] end
	pcall(function() writefile(M.CFG.SETTINGS_FILE, Services.HttpService:JSONEncode(out)) end)
end

M.loadSettings()
return M
