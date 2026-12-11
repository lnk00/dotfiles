-- Zig LPeg lexer for vis (Scintillua v6 style, after vis's go.lua). It replaces
-- vis's own zig.lua, written for Zig before 0.11: pre-0.11 builtin names
-- (@enumToInt...), `threadlocal` and `anyframe` fused into one word, no u3/i7
-- types, no \\ strings, no function names.
-- Word lists from Zig 0.17.1: lib/std/zig/tokenizer.zig (keywords; async,
-- await and usingnamespace are gone, so io.async() stays a plain method) and
-- lib/std/zig/primitives.zig (types, constants).

local lexer = lexer
local P, S = lpeg.P, lpeg.S

local lex = lexer.new(...)

-- Keywords.
lex:add_rule('keyword', lex:tag(lexer.KEYWORD, lex:word_match(lexer.KEYWORD)))

-- Constants.
lex:add_rule('constant', lex:tag(lexer.CONSTANT_BUILTIN, lex:word_match(lexer.CONSTANT_BUILTIN)))

-- Types: the named primitives, and iN / uN for any N.
local int_type = S('iu') * lexer.digit^1 * -(lexer.alnum + '_')
lex:add_rule('type', lex:tag(lexer.TYPE, lex:word_match(lexer.TYPE) + int_type))

-- Builtins: @ and any name, so new ones need no list; @"..." is an identifier.
lex:add_rule('builtin', lex:tag(lexer.IDENTIFIER, '@' * lexer.range('"', true)) +
	lex:tag(lexer.FUNCTION_BUILTIN, '@' * lexer.word))

-- Functions: a name before ( (fn foo(, foo(), and a method after a dot.
local func = lex:tag(lexer.FUNCTION, lexer.word)
local method = lpeg.B('.') * lex:tag(lexer.FUNCTION_METHOD, lexer.word)
lex:add_rule('function', (method + func) * #(lexer.space^0 * '('))

-- Identifiers.
lex:add_rule('identifier', lex:tag(lexer.IDENTIFIER, lexer.word))

-- Strings: "...", 'c', and \\ multiline string lines.
local dq_str = lexer.range('"', true)
local sq_str = lexer.range("'", true)
local ml_str = lexer.to_eol('\\\\')
lex:add_rule('string', lex:tag(lexer.STRING, dq_str + sq_str + ml_str))

-- Comments: //, and the /// and //! doc comments.
lex:add_rule('comment', lex:tag(lexer.COMMENT, lexer.to_eol('//')))

-- Numbers: 0x 0o 0b, decimal and float, all with _ separators. Zig numbers
-- start with a digit, so the .10 of 0..10 is not a float.
local prefixed = '0' * S('xob') * (lexer.xdigit + '_')^1
lex:add_rule('number', lex:tag(lexer.NUMBER, #lexer.digit * (prefixed + lexer.number_('_'))))

-- Operators.
lex:add_rule('operator', lex:tag(lexer.OPERATOR, S('+-*/%&|^<>=!~:;.,?()[]{}')))

-- Fold points.
lex:add_fold_point(lexer.OPERATOR, '{', '}')

-- Word lists.
lex:set_word_list(lexer.KEYWORD, {
	'addrspace', 'align', 'allowzero', 'and', 'anyframe', 'anytype', 'asm', 'break', 'callconv',
	'catch', 'comptime', 'const', 'continue', 'defer', 'else', 'enum', 'errdefer', 'error',
	'export', 'extern', 'fn', 'for', 'if', 'inline', 'linksection', 'noalias', 'noinline',
	'nosuspend', 'opaque', 'or', 'orelse', 'packed', 'pub', 'resume', 'return', 'struct',
	'suspend', 'switch', 'test', 'threadlocal', 'try', 'union', 'unreachable', 'var', 'volatile',
	'while'
})

lex:set_word_list(lexer.CONSTANT_BUILTIN, 'true false null undefined')

lex:set_word_list(lexer.TYPE, {
	'anyerror', 'anyopaque', 'bool', 'c_char', 'c_int', 'c_long', 'c_longdouble', 'c_longlong',
	'c_short', 'c_uint', 'c_ulong', 'c_ulonglong', 'c_ushort', 'comptime_float', 'comptime_int',
	'f16', 'f32', 'f64', 'f80', 'f128', 'isize', 'noreturn', 'type', 'usize', 'void'
})

lexer.property['scintillua.comment'] = '//'

return lex
