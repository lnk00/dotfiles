/* See LICENSE file for copyright and license details. */

/* dwm 6.8 config.def.h, with these deltas only:
 * - MODKEY is Super (Mod4Mask), not Alt: Alt+b/d/f/h/l/t are readline's keys in bash
 * - MODKEY+Shift+w opens the browser, Firefox (like MODKEY+Shift+Return, the
 *   terminal)
 * - black and white on grey: the bar and dmenu are black text on white, only the
 *   selected tag inverted. Only the focused window has a black border: the others'
 *   is the root window's teal (col_gray2, the xsetroot colour in
 *   home/xinit.nix), so it vanishes into the gaps (the col_* names are stock, their
 *   values are not)
 * - colorbar (dwm-colorbar-rebased.diff) splits the bar's colours, so the window
 *   title stays black on white instead of taking SchemeSel
 * - fullgaps (dwm-fullgaps-6.4.diff): 12px between windows and around the screen
 *   edge, MODKEY+minus / MODKEY+equal / MODKEY+Shift+equal shrink, grow, zero them;
 *   resizehints = 0 so terminals fill their tile and every gap stays exactly 12px
 * - the bar at the bottom of the screen (topbar = 0)
 * - barborder (dwm-barborder.diff, ours): a borderpx line between the bar and the
 *   windows; the bar grows by borderpx for it, so its text stays centred
 * - cfacts (dwm-cfacts-rebased.diff): MODKEY+Shift+l / MODKEY+Shift+h make the focused
 *   window taller / shorter within its column, so h/l always resize (MODKEY+h/l the
 *   widths) and j/k always move the focus; MODKEY+Shift+o gives it back its even
 *   share
 * - MODKEY+v picks from the clipboard history (clipmenu, home/menus.nix)
 * - MODKEY+Shift+p copies a Bitwarden password or code (home/passwords.nix)
 * - MODKEY+w starts or stops a hands-free voxtype take. MODKEY+r is held to talk:
 *   voxtype reads it from the keyboard itself, and it's grabbed here with no
 *   action only so the r never reaches the focused window (home/voxtype.nix)
 * - MODKEY+s / MODKEY+Shift+s take a screenshot of the screen / a region
 *   (screenshot is home/screenshot.nix)
 */

/* appearance */
static const unsigned int borderpx  = 2;        /* border pixel of windows */
static const unsigned int gappx     = 12;       /* gaps between windows */
static const unsigned int snap      = 32;       /* snap pixel */
static const int showbar            = 1;        /* 0 means no bar */
static const int topbar             = 0;        /* 0 means bottom bar */
static const char *fonts[]          = { "monospace:size=10" };
static const char dmenufont[]       = "monospace:size=10";
static const char col_gray1[]       = "#ffffff";
static const char col_gray2[]       = "#008080"; /* the root window's teal (home/xinit.nix) */
static const char col_gray3[]       = "#000000";
static const char col_gray4[]       = "#ffffff";
static const char col_cyan[]        = "#000000";
static const char *colors[][3]      = {
	/*               fg         bg         border   */
	[SchemeNorm] = { col_gray3, col_gray1, col_gray2 },
	[SchemeSel]  = { col_gray4, col_cyan,  col_cyan  },
	/* colorbar: fg, bg, and a border that's unused but can't be empty */
	[SchemeStatus]   = { col_gray3, col_gray1, col_gray2 }, /* status text, right */
	[SchemeTagsSel]  = { col_gray4, col_cyan,  col_cyan  }, /* selected tag */
	[SchemeTagsNorm] = { col_gray3, col_gray1, col_gray2 }, /* other tags, layout */
	[SchemeInfoSel]  = { col_gray3, col_gray1, col_gray2 }, /* focused window title */
	[SchemeInfoNorm] = { col_gray3, col_gray1, col_gray2 }, /* title, other monitors */
};

/* tagging */
static const char *tags[] = { "1", "2", "3", "4", "5", "6", "7", "8", "9" };

static const Rule rules[] = {
	/* xprop(1):
	 *	WM_CLASS(STRING) = instance, class
	 *	WM_NAME(STRING) = title
	 */
	/* class      instance    title       tags mask     isfloating   monitor */
	{ "Gimp",     NULL,       NULL,       0,            1,           -1 },
	{ "Firefox",  NULL,       NULL,       1 << 8,       0,           -1 },
};

/* layout(s) */
static const float mfact     = 0.55; /* factor of master area size [0.05..0.95] */
static const int nmaster     = 1;    /* number of clients in master area */
static const int resizehints = 0;    /* 1 means respect size hints in tiled resizals */
static const int lockfullscreen = 1; /* 1 will force focus on the fullscreen window */
static const int refreshrate = 120;  /* refresh rate (per second) for client move/resize */

static const Layout layouts[] = {
	/* symbol     arrange function */
	{ "[]=",      tile },    /* first entry is default */
	{ "><>",      NULL },    /* no layout function means floating behavior */
	{ "[M]",      monocle },
};

