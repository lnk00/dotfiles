-- Svelte LPeg lexer for vis (Scintillua v6 style, after vis's rhtml.lua). vis has
-- none of its own; home/vis.nix installs this as ~/.config/vis/lexers/svelte.lua.
-- A .svelte file is HTML, lexed by vis's html.lua (<style> as CSS, <!-- -->
-- comments), with two additions:
-- - every <script> is script, whatever its attributes (<script lang="ts">,
--   <script module>); html.lua only takes a bare <script> or a
--   type="text/javascript" one. It stays html's own JavaScript child, given
--   TypeScript's extra words: Scintillua keeps one child per name, and
--   typescript.lua is javascript.lua under another name
-- - template code in braces, {count + 1}, is JavaScript, and the block words
--   ({#if} {:else} {/if} {#each} {@html} {#snippet} {@render} ...) are keywords.
--   A brace inside the code, as in {f({ a: 1 })}, ends it early: the rest of
--   it reads as HTML text

local lexer = lexer
local S = lpeg.S

local lex = lexer.new(..., {inherit = lexer.load('html')})
local html = lex._lexer -- the html lexer this one is a proxy of

-- <script ...>: any attributes, with a value (lang="ts") or without (module).
local tag, tag_close = lex:get_rule('tag'), lex:get_rule('tag_close')
local ws = lex:get_rule('whitespace')
local attribute = lex:get_rule('attribute') * ws^-1 * lex:get_rule('string') +
	lex:tag(lexer.ATTRIBUTE .. '.unknown', (lexer.alnum + S('-:'))^1)
local script_start = #('<' * lexer.word_match('script', true) * (lexer.space + '>')) * tag *
	(ws * attribute)^0 * ws^-1 * tag_close
for _, child in ipairs(html._CHILDREN) do
	if child._name == 'javascript' then
		child._start_rules[html] = script_start
		-- typescript.lua's word lists
		child:set_word_list(lexer.KEYWORD,
			'abstract as constructor declare is module namespace require type', true)
		child:set_word_list(lexer.TYPE,
			'boolean number bigint string unknown any void never symbol object', true)
	end
end

-- {code} and {#block ...} {:else ...} {/block} {@tag ...}; as and then are
-- Svelte's words, in {#each items as item} and {#await promise then value}.
local js = lexer.load('javascript', 'javascript.svelte')
js:set_word_list(lexer.KEYWORD, 'as then', true)
local block_word = lex:tag(lexer.KEYWORD, S('#:/@') * lexer.word)
local code_start = lex:tag(lexer.OPERATOR, '{') * block_word^-1
local code_end = lex:tag(lexer.OPERATOR, '}')
lex:embed(js, code_start, code_end)

lexer.property['scintillua.comment'] = '<!--|-->'

return lex
