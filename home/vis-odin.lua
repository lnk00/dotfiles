-- Odin LPeg lexer for vis (Scintillua v6 style, after vis's go.lua); vis has
-- none of its own. Word lists from Odin dev-2026-11: core/odin/tokenizer/token.odin
-- (keywords), base/builtin/builtin.odin (types, procedures) and the @builtin
-- procedures of base/runtime (without their per-type variants).

local lexer = lexer
local P, S = lpeg.P, lpeg.S

local lex = lexer.new(...)

-- Keywords.
lex:add_rule('keyword', lex:tag(lexer.KEYWORD, lex:word_match(lexer.KEYWORD)))

-- Constants: true, false, nil, and --- (leave uninitialised).
lex:add_rule('constant', lex:tag(lexer.CONSTANT_BUILTIN,
	lex:word_match(lexer.CONSTANT_BUILTIN) + '---'))

-- context, the implicit value every Odin procedure gets.
lex:add_rule('context', lex:tag(lexer.VARIABLE_BUILTIN, lex:word_match(lexer.VARIABLE_BUILTIN)))

-- Types.
lex:add_rule('type', lex:tag(lexer.TYPE, lex:word_match(lexer.TYPE)))

-- Built-in procedures, when called.
lex:add_rule('builtin', -lpeg.B('.') *
	lex:tag(lexer.FUNCTION_BUILTIN, lex:word_match(lexer.FUNCTION_BUILTIN)) *
	#(lexer.space^0 * '('))

-- Declarations: the name in foo :: proc, foo :: #force_inline proc, Foo :: struct.
local decl = lexer.space^0 * '::' * lexer.space^0 * ('#' * lexer.word * lexer.space^1)^0
local proc_decl = lex:tag(lexer.FUNCTION, lexer.word) * #(decl * 'proc' * -(lexer.alnum + '_'))
local type_decl = lex:tag(lexer.CLASS, lexer.word) *
	#(decl * lexer.word_match('struct union enum bit_set bit_field distinct'))
lex:add_rule('declaration', proc_decl + type_decl)

-- Calls: a name before (, and a procedure after a dot (fmt.println).
local func = lex:tag(lexer.FUNCTION, lexer.word)
local method = lpeg.B('.') * lex:tag(lexer.FUNCTION_METHOD, lexer.word)
lex:add_rule('function', (method + func) * #(lexer.space^0 * '('))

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

-- Numbers: 0b 0o 0d 0z 0x 0h, decimal and float, _ separators, then the
-- imaginary and quaternion suffixes.
local prefixed = '0' * S('bodzxh') * (lexer.xdigit + '_')^1
lex:add_rule('number', lex:tag(lexer.NUMBER, (prefixed + lexer.number_('_')) * S('ijk')^-1))

-- Directives (#partial, #load, #+build) and attributes (@(require_results), @private).
lex:add_rule('directive', lex:tag(lexer.PREPROCESSOR, '#' * P('+')^-1 * lexer.word))
lex:add_rule('attribute', lex:tag(lexer.ANNOTATION,
	'@' * (lexer.range('(', ')', false, false, true) + lexer.word)))

-- Operators.
lex:add_rule('operator', lex:tag(lexer.OPERATOR, S('+-*/%&|^<>=!~:;.,()[]{}?$')))

-- Fold points.
lex:add_fold_point(lexer.OPERATOR, '{', '}')
lex:add_fold_point(lexer.COMMENT, '/*', '*/')

-- Word lists.
lex:set_word_list(lexer.KEYWORD, {
	'asm', 'auto_cast', 'bit_field', 'bit_set', 'break', 'case', 'cast', 'continue', 'defer',
	'distinct', 'do', 'dynamic', 'else', 'enum', 'fallthrough', 'for', 'foreign', 'if', 'import',
	'in', 'map', 'matrix', 'not_in', 'or_break', 'or_continue', 'or_else', 'or_return', 'package',
	'proc', 'return', 'struct', 'switch', 'transmute', 'typeid', 'union', 'using', 'when', 'where'
})

lex:set_word_list(lexer.CONSTANT_BUILTIN, 'true false nil')

lex:set_word_list(lexer.VARIABLE_BUILTIN, 'context')

lex:set_word_list(lexer.TYPE, {
	'any', 'b8', 'b16', 'b32', 'b64', 'bool', 'byte', 'complex32', 'complex64', 'complex128',
	'cstring', 'f16', 'f16be', 'f16le', 'f32', 'f32be', 'f32le', 'f64', 'f64be', 'f64le', 'i8',
	'i16', 'i16be', 'i16le', 'i32', 'i32be', 'i32le', 'i64', 'i64be', 'i64le', 'i128', 'i128be',
	'i128le', 'int', 'quaternion64', 'quaternion128', 'quaternion256', 'rawptr', 'rune', 'string',
	'u8', 'u16', 'u16be', 'u16le', 'u32', 'u32be', 'u32le', 'u64', 'u64be', 'u64le', 'u128',
	'u128be', 'u128le', 'uint', 'uintptr'
})

lex:set_word_list(lexer.FUNCTION_BUILTIN, {
	-- base/builtin
	'abs', 'align_of', 'cap', 'clamp', 'complex', 'compress_values', 'conj', 'expand_values',
	'imag', 'jmag', 'kmag', 'len', 'max', 'min', 'offset_of', 'offset_of_by_string',
	'offset_of_member', 'offset_of_selector', 'quaternion', 'raw_data', 'real', 'size_of',
	'soa_unzip', 'soa_zip', 'swizzle', 'type_info_of', 'type_of', 'typeid_of', 'unreachable',
	-- base/runtime
	'append', 'append_nothing', 'append_soa', 'assert', 'assert_contextless', 'assign_at', 'card',
	'clear', 'container_of', 'copy', 'delete', 'ensure', 'ensure_contextless', 'free', 'free_all',
	'init_global_temporary_allocator', 'inject_at', 'make', 'make_soa', 'mem_free',
	'mem_free_all', 'new', 'new_clone', 'non_zero_append', 'non_zero_make', 'non_zero_reserve',
	'non_zero_resize', 'ordered_remove', 'panic', 'panic_contextless', 'pop', 'pop_front',
	'pop_front_safe', 'pop_safe', 'remove_range', 'reserve', 'resize', 'shrink', 'unimplemented',
	'unimplemented_contextless', 'unordered_remove'
})

lexer.property['scintillua.comment'] = '//'

return lex
