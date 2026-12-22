--!strict
-- Two of Alacritty's keys, Tern's way. Their chords are in settings.json
-- `keybinds`: Tern's own Ctrl+Shift+O (split down) and Ctrl+Shift+Space
-- (switch session) shut out a plugin's default keys.
--
-- open_url, Alacritty's Ctrl+Shift+O: the URLs and the files on the focused
-- terminal's screen (not its scrollback, as Alacritty) in Tern's picker, the
-- lowest first, so ↵ alone opens the newest. Typing filters; the pick opens as
-- a click on it would (Settings › General › Links), a file at its line. Tern
-- can't draw labels over the grid itself: plugin notes reach only its own
-- surfaces.
--
-- A file is a word with a slash or a dot that exists, from the pane's folder or
-- its git root. Folders are left out: the prompt's own would always come first.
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

type Link = { label: string, target: string, icon: string }

-- the folders relative paths start from: the pane's, then its git root
local function roots(cwd: string): { string }
	if string.sub(cwd, 1, 1) ~= "/" then
		return {}
	end
	local dir = cwd
	while dir ~= "" do
		if tern.fs.exists(dir .. "/.git") then
			return if dir == cwd then { cwd } else { cwd, dir }
		end
		dir = string.match(dir, "^(.*)/[^/]*$") or ""
	end
	return { cwd }
end

-- the absolute path of the file (not folder) that path names, if there is one
local function file(path: string, from: { string }): string?
	if not string.find(path, "[/.]") or not string.find(path, "[^/.]") then
		return nil
	end
	local tries: { string } = {}
	if string.sub(path, 1, 1) == "/" then
		table.insert(tries, path)
	elseif string.sub(path, 1, 2) == "~/" then
		table.insert(tries, (tern.getenv("HOME") or "") .. string.sub(path, 2))
	else
		path = string.gsub(path, "^%./", "")
		for _, root in from do
			table.insert(tries, root .. "/" .. path)
		end
		-- git diff's a/ and b/
		local bare = string.match(path, "^[ab]/(.+)$")
		if bare then
			for _, root in from do
				table.insert(tries, root .. "/" .. bare)
			end
		end
	end
	for _, try in tries do
		-- only a folder has a "." in it
		if tern.fs.exists(try) and not tern.fs.exists(try .. "/.") then
			return try
		end
	end
	return nil
end

-- the file a word names: as it is, or with a position after it, as in
-- a.ts:12, a.ts:12:5, a.ts(12,5) and grep's a.ts:12:text
local function file_link(word: string, from: { string }): Link?
	word = string.gsub(word, "[.,;:!?]+$", "")
	local path, line, col = word, "", ""
	local abs = file(path, from)
	if not abs then
		path, line, col = string.match(word, "^(.-):(%d+):?(%d*)")
		if not path then
			path, line, col = string.match(word, "^(.-)%((%d+),?(%d*)%)")
		end
		if not path then
			path, line, col = string.match(word, "^([^:]+):"), "", ""
		end
		abs = path and file(path, from)
	end
	if not abs then
		return nil
	end
	local at = (if line ~= "" then ":" .. line else "") .. (if col ~= "" then ":" .. col else "")
	return { label = path .. at, target = abs .. at, icon = "file" }
end

-- seconds to look for links: Tern stops a command at 50 ms, and a chat reads as
-- its whole transcript, not the screen
local LOOK = 0.03

-- the URLs and files in lines, the lowest line first, each once; the highest
-- lines are left out when there are too many to look through
local function links(lines: { string }, cwd: string): { Link }
	local stop = os.clock() + LOOK
	local from = roots(cwd)
	local found: { Link } = {}
	local seen: { [string]: boolean } = {}
	local words: { [string]: boolean } = {} -- looked at already
	local function add(link: Link?): boolean
		if link and not seen[link.target] then
			seen[link.target] = true
			table.insert(found, link)
		end
		return link ~= nil
	end
	for i = #lines, 1, -1 do
		if os.clock() > stop then
			break
		end
		local line = lines[i]
		local rest_of_line = "" -- the line without its URLs
		local past = 1 -- a scheme inside a URL taken already is its path
		for at, scheme in string.gmatch(line, "()%f[%a](%a[%w+.%-]*):") do
			local slashes = SCHEMES[string.lower(scheme)]
			if at >= past and slashes ~= nil then
				local url = string.match(line, BODY, at) or ""
				local rest = string.sub(trim(url), #scheme + 2)
				if if slashes then string.find(rest, "^//.") ~= nil else #rest > 0 then
					rest_of_line ..= string.sub(line, past, at - 1) .. " "
					past = at + #url
					url = trim(url)
					add({ label = url, target = url, icon = "link" })
				end
			end
		end
		rest_of_line ..= string.sub(line, past)
		-- tree(1) draws its branches with no-break spaces
		rest_of_line = string.gsub(rest_of_line, "\u{A0}", " ")
		for word in string.gmatch(rest_of_line, "[^%s\"'`<>|]+") do
			if words[word] or not string.find(word, "[/.]") then
				continue
			end
			words[word] = true
			-- brackets can be the path's own, as in app/[id]/page.tsx: the word
			-- whole, then without those around it, then split, at [] and {} last
			if not add(file_link(word, from)) and not add(file_link(trim((string.gsub(word, "^[%(%[{]+", ""))), from)) then
				for part in string.gmatch(word, "[^(),;=]+") do
					if not add(file_link(part, from)) then
						for piece in string.gmatch(part, "[^%[%]{}]+") do
							add(file_link(piece, from))
						end
					end
				end
			end
		end
	end
	return found
end

tern.command({
	id = "open_url",
	title = "Open URL or file on screen…",
	description = "The URLs and files on the terminal's screen, the lowest first; ↵ opens one",
	icon = "link",
	run = function(cx)
		local pane = cx.session:focused()
		local read = pane and cx.session:read(pane, { scrollback = false, lines = 2000, max_chars = 64000 })
		if type(read) ~= "table" or (read.kind ~= "terminal" and read.kind ~= "agent") then
			cx:toast("info", "Not a terminal")
			return
		end
		local info = cx.session:pane(pane)
		local items = links(read.lines, info and info.cwd or "")
		if #items == 0 then
			cx:toast("info", "No URL or file on screen")
			return
		end
		cx:pick({ items = items, placeholder = "Open URL or file", icon = "link", action = "open" })
			:next(function(item, _err, cx)
				if item and cx then
					cx:open(item.target)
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
