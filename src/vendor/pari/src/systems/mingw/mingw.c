/* Copyright (C) 2009  The PARI group.

This file is part of the PARI/GP package.

PARI/GP is free software; you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation; either version 2 of the License, or (at your option) any later
version. It is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY WHATSOEVER.

Check the License for details. You should have received a copy of it, along
with the package; see the file 'COPYING'. If not, write to the Free Software
Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA. */

/* Originally written by Vasili Burdo */

#include "pwinver.h"
#include <windows.h>
#include <stdio.h>
#include "mingw.h"

static const char * pariwin32_basedir = NULL;

const char*
win32_basedir(void)
{
  if (!pariwin32_basedir)
  {
    char basedir[1024];
    char* slash;
    GetModuleFileNameA(0, basedir, sizeof(basedir) );
    slash = strrchr(basedir, '\\');
    if (slash) slash[1] = 0;
    pariwin32_basedir = strdup(basedir);
  }
  return pariwin32_basedir;
}

char*
win32_datadir(void)
{
  char datadir[1029];
  const char * basedir = win32_basedir();
  snprintf(datadir, sizeof(datadir), "%sdata", basedir);
  return strdup(datadir);
}

/* f is never a console: PARI's standard streams are the host's */
void
win32_ansi_fputs(const char* s, void* f) { fputs(s,f); }

int
win32_terminal_width(void)
{
  CONSOLE_SCREEN_BUFFER_INFO sbi;
  if (!GetConsoleScreenBufferInfo(GetStdHandle(STD_OUTPUT_HANDLE), &sbi))
    return 0;
  return sbi.srWindow.Right - sbi.srWindow.Left + 1;
}

int
win32_terminal_height(void)
{
  CONSOLE_SCREEN_BUFFER_INFO sbi;
  if (!GetConsoleScreenBufferInfo(GetStdHandle(STD_OUTPUT_HANDLE), &sbi))
    return 0;
  return sbi.srWindow.Bottom - sbi.srWindow.Top + 1;
}

void
win32_set_codepage(void)
{
  SetConsoleCP( GetACP() );
  SetConsoleOutputCP( GetACP() );
}

/* PARI's stack: size bytes of address space, and the part of it in use */
void *
win32_stack_reserve(size_t size)
{ return VirtualAlloc(NULL, size, MEM_RESERVE, PAGE_NOACCESS); }

int
win32_stack_commit(void *from, size_t size)
{ return VirtualAlloc(from, size, MEM_COMMIT, PAGE_READWRITE) != NULL; }

int
win32_stack_decommit(void *from, size_t size)
{ return VirtualFree(from, size, MEM_DECOMMIT) != 0; }

void
win32_stack_release(void *s) { (void)VirtualFree(s, 0, MEM_RELEASE); }

extern volatile int win32ctrlc;
extern int win32alrm;
static HANDLE hTimerQueue = NULL;

static void CALLBACK
win32_cb_alarm(void *lpParam, BOOLEAN TimerOrWaitFired)
{
  (void) lpParam; (void) TimerOrWaitFired;
  win32ctrlc++;
  win32alrm = 1;
}

void
win32_alarm(unsigned int s)
{
  if (hTimerQueue)
  {
    HANDLE oldhTimerQueue = hTimerQueue;
    hTimerQueue = NULL;
    DeleteTimerQueue(oldhTimerQueue);
  }
  if (s)
  {
    void *arg = NULL;
    HANDLE hTimer = NULL;
    hTimerQueue = CreateTimerQueue();
    CreateTimerQueueTimer( &hTimer, hTimerQueue,
        (WAITORTIMERCALLBACK)win32_cb_alarm, &arg, s*1000, 0, 0);
  }
}

#define WIN32_FILETIME_PER_MILLISECOND  10000

long
win32_timer(void)
{
  FILETIME lpCreation, lpExit, lpKernel, lpUser;
  LARGE_INTEGER time;
  GetProcessTimes(
    GetCurrentProcess(),
    &lpCreation, &lpExit, &lpKernel, &lpUser
    );
  time.HighPart = lpUser.dwHighDateTime;
  time.LowPart = lpUser.dwLowDateTime;
  time.QuadPart /= WIN32_FILETIME_PER_MILLISECOND;
  return time.LowPart;
}

long
win32_nbthreads(void)
{
  SYSTEM_INFO system_info;
  GetSystemInfo(&system_info);
  return system_info.dwNumberOfProcessors;
}
