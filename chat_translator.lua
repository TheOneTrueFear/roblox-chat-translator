-- Chat Translator (everything is controlled from chat, type >help)
local TextChatService = game:GetService("TextChatService")
local HttpService = game:GetService("HttpService")
local me = game:GetService("Players").LocalPlayer

-- Running the script again replaces the old copy
if _G.TranslatorCleanup then _G.TranslatorCleanup() end
local made = {}

local LANGS = {
	en="English", es="Spanish", fr="French", de="German", pt="Portuguese", it="Italian",
	ru="Russian", uk="Ukrainian", pl="Polish", nl="Dutch", tr="Turkish", ar="Arabic",
	hi="Hindi", id="Indonesian", tl="Filipino", vi="Vietnamese", th="Thai",
	ja="Japanese", ko="Korean", zh="Chinese", sw="Swahili", ha="Hausa", sv="Swedish",
	af="Afrikaans", sq="Albanian", am="Amharic", hy="Armenian", bn="Bengali", bg="Bulgarian",
	ca="Catalan", hr="Croatian", cs="Czech", da="Danish", et="Estonian", fi="Finnish",
	ka="Georgian", el="Greek", gu="Gujarati", he="Hebrew", hu="Hungarian", is="Icelandic",
	ig="Igbo", ga="Irish", kn="Kannada", kk="Kazakh", km="Khmer", lv="Latvian",
	lt="Lithuanian", ms="Malay", ml="Malayalam", mr="Marathi", mn="Mongolian", ne="Nepali",
	no="Norwegian", fa="Persian", pa="Punjabi", ro="Romanian", sr="Serbian", sk="Slovak",
	sl="Slovenian", so="Somali", ta="Tamil", te="Telugu", ur="Urdu", uz="Uzbek",
	cy="Welsh", xh="Xhosa", yo="Yoruba", zu="Zulu", ak="Twi", ee="Ewe", gaa="Ga",
}

local locked, lastForeign = nil, nil
local myLang = "en"
local muted, parts = {}, {}
local warnedHidden = false

local function say(text)
	local channels = TextChatService:WaitForChild("TextChannels")
	local general = channels:WaitForChild("RBXGeneral")
	text = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	general:DisplaySystemMessage('<font color="#BEBEBE">' .. text .. '</font>')
end

local function translate(text, to)
	if to == "zh" then to = "zh-CN" end
	local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&dt=t&tl="
		.. to .. "&q=" .. HttpService:UrlEncode(text)
	local ok, data = pcall(function()
		return HttpService:JSONDecode(game:HttpGet(url))
	end)
	if not ok or not data or not data[1] then return nil end
	local out = ""
	for _, piece in ipairs(data[1]) do out = out .. (piece[1] or "") end
	-- Google uses a few different codes, so tidy them up
	local from = data[3]
	if from == "iw" then from = "he" end
	if from == "zh-CN" or from == "zh-TW" then from = "zh" end
	return out, from
end

-- Cut long text into pieces that fit in one Roblox message
local function split(text)
	local list, current = {}, ""
	for word in text:gmatch("%S+%s*") do
		if #current + #word > 195 and current ~= "" then
			table.insert(list, current)
			current = ""
		end
		for _, code in utf8.codes(word) do
			if #current >= 195 then
				table.insert(list, current)
				current = ""
			end
			current = current .. utf8.char(code)
		end
	end
	if current ~= "" then table.insert(list, current) end
	return list
end

local function copyNext()
	local piece = table.remove(parts, 1)
	if not piece then return say("Nothing left to copy.") end
	if setclipboard then
		setclipboard(piece)
		say("COPIED! Click chat, paste (Ctrl+V), press Enter.")
	else
		say("Copying isn't available. Type out the text below:")
	end
	say(piece)
	if #parts > 0 then say("Message is long. Type >next for the next part (" .. #parts .. " left).") end
end

local function prepare(text, to)
	text = text:gsub('^"(.*)"$', "%1")
	local result = translate(text, to)
	if not result then return say("Translation failed. Try again.") end
	local back = translate(result, myLang)
	if back then say("It means: " .. back) end
	parts = split(result)
	copyNext()
end

-- Commands can be caught two ways, so this stops one running twice
local actions = {}
local lastText, lastTime = "", 0

