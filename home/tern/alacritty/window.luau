--!strict
-- Two of Alacritty's keys, Tern's way. Their chords are in settings.json
-- `keybinds`: Tern's own Ctrl+Shift+O (split down) and Ctrl+Shift+Space
-- (switch session) shut out a plugin's default keys.
--
-- open_url, Alacritty's Ctrl+Shift+O: the URLs on the focused terminal's
-- screen (not its scrollback, as Alacritty) in Tern's picker, the lowest
-- first, so ↵ alone opens the newest. Typing filters; the URL opens as a click
-- on it would (Settings › General › Links). Tern can't draw labels over the
-- grid itself: plugin notes reach only its own surfaces.
--
-- vi_mode, Alacritty's Ctrl+Shift+Space: the terminal's scrollback (the newest
-- 2000 lines) in Tern's editor (vim keys: files.vim_mode) over the pane, the
-- caret on the prompt; the same key closes it and the terminal is back.
-- Tern's own open_scrollback did nothing here.

-- Alacritty's schemes; true: needs "//" after the colon
local SCHEMES: { [string]: boolean } = {
	http = true, https = true, ftp = true, file = true, git = true,
	gemini = true, gopher = true,
	mailto = false, news = false, magnet = false, ssh = false,
	ipfs = false, ipns = false,
}

-- what ends a URL: blanks, quotes and the brackets Alacritty stops at
local BODY = "^[^%s<>\"'`{}|\\%^]+"

local function trim(url: string): string
	while true do
		local last = string.sub(url, -1)
		if string.find(last, "[%.,;:!%?]") then
			url = string.sub(url, 1, -2)
		elseif last == ")" and select(2, string.gsub(url, "%)", "")) > select(2, string.gsub(url, "%(", "")) then
			url = string.sub(url, 1, -2)
		elseif last == "]" and select(2, string.gsub(url, "%]", "")) > select(2, string.gsub(url, "%[", "")) then
			url = string.sub(url, 1, -2)
		else
			return url
		end
	end
end

-- the URLs in lines, the lowest line first, each once
local function urls(lines: { string }): { string }
	local found: { string } = {}
	local seen: { [string]: boolean } = {}
	for i = #lines, 1, -1 do
		local line = lines[i]
		local past = 1 -- a scheme inside a URL taken already is its path
		for at, scheme in string.gmatch(line, "()%f[%a](%a[%w+.%-]*):") do
			local slashes = SCHEMES[string.lower(scheme)]
			if at >= past and slashes ~= nil then
				local url = string.match(line, BODY, at) or ""
				past = at + #url
				url = trim(url)
				local rest = string.sub(url, #scheme + 2)
				local ok = if slashes then string.find(rest, "^//.") ~= nil else #rest > 0
				if ok and not seen[url] then
					seen[url] = true
					table.insert(found, url)
				end
			end
		end
	end
	return found
end

tern.command({
	id = "open_url",
	title = "Open URL on screen…",
	description = "The URLs on the terminal's screen, the lowest first; ↵ opens one",
	icon = "link",
	run = function(cx)
		local pane = cx.session:focused()
		local read = pane and cx.session:read(pane, { scrollback = false, lines = 2000, max_chars = 64000 })
		if type(read) ~= "table" or (read.kind ~= "terminal" and read.kind ~= "agent") then
			cx:toast("info", "Not a terminal")
			return
		end
		local list = urls(read.lines)
		if #list == 0 then
			cx:toast("info", "No URL on screen")
			return
		end
		local items = {}
		for _, url in list do
			table.insert(items, { label = url, url = url })
		end
		cx:pick({ items = items, placeholder = "Open URL", icon = "link", action = "open" })
			:next(function(item, _err, cx)
				if item and cx then
					cx:open(item.url)
				end
			end)
	end,
})

-- the scrollback files live in the plugin's data folder, one per pane
local SCROLLBACK = "/scrollback-"

local function is_scrollback(path: string?): boolean
	local dir = tern.plugin.data
	return path ~= nil
		and string.sub(path, 1, #dir) == dir
		and string.find(path, SCROLLBACK, #dir, true) ~= nil
end

tern.command({
	id = "vi_mode",
	title = "Vi mode: scrollback in the editor",
	description = "The terminal's scrollback in the vim-mode editor over the pane; again closes it",
	icon = "app-vim",
	run = function(cx)
		local pane = cx.session:focused()
		local read = pane and cx.session:read(pane, { lines = 1 })
		if type(read) ~= "table" or not pane then
			return
		end
		if read.kind == "file" and is_scrollback(read.path) then
			cx:command("close_pane")
			pcall(tern.fs.remove, read.path)
			return
		end
		if read.kind ~= "terminal" and read.kind ~= "agent" then
			cx:toast("info", "Not a terminal")
			return
		end
		-- the newest 2000 lines or 64000 characters, read's most
		local full = cx.session:read(pane, { scrollback = true, lines = 2000, max_chars = 64000 })
		if type(full) ~= "table" or full.kind ~= read.kind then
			return
		end
		-- blank rows under the prompt off, so the caret lands on the prompt
		local text = (string.gsub(table.concat(full.lines, "\n"), "%s+$", "")) .. "\n"
		local _, last = string.gsub(text, "\n", "")
		local path = tern.plugin.data .. SCROLLBACK .. tostring(pane) .. ".txt"
		tern.fs.mkdir(tern.plugin.data)
		tern.fs.write(path, text)
		cx:open(path .. ":" .. tostring(last), "over")
	end,
})
