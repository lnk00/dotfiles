/* dmenu 5.4 config.def.h, with two deltas: black text on white, the selected item
 * inverted (dwm passes its own colours on the command line for Super+p; these are
 * for dmenu run by anything else: the menus, clipmenu, st's Alt+u), and dmenu at
 * the bottom of the screen, over dwm's bar. borderpx comes from
 * dmenu-barborder.diff (ours): a 2px line along the top of dmenu, as on dwm's bar
 * (dwm's borderpx), in the text colour */

/* See LICENSE file for copyright and license details. */
/* Default settings; can be overriden by command line. */

static int topbar = 0;                      /* -b  option; if 0, dmenu appears at bottom     */
static const unsigned int borderpx = 2;     /* the line between dmenu and the windows */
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
