/* Copyright (C) 2000  The PARI group.

This file is part of the PARI/GP package.

PARI/GP is free software; you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation; either version 2 of the License, or (at your option) any later
version. It is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY WHATSOEVER.

Check the License for details. You should have received a copy of it, along
with the package; see the file 'COPYING'. If not, write to the Free Software
Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA. */

/*************************************************************************/
/*                                                                       */
/*                 Declarations specific to the analyzer                 */
/*                                                                       */
/*************************************************************************/
BEGINEXTERN
/* functions */
void   changevalue(entree *ep, GEN val);
void   freeep(entree *ep);
void   pari_fill_hashtable(entree **table, ulong mask, entree *ep);

void compile_err(const char *msg, const char *str);
void compile_varerr(const char *str);

#ifdef STACK_CHECK
extern THREAD void *PARI_stack_limit;
/* Where the C stack is now. The address of the local variable x will not do
 * under AddressSanitizer, which may keep x elsewhere. */
#ifdef __GNUC__
#  define PARI_STACK_TOP(x) __builtin_frame_address(0)
#else
#  define PARI_STACK_TOP(x) ((void*)&(x))
#endif
/* For the functions that recurse over the components of a value. A value that
 * is copied to the heap must leave room for functions with larger frames. */
extern THREAD void *PARI_copy_limit;
#  define PARI_CHECK_DEPTH_(x, limit) do {\
  if (limit && PARI_STACK_TOP(x) <= limit)\
    pari_err(e_MISC, "value nested too deeply"); } while (0)
#else
#  define PARI_CHECK_DEPTH_(x, limit) ((void)0)
#endif
#define PARI_CHECK_DEPTH(x) PARI_CHECK_DEPTH_(x, PARI_stack_limit)
#define PARI_CHECK_COPY(x) PARI_CHECK_DEPTH_(x, PARI_copy_limit)

extern entree  **varentries;

struct node_loc
{
  const char *start,*end;
};

union token_value { long val; };

int pari_lex(union token_value *yylval, struct node_loc *yylloc, char **lex);
int pari_parse(char **lex);
entree* fetch_entry_raw(const char *s, long len);
entree* fetch_entry(const char *s);
void optimizenode(long n);
void push_frame(GEN C, long lpc, long flag);
GEN  gp_closure(long n);
long eval_mnemonic(GEN str, const char *tmplate);

ENDEXTERN
