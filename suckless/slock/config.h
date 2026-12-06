/* slock 1.7 config.def.h, with one delta: a white screen while locked, black while
 * a password is typed, white again after a wrong one */

/* user and group to drop privileges to */
static const char *user  = "nobody";
static const char *group = "nogroup";

static const char *colorname[NUMCOLS] = {
	[INIT] =   "#ffffff",   /* after initialization */
	[INPUT] =  "#000000",   /* during input */
	[FAILED] = "#ffffff",   /* wrong password */
};

/* treat a cleared input like a wrong password (color) */
static const int failonclear = 1;
