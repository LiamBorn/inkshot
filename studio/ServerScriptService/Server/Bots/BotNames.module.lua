--!strict
--[[
	BotNames — word lists and patterns for bot usernames (Chat 36, Documentation/WAVE_H.md §4.6; user
	request 2026-10-03: bots look like real players, e.g. Matt0860, carlos, olilyo151, ninjabruh,
	Chloe516, CAMPS_Star08, potatoPotato442, Moon_og, ava_og).

	Data only. The generator is ServerScriptService.Server.Bots.BotIdentity: it picks a pattern by
	weight, fills it from these lists (casing applied there; list entries are lowercase ASCII except
	CapsWords and the inner capitals of Prefixes) and keeps a name only when it follows Roblox's username rules (3-20
	characters, letters and digits, at most one underscore and never at either end), contains nothing
	from Deny / DenyDigits, and is not taken (other bots of this server, present players' names and
	display names).

	Deny holds the profanity and slurs no generated name may contain (checked lowercase, without
	underscores, with and without digits read as letters: 0=o 1=i 3=e 4=a 5=s 7=t 8=b 9=g). The word
	lists themselves are clean; the filter catches accidental combinations. Rejected names are simply
	generated again.
	Owner: Chat 36.
]]

local Immutable = require(game:GetService("ReplicatedStorage").Shared.Core.Immutable) -- (audit 2026-11-13, round 4: shared#37) server only

return Immutable.deepFreeze({
	MinLength = 3,
	MaxLength = 20,
	-- Random candidates per name before the deterministic fallback (FirstName + counter).
	MaxAttempts = 60,

	-- Pattern kinds (BotIdentity.compose) and their relative weights.
	Patterns = {
		{ Kind = "NameDigits", Weight = 22 }, -- Matt0860, Chloe516, carlos22
		{ Kind = "PlainName", Weight = 7 }, -- carlos, ava, Jayden
		{ Kind = "NickDigits", Weight = 12 }, -- olilyo151, lilbean32
		{ Kind = "WordWord", Weight = 11 }, -- ninjabruh, epicpanda
		{ Kind = "WordOg", Weight = 6 }, -- Moon_og, ava_og
		{ Kind = "CamelDigits", Weight = 11 }, -- potatoPotato442, frostWolf2011
		{ Kind = "CapsWordDigits", Weight = 5 }, -- CAMPS_Star08, TTV_Wolf22
		{ Kind = "PascalPair", Weight = 9 }, -- ShadowFox, IcyDragon77
		{ Kind = "WordUnderWord", Weight = 5 }, -- pizza_cat, Shadow_Fox
		{ Kind = "NameWord", Weight = 7 }, -- MiaBunny, jakegamer, LeoPlayz12
		{ Kind = "XxStyle", Weight = 1 }, -- xXShadowXx (occasional, never two underscores)
		{ Kind = "PrefixWord", Weight = 4 }, -- iCookie, ItsMoon, notzoe
	},

	-- Share of first names written in lowercase (carlos) rather than capitalised (Carlos).
	LowercaseNameShare = 0.4,
	-- Number suffixes: 2, 3 or 4 digits (leading zeros allowed: 08, 0860); a 4-digit suffix is a
	-- birth year (YearMin..YearMax) in YearShare of the cases.
	Digits = { Two = 0.35, Three = 0.35, YearShare = 0.5, YearMin = 2004, YearMax = 2016 },

	FirstNames = {
		"matt", "chloe", "carlos", "ava", "liam", "noah", "emma", "olivia", "mia", "ethan", "jake", "lucas",
		"leo", "mason", "logan", "ella", "lily", "sofia", "zoe", "max", "sam", "alex", "ben", "tyler",
		"ryan", "jayden", "aiden", "kai", "luna", "ruby", "isla", "nina", "diego", "mateo", "luis", "maya",
		"emily", "grace", "hannah", "jack", "owen", "eli", "finn", "theo", "nate", "josh", "dylan", "evan",
		"caleb", "ivy", "jade", "aria", "nora", "leah", "kayla", "brooke", "paige", "bella", "hugo", "felix",
		"oscar", "milo", "ezra", "adam", "omar", "yuki", "ren", "jin", "mina", "raj", "arjun", "priya",
		"tom", "will", "harry", "charlie", "george", "freddie", "alfie", "jacob", "daniel", "david", "gabe",
		"marco", "pablo", "lucia", "elena", "sara", "camila", "mila", "lena", "jonas", "erik", "nils",
		"sven", "ivan", "mike", "chris", "kevin", "jason", "eric", "brandon", "cody", "austin", "kyle",
		"sean", "colin", "ollie", "rosie", "daisy", "poppy", "amber", "jasmine", "layla", "sienna",
		"harper", "riley", "quinn", "rowan", "skye", "eden", "tessa", "carter", "hunter", "wyatt", "levi",
		"asher", "miles", "jude", "rhys", "callum", "jamie", "toby", "reece", "kieran", "declan", "malik",
		"andre", "marcus", "jalen", "darius", "zane", "axel", "bruno", "enzo", "luca", "nico", "rafa",
		"santi", "tomas", "victor", "xavier", "yusuf", "zara", "amira", "lucy", "molly", "sophie", "chase",
		"blake", "gavin", "derek", "trent", "brody", "connor", "aaron", "isaac", "simon", "julian",
	},

	Nicknames = {
		"olilyo", "lilbean", "bubz", "jojo", "kiki", "zuzu", "nugget", "pookie", "beanie", "tater",
		"noodle", "waffles", "mochi", "boba", "peanut", "chippy", "ziggy", "bobo", "lulu", "momo", "toto",
		"gigi", "jiji", "lolo", "mimi", "riri", "vivi", "yoyo", "bibi", "coco", "didi", "koko", "nini",
		"squishy", "pickles", "sprinkles", "biscuit", "muffin", "pudding", "toasty", "sunny", "breezy",
		"sparky", "rusty", "dusty", "scooter", "pebbles", "nibbles", "wiggles", "bubbles", "doodle",
		"bloop", "blip", "zippy", "zoomy", "snoozy", "loopy", "jellybean", "gummy", "taffy", "fudge",
		"nacho", "dumpling", "lolly", "moxie", "pixie", "roxy", "kibble", "smudge", "sprout", "kipper",
	},

	-- Two or three of these make a made-up nickname (o + li + lyo = olilyo).
	Syllables = {
		"o", "a", "li", "ly", "lyo", "ka", "ki", "zu", "mo", "ni", "ra", "bo", "lu", "pi", "ta", "ve", "xo",
		"ja", "mi", "na", "ri", "so", "te", "yu", "za", "ko", "be", "da", "fe", "ho", "ru", "zo", "mu",
		"ny", "el", "ix", "ro", "ky", "jo", "ze",
	},

	Nouns = {
		"potato", "moon", "star", "wolf", "fox", "cat", "dog", "pizza", "taco", "toast", "cookie", "cloud",
		"storm", "shadow", "ninja", "dragon", "tiger", "panda", "bunny", "frog", "duck", "banana", "mango",
		"cherry", "pickle", "noodle", "waffle", "pancake", "donut", "cupcake", "rocket", "comet", "nova",
		"blaze", "frost", "ice", "fire", "stone", "river", "ocean", "sky", "leaf", "berry", "apple",
		"lemon", "bean", "chip", "sock", "cube", "block", "brick", "pixel", "byte", "glitch", "turbo",
		"nitro", "echo", "ghost", "phantom", "spark", "bolt", "thunder", "laser", "sun", "rain", "snow",
		"wave", "coral", "shark", "whale", "octopus", "squid", "otter", "koala", "penguin", "owl", "hawk",
		"eagle", "raven", "crow", "bear", "lion", "lynx", "puma", "cobra", "viper", "gecko", "turtle",
		"hamster", "kitten", "puppy", "pony", "unicorn", "phoenix", "yeti", "alien", "robot", "pirate",
		"viking", "knight", "wizard", "samurai", "ranger", "racer", "rider", "skater", "surfer", "blade",
		"arrow", "ink", "splash", "splat", "bubble", "jelly", "burger", "fries", "sushi", "ramen", "pasta",
		"cheese", "melon", "peach", "plum", "kiwi", "coconut", "avocado", "carrot", "tomato", "pepper",
		"chili", "cocoa", "candy", "sugar", "honey", "maple", "galaxy", "planet", "orbit", "meteor",
		"nebula", "cosmo", "astro", "neon", "prism", "crystal", "diamond", "emerald", "onyx", "opal",
		"pearl", "gold", "silver", "iron", "steel", "chrome", "cobalt", "copper", "titan", "tornado",
	},

	GamerWords = {
		"gamer", "player", "pro", "noob", "legend", "master", "slayer", "hunter", "sniper", "boss", "king",
		"queen", "lord", "champ", "ace", "mvp", "bro", "bruh", "dude", "guy", "kid", "boy", "girl", "yt",
		"ttv", "plays", "playz", "gaming", "games", "official", "real", "xd", "lol", "gg", "ez", "yeet",
		"vibes", "drip", "swag", "epic", "clutch", "tryhard", "sweat", "goat", "main", "alt",
	},

	Adjectives = {
		"cool", "epic", "super", "mega", "ultra", "hyper", "lil", "big", "tiny", "mini", "silly", "happy",
		"lazy", "crazy", "fuzzy", "fluffy", "sneaky", "speedy", "sleepy", "salty", "zesty", "sweet",
		"sour", "dark", "light", "red", "blue", "green", "pink", "purple", "golden", "icy", "frosty",
		"stormy", "shiny", "cosmic", "wild", "brave", "bold", "swift", "quick", "rapid", "chill", "cozy",
		"comfy", "goofy", "wacky", "funky", "jazzy", "lucky", "magic", "mystic", "royal", "rogue", "silent",
		"secret", "hidden", "bright", "retro", "frozen", "toasted", "savage", "turbo", "awesome",
	},

	-- First part of CAPS_Word00 names.
	CapsWords = {
		"CAMPS", "XD", "OG", "GG", "MVP", "TTV", "YT", "EZ", "LOL", "BIG", "LIL", "PRO", "ICY", "TOP", "ACE",
		"RBX", "NYC", "LA", "UK", "BR", "MX", "EPIC", "MEGA",
	},

	-- Prefixes of PrefixWord names (iCookie, ItsMoon, notzoe, TheRealJake, LilBean, MrPotato); inner
	-- capitals are kept (theReal + Jake), the all-lowercase style lowers them.
	Prefixes = { "i", "ii", "its", "not", "im", "the", "theReal", "mr", "ms", "sir", "lil", "just" },

	-- Never inside a name (lowercase; see the header for how names are normalised).
	Deny = {
		"fuck", "fuk", "fck", "shit", "bitch", "btch", "cunt", "dick", "cock", "pussy", "penis", "vagina",
		"boob", "tits", "titty", "porn", "sex", "nude", "naked", "horny", "slut", "whore", "rape", "anal",
		"anus", "cum", "jizz", "semen", "dildo", "orgasm", "butt", "poop", "fart", "crap", "asshole",
		"dumbass", "jackass", "arse", "bastard", "damn", "hell", "piss", "wank", "nazi", "hitler", "kkk",
		"retard", "nigg", "niga", "fag", "dyke", "tranny", "chink", "spic", "kike", "gook", "wetback",
		"coon", "paki", "beaner", "negro", "kys", "suicide", "weed", "cocaine", "heroin", "meth", "wtf",
		"stfu", "gtfo", "lmfao",
	},
	-- Never inside a name's raw digits/characters (lowercase, underscores removed).
	DenyDigits = { "69", "420", "1488" },
})
