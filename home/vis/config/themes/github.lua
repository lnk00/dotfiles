-- GitHub Light for vis: the colours of the classic github.com / "GitHub Light"
-- syntax theme (Primer v1), the same palette as alacritty-theme's github_light.
-- Text and background stay the terminal's own (STYLE_DEFAULT is empty).
local lexers = vis.lexers

local c = {
	fg      = '#24292e',
	gray6   = '#586069',
	gray5   = '#6a737d',
	gray4   = '#959da5',
	gray3   = '#d1d5da',
	gray2   = '#e1e4e8',
	gray1   = '#f6f8fa',
	red     = '#d73a49',
	darkred = '#b31d28',
	blue    = '#005cc5',
	navy    = '#032f62',
	purple  = '#6f42c1',
	green   = '#22863a',
	orange  = '#e36209',
	select  = '#c8e1ff',
	cursor  = '#044289',
	cursor2 = '#79b8ff',
}

local function fore(color, attr) return 'fore:' .. color .. (attr and ',' .. attr or '') end

lexers.STYLE_DEFAULT = ''
lexers.STYLE_NOTHING = ''
lexers.STYLE_WHITESPACE = ''
lexers.STYLE_IDENTIFIER = ''
lexers.STYLE_OPERATOR = ''   -- GitHub leaves brackets and punctuation plain

lexers.STYLE_COMMENT = fore(c.gray5)
lexers.STYLE_KEYWORD = fore(c.red)
lexers.STYLE_KEYWORD_SOFT = fore(c.red)
lexers.STYLE_PREPROCESSOR = fore(c.red)
lexers.STYLE_TYPE = fore(c.red)
lexers.STYLE_STRING = fore(c.navy)
lexers.STYLE_STRING_LONGSTRING = fore(c.navy)
lexers.STYLE_REGEX = fore(c.navy)
lexers.STYLE_NUMBER = fore(c.blue)
lexers.STYLE_CONSTANT = fore(c.blue)
lexers.STYLE_CONSTANT_BUILTIN = fore(c.blue)
lexers.STYLE_FUNCTION = fore(c.purple)
lexers.STYLE_FUNCTION_METHOD = fore(c.purple)
lexers.STYLE_FUNCTION_BUILTIN = fore(c.blue)
lexers.STYLE_FUNCTION_BUILTIN_SPECIAL = fore(c.blue)
lexers.STYLE_DEFINITION = fore(c.purple)
lexers.STYLE_CLASS = fore(c.purple)
lexers.STYLE_ANNOTATION = fore(c.purple)
lexers.STYLE_VARIABLE = fore(c.orange)
lexers.STYLE_VARIABLE_BUILTIN = fore(c.blue)
lexers.STYLE_LABEL = fore(c.orange)
lexers.STYLE_ATTRIBUTE = fore(c.purple)
lexers.STYLE_TAG = fore(c.green)
lexers.STYLE_EMBEDDED = 'back:' .. c.gray1
lexers.STYLE_ERROR = fore(c.darkred, 'italics')

-- editor
lexers.STYLE_LINENUMBER = fore(c.gray4)
lexers.STYLE_LINENUMBER_CURSOR = fore(c.fg)
lexers.STYLE_CURSOR = 'fore:' .. c.fg .. ',back:' .. c.cursor2 .. ',keep_attribute'
lexers.STYLE_CURSOR_PRIMARY = 'fore:#ffffff,back:' .. c.cursor .. ',keep_attribute'
lexers.STYLE_CURSOR_LINE = 'back:' .. c.gray1 .. ',keep_attribute'
lexers.STYLE_COLOR_COLUMN = 'back:' .. c.gray1
lexers.STYLE_SELECTION = 'back:' .. c.select .. ',keep_attribute'
lexers.STYLE_STATUS = 'fore:' .. c.gray6 .. ',back:' .. c.gray1
lexers.STYLE_STATUS_FOCUSED = 'fore:' .. c.fg .. ',back:' .. c.gray2 .. ',bold'
lexers.STYLE_SEPARATOR = fore(c.gray2)
lexers.STYLE_INFO = 'bold'
lexers.STYLE_EOF = fore(c.gray3)

-- diff, commit messages
lexers.STYLE_ADDITION = 'fore:' .. c.green .. ',back:#f0fff4'
lexers.STYLE_DELETION = 'fore:' .. c.darkred .. ',back:#ffeef0'
lexers.STYLE_CHANGE = 'fore:' .. c.orange .. ',back:#ffebda'

-- markdown
lexers.STYLE_HEADING = fore(c.blue, 'bold')
for i = 1, 6 do lexers['STYLE_HEADING_H' .. i] = lexers.STYLE_HEADING end
lexers.STYLE_BOLD = 'bold'
lexers.STYLE_ITALIC = 'italics'
lexers.STYLE_CODE = fore(c.blue)
lexers.STYLE_LIST = fore(c.orange)
lexers.STYLE_LINK = fore(c.navy, 'underlined')
lexers.STYLE_REFERENCE = fore(c.navy)
lexers.STYLE_HR = fore(c.gray4)

-- html, css
lexers.STYLE_TAG_DOCTYPE = lexers.STYLE_TAG
lexers.STYLE_TAG_SINGLE = lexers.STYLE_TAG
lexers.STYLE_TAG_UNKNOWN = fore(c.green, 'italics')
lexers.STYLE_ATTRIBUTE_UNKNOWN = fore(c.purple, 'italics')
lexers.STYLE_PROPERTY = fore(c.blue)
