/* dmenu 5.4 config.def.h, with one delta: black text on white, the selected item
 * inverted. dwm passes its own colours on the command line (Super+p); these are
 * for dmenu run by anything else (surf's Ctrl+g, tabbed's Ctrl+`) */

/* See LICENSE file for copyright and license details. */
/* Default settings; can be overriden by command line. */

static int topbar = 1;                      /* -b  option; if 0, dmenu appears at bottom     */
/* -fn option overrides fonts[0]; default X11 font or font set */
static const char *fonts[] = {
	"monospace:size=10"
};
static const char *prompt      = NULL;      /* -p  option; prompt to the left of input field */
static const char *colors[SchemeLast][2] = {
	/*     fg         bg       */
	[SchemeNorm] = { "#000000", "#ffffff" },
	[SchemeSel] = { "#ffffff", "#000000" },
	[SchemeOut] = { "#ffffff", "#000000" },
};
/* -l option; if nonzero, dmenu uses vertical list with given number of lines */
static unsigned int lines      = 0;

/*
 * Characters not considered part of a word while deleting words
 * for example: " /?\"&[]"
 */
static const char worddelimiters[] = " ";