/* key definitions */
#define MODKEY Mod4Mask
#define TAGKEYS(KEY,TAG) \
	{ MODKEY,                       KEY,      view,           {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask,           KEY,      toggleview,     {.ui = 1 << TAG} }, \
	{ MODKEY|ShiftMask,             KEY,      tag,            {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask|ShiftMask, KEY,      toggletag,      {.ui = 1 << TAG} },

/* helper for spawning shell commands in the pre dwm-5.0 fashion */
#define SHCMD(cmd) { .v = (const char*[]){ "/bin/sh", "-c", cmd, NULL } }

/* commands */
static char dmenumon[2] = "0"; /* component of dmenucmd, manipulated in spawn() */
static const char *dmenucmd[] = { "dmenu_run", "-m", dmenumon, "-fn", dmenufont, "-nb", col_gray1, "-nf", col_gray3, "-sb", col_cyan, "-sf", col_gray4, NULL };
static const char *termcmd[]  = { "st", NULL };
static const char *webcmd[]   = { "firefox", NULL };
static const char *shotcmd[]  = { "screenshot", "full", NULL };
static const char *rshotcmd[] = { "screenshot", "region", NULL };
static const char *clipcmd[]  = { "clipmenu", "-i", "-l", "15", "-p", "clipboard", NULL };
static const char *passcmd[]  = { "passwords", NULL };
static const char *voxcmd[]   = { "voxtype", "record", "toggle", NULL };

static const Key keys[] = {
	/* modifier                     key        function        argument */
	{ MODKEY,                       XK_p,      spawn,          {.v = dmenucmd } },
	{ MODKEY|ShiftMask,             XK_Return, spawn,          {.v = termcmd } },
	{ MODKEY|ShiftMask,             XK_w,      spawn,          {.v = webcmd } },
	{ MODKEY,                       XK_s,      spawn,          {.v = shotcmd } },
	{ MODKEY|ShiftMask,             XK_s,      spawn,          {.v = rshotcmd } },
	{ MODKEY,                       XK_v,      spawn,          {.v = clipcmd } },
	{ MODKEY|ShiftMask,             XK_p,      spawn,          {.v = passcmd } },
	{ MODKEY,                       XK_w,      spawn,          {.v = voxcmd } },
	{ MODKEY,                       XK_r,      NULL,           {0} },
	{ MODKEY,                       XK_b,      togglebar,      {0} },
	{ MODKEY,                       XK_j,      focusstack,     {.i = +1 } },
	{ MODKEY,                       XK_k,      focusstack,     {.i = -1 } },
	{ MODKEY,                       XK_i,      incnmaster,     {.i = +1 } },
	{ MODKEY,                       XK_d,      incnmaster,     {.i = -1 } },
	{ MODKEY,                       XK_h,      setmfact,       {.f = -0.05} },
	{ MODKEY,                       XK_l,      setmfact,       {.f = +0.05} },
	{ MODKEY|ShiftMask,             XK_l,      setcfact,       {.f = +0.25} },
	{ MODKEY|ShiftMask,             XK_h,      setcfact,       {.f = -0.25} },
	{ MODKEY|ShiftMask,             XK_o,      setcfact,       {.f =  0.00} },
	{ MODKEY,                       XK_Return, zoom,           {0} },
	{ MODKEY,                       XK_Tab,    view,           {0} },
	{ MODKEY|ShiftMask,             XK_c,      killclient,     {0} },
	{ MODKEY,                       XK_t,      setlayout,      {.v = &layouts[0]} },
	{ MODKEY,                       XK_f,      setlayout,      {.v = &layouts[1]} },
	{ MODKEY,                       XK_m,      setlayout,      {.v = &layouts[2]} },
	{ MODKEY,                       XK_space,  setlayout,      {0} },
	{ MODKEY|ShiftMask,             XK_space,  togglefloating, {0} },
	{ MODKEY,                       XK_0,      view,           {.ui = ~0 } },
	{ MODKEY|ShiftMask,             XK_0,      tag,            {.ui = ~0 } },
	{ MODKEY,                       XK_comma,  focusmon,       {.i = -1 } },
	{ MODKEY,                       XK_period, focusmon,       {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_comma,  tagmon,         {.i = -1 } },
	{ MODKEY|ShiftMask,             XK_period, tagmon,         {.i = +1 } },
	{ MODKEY,                       XK_minus,  setgaps,        {.i = -1 } },
	{ MODKEY,                       XK_equal,  setgaps,        {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_equal,  setgaps,        {.i = 0  } },
	TAGKEYS(                        XK_1,                      0)
	TAGKEYS(                        XK_2,                      1)
	TAGKEYS(                        XK_3,                      2)
	TAGKEYS(                        XK_4,                      3)
	TAGKEYS(                        XK_5,                      4)
	TAGKEYS(                        XK_6,                      5)
	TAGKEYS(                        XK_7,                      6)
	TAGKEYS(                        XK_8,                      7)
	TAGKEYS(                        XK_9,                      8)
	{ MODKEY|ShiftMask,             XK_q,      quit,           {0} },
};

/* button definitions */
/* click can be ClkTagBar, ClkLtSymbol, ClkStatusText, ClkWinTitle, ClkClientWin, or ClkRootWin */
static const Button buttons[] = {
	/* click                event mask      button          function        argument */
	{ ClkLtSymbol,          0,              Button1,        setlayout,      {0} },
	{ ClkLtSymbol,          0,              Button3,        setlayout,      {.v = &layouts[2]} },
	{ ClkWinTitle,          0,              Button2,        zoom,           {0} },
	{ ClkStatusText,        0,              Button2,        spawn,          {.v = termcmd } },
	{ ClkClientWin,         MODKEY,         Button1,        movemouse,      {0} },
	{ ClkClientWin,         MODKEY,         Button2,        togglefloating, {0} },
	{ ClkClientWin,         MODKEY,         Button3,        resizemouse,    {0} },
	{ ClkTagBar,            0,              Button1,        view,           {0} },
	{ ClkTagBar,            0,              Button3,        toggleview,     {0} },
	{ ClkTagBar,            MODKEY,         Button1,        tag,            {0} },
	{ ClkTagBar,            MODKEY,         Button3,        toggletag,      {0} },
};

