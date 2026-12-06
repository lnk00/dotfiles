-- Odin LPeg lexer for vis (Scintillua v6 style, after vis's go.lua). vis has
-- none of its own; home/vis.nix installs this as ~/.config/vis/lexers/odin.lua.

local lexer = lexer
local P, S = lpeg.P, lpeg.S

local lex = lexer.new(...)

-- Keywords.
lex:add_rule('keyword', lex:tag(lexer.KEYWORD, lex:word_match(lexer.KEYWORD)))

-- Constants.
lex:add_rule('constant', lex:tag(lexer.CONSTANT_BUILTIN, lex:word_match(lexer.CONSTANT_BUILTIN)))

-- Types.
lex:add_rule('type', lex:tag(lexer.TYPE, lex:word_match(lexer.TYPE)))

-- Built-in procedures.
lex:add_rule('function', -lpeg.B('.') *
	lex:tag(lexer.FUNCTION_BUILTIN, lex:word_match(lexer.FUNCTION_BUILTIN)) *
	#(lexer.space^0 * '('))

-- Identifiers.
lex:add_rule('identifier', lex:tag(lexer.IDENTIFIER, lexer.word))

-- Strings: "interpreted", `raw`, 'r'unes.
local dq_str = lexer.range('"', true)
local raw_str = lexer.range('`', false, false)
local rune = lexer.range("'", true)
lex:add_rule('string', lex:tag(lexer.STRING, dq_str + raw_str + rune))

-- Comments; block comments nest.
local line_comment = lexer.to_eol('//')
local block_comment = lexer.range('/*', '*/', false, false, true)
lex:add_rule('comment', lex:tag(lexer.COMMENT, line_comment + block_comment))

-- Numbers, with _ separators and the imaginary/quaternion suffixes.
local digits = (lexer.alnum + '_')^1
local number = lexer.number + (lexer.digit * digits * ('.' * digits)^-1)
lex:add_rule('number', lex:tag(lexer.NUMBER, number * S('ijk')^-1))

-- Directives (#load, #partial, #force_inline...) and attributes (@(...), @private).
lex:add_rule('directive', lex:tag(lexer.PREPROCESSOR, '#' * lexer.word))
lex:add_rule('attribute', lex:tag(lexer.ATTRIBUTE, '@' * (lexer.range('(', ')') + lexer.word)))

-- Operators.
lex:add_rule('operator', lex:tag(lexer.OPERATOR, S('+-*/%&|^<>=!~:;.,()[]{}?$')))

-- Fold points.
lex:add_fold_point(lexer.OPERATOR, '{', '}')
lex:add_fold_point(lexer.COMMENT, '/*', '*/')

-- Word lists.
lex:set_word_list(lexer.KEYWORD, {
	'asm', 'auto_cast', 'bit_field', 'bit_set', 'break', 'case', 'cast', 'context', 'continue',
	'defer', 'distinct', 'do', 'dynamic', 'else', 'enum', 'fallthrough', 'for', 'foreign', 'if',
	'import', 'in', 'map', 'matrix', 'not_in', 'or_break', 'or_continue', 'or_else', 'or_return',
	'package', 'proc', 'return', 'struct', 'switch', 'transmute', 'typeid', 'union', 'using',
	'when', 'where'
})

lex:set_word_list(lexer.CONSTANT_BUILTIN, 'true false nil')

lex:set_word_list(lexer.TYPE, {
	'any', 'b8', 'b16', 'b32', 'b64', 'bool', 'byte', 'complex32', 'complex64', 'complex128',
	'cstring', 'f16', 'f16be', 'f16le', 'f32', 'f32be', 'f32le', 'f64', 'f64be', 'f64le', 'i8',
	'i16', 'i16be', 'i16le', 'i32', 'i32be', 'i32le', 'i64', 'i64be', 'i64le', 'i128', 'i128be',
	'i128le', 'int', 'quaternion64', 'quaternion128', 'quaternion256', 'rawptr', 'rune', 'string',
	'u8', 'u16', 'u16be', 'u16le', 'u32', 'u32be', 'u32le', 'u64', 'u64be', 'u64le', 'u128',
	'u128be', 'u128le', 'uint', 'uintptr'
})

lex:set_word_list(lexer.FUNCTION_BUILTIN, {
	'abs', 'align_of', 'append', 'assert', 'cap', 'clamp', 'clear', 'complex', 'conj', 'copy',
	'delete', 'expand_values', 'free', 'imag', 'jmag', 'kmag', 'len', 'make', 'max', 'min', 'new',
	'offset_of', 'panic', 'quaternion', 'raw_data', 'real', 'reserve', 'resize', 'size_of',
	'soa_unzip', 'soa_zip', 'swizzle', 'type_info_of', 'type_of', 'typeid_of', 'unreachable'
})

lexer.property['scintillua.comment'] = '//'

return lex