local function run(text)
	local alias = text:match("^%S+")
	local action = alias and actions[alias:lower()]
	if not action then return end
	if text == lastText and os.clock() - lastTime < 1 then return end
	lastText, lastTime = text, os.clock()
	task.spawn(action, text:match("^%S+%s+(.-)%s*$") or "")
end

-- Makes a chat command
local function command(alias, action)
	actions[alias] = action
	local cmd = Instance.new("TextChatCommand")
	cmd.Name = "Translator_" .. alias
	cmd.PrimaryAlias = alias
	cmd.Triggered:Connect(function(source, text)
		if source.UserId == me.UserId then run(text) end
	end)
	cmd.Parent = TextChatService
	table.insert(made, cmd)
end

for code, name in pairs(LANGS) do
	command(">" .. code, function(rest)
		if rest ~= "" then return prepare(rest, code) end
		locked = code
		say("Language set to " .. name .. ". Now type: > your message   (>d turns it off)")
	end)
end

command(">", function(rest)
	if not locked then return say("Pick a language first, like >ru") end
	if rest ~= "" then prepare(rest, locked) end
end)
command(">d", function() locked = nil say("Language turned off.") end)
command(">next", copyNext)
command(">re", function(rest)
	if not lastForeign then return say("Nobody has spoken another language yet.") end
	if rest ~= "" then prepare(rest, lastForeign) end
end)
command(">into", function(rest)
	rest = rest:lower()
	if not LANGS[rest] then return say("Example: >into es") end
	myLang = rest
	say("Other people's messages will now show in " .. LANGS[rest])
end)
command(">mute", function(rest)
	if rest == "" then return say("Example: >mute username") end
	local key = rest:lower()
	muted[key] = not muted[key]
	say((muted[key] and "No longer translating " or "Translating again: ") .. rest)
end)
command(">status", function()
	say("Locked: " .. (locked and LANGS[locked] or "off") .. " | Others are translated into " .. LANGS[myLang])
end)
command(">langs", function()
	local list = {}
	for code, name in pairs(LANGS) do table.insert(list, code .. "=" .. name) end
	table.sort(list)
	say(table.concat(list, ", "))
end)
command(">help", function()
	say([[--- TRANSLATOR HELP ---
Other languages are translated automatically (English unless you change it)
>ru hello  = translate one message to Russian
>ru  = set Russian, then type: > hello
>d  = turn the set language off
>re hello  = reply in the last foreign language seen
>next  = next part of a long message
>into es  = read others in Spanish
>mute username  = stop/start translating someone
>status  = see your settings
>langs  = list all language codes]])
end)

local connection = TextChatService.MessageReceived:Connect(function(message)
	local source = message.TextSource
	if not source then return end
	if source.UserId == me.UserId then
		-- Backup: read your own command as it is being sent
		if message.Status == Enum.TextChatMessageStatus.Sending then
			run((message.Text:gsub("&gt;", ">")))
		end
		return
	end
	if message.Status ~= Enum.TextChatMessageStatus.Success then return end
	local player = game:GetService("Players"):GetPlayerByUserId(source.UserId)
	if not player or muted[player.Name:lower()] or muted[player.DisplayName:lower()] then return end
	-- Turn symbols like &lt; back into normal characters
	-- Quick Words are Roblox's ready-made phrases, so leave them alone
	local okQuick, quick = pcall(function() return message.UsedQuickChat end)
	if okQuick and quick then return end
	-- Some games now hide message text from all scripts
	if message.Text == "" then
		if not warnedHidden then
			warnedHidden = true
			say("This game uses Roblox's newest chat, which hides messages from scripts, so they can't be translated here.")
		end
		return
	end
	local original = message.Text:gsub("&lt;", "<"):gsub("&gt;", ">")
		:gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")
	-- Skip messages that are only emojis, numbers or symbols
	if not original:find("[%a\194-\244]") or original:find("^[%s\240\159\128-\191]+$") then return end
	task.spawn(function()
		local result, from = translate(original, myLang)
		if result and from and from ~= myLang and result:lower() ~= original:lower() then
			if LANGS[from] then lastForeign = from end
			say("[" .. from .. "] " .. player.DisplayName .. ": " .. result)
		end
	end)
end)

_G.TranslatorCleanup = function()
	connection:Disconnect()
	for _, cmd in ipairs(made) do cmd:Destroy() end
end

say("Translator loaded! Type >help")
