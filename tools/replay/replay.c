/* Replay one file of PARI's own test suite through the bridge, without R.
 *
 *   replay <seconds> <file>...
 *
 * Prints what `gp -q --test` would print for the files read one after the
 * other, so that the output can be compared with upstream's src/test/32. Line
 * reading, metacommands and history are the library's own (gplib.c); the loop
 * below is gp_main_loop() and init_test() of src/gp/gp.c, with every line
 * entered through zp_run(). Ends with status 124 after the time limit. */
#include "../../src/bridge.h"

#ifdef _WIN32
#  include <windows.h>
#  include <fcntl.h>
#  include <io.h>
#else
#  include <unistd.h>
#endif

#include "pari.h"
#include "paripriv.h"

static FILE *input;
static filtre_t filter;
static int more = 1;

int whatnow(PariOUT *out, const char *s, int silent); /* corpus/whatnow.c */

static void gp_only(void) { pari_err(e_MISC, "this needs the gp program"); }
static void gp_quit_(long code) { fflush(stdout); exit((int)code); }
static void whatnow0(char *s) { (void)whatnow(pariOut, s, 0); }

/* gp's own functions: src/gp/gp_init.h. */
static entree functions_gp[] = {
  {"dbg_down",0,(void*)gp_only,1,"vD1,L,",""},
  {"dbg_err",0,(void*)gp_only,1,"",""},
  {"dbg_up",0,(void*)gp_only,1,"vD1,L,",""},
  {"quit",0,(void*)gp_quit_,2,"vD0,L,",""},
  {"whatnow",0,(void*)whatnow0,2,"vr",""},
  {NULL,0,NULL,0,NULL,NULL}
};

static int never(void) { return 0; }
static void
show_history(long n) { init_linewrap(76); gen_output(pari_get_hist(n)); }
static void
before_recovery(long numerr)
{ (void)numerr; out_puts(pariErr, "\n"); pariErr->flush(); }

static void
one_line(void *data)
{
  const char *s;
  GEN z;
  long t, r;
  (void)data;
  /* An error makes PARI forget its input file. */
  if (!pari_infile) pari_infile = input;
  if (!gp_read_line(&filter, NULL))
  {
    /* the end of a file opened by \r or read(), or of the input */
    if (popinfile()) more = 0;
    return;
  }
  s = ((Buffer*)filter.buf)->buf;
  timer_start(GP_DATA->T);
  walltimer_start(GP_DATA->Tw);
  pari_set_last_newline(1);
  if (gp_meta(s, 1)) return;
  z = closure_evalres(pari_compile_str(s));
  t = timer_delay(GP_DATA->T);
  r = walltimer_delay(GP_DATA->Tw);
  if (!pari_last_was_newline()) pari_putc('\n');
  if (GP_DATA->simplify) z = simplify_shallow(z);
  pari_add_hist(z, t, r);
  if (z != gnil && s[strlen(s)-1] != ';')
    gp_display_hist(GP_DATA->hist->total);
}

static int seconds;
#ifdef _WIN32
static DWORD WINAPI
watchdog(LPVOID arg)
{ (void)arg; Sleep(1000 * (DWORD)seconds); ExitProcess(124); return 0; }
#else
static void expired(int sig) { (void)sig; _exit(124); }
#endif

int
main(int argc, char **argv)
{
  int i;
  if (argc < 3) { fprintf(stderr, "usage: replay seconds file...\n"); return 2; }
  seconds = atoi(argv[1]);
#ifdef _WIN32
  CreateThread(NULL, 0, watchdog, NULL, 0, NULL);
  _setmode(_fileno(stdout), _O_BINARY);
#else
  signal(SIGALRM, expired); alarm((unsigned)seconds);
#endif
  if (zp_start(8000000, 0) != ZP_OK)
  { fprintf(stderr, "PARI did not start: %s\n", zp_error_message()); return 2; }
  /* init_test() */
  pari_outfile = pari_errfile = stdout;
  GP_DATA->flags |= gpd_QUIET | gpd_TEST;
  DEBUGMEM = 1; /* as in gp */
  disable_color = 1;
  init_linewrap(76);
  cb_pari_display_hist = show_history;
  cb_pari_is_interactive = never;
  cb_pari_err_handle = pari_err_display; /* print errors, as gp does */
  cb_pari_pre_recover = before_recovery;
  cb_pari_whatnow = whatnow;
  pari_add_module(functions_gp);
  for (i = 2; i < argc; i++)
  {
    input = fopen(argv[i], "r");
    if (!input) { fprintf(stderr, "cannot read %s\n", argv[i]); return 2; }
    more = 1; pari_infile = input;
    (void)filtered_buffer(&filter);
    while (more)
      if (zp_run(one_line, NULL) != ZP_OK)
        kill_buffers_upto((Buffer*)filter.buf);
    pop_buffer();
    fclose(input); pari_infile = NULL;
  }
  fflush(stdout);
  zp_stop();
  return 0;
}
