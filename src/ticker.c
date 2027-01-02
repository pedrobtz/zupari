/* See ticker.h. A file of its own, because windows.h and pari.h do not mix. */
#include "ticker.h"

enum { MILLISECONDS = 100 };

#if defined(_WIN32)
#  include <windows.h>

static HANDLE timer = NULL;

static VOID CALLBACK
tick(PVOID flag, BOOLEAN fired)
{ (void)fired; *(volatile int *)flag = 1; }

void
ticker_start(volatile int *flag)
{
  if (!CreateTimerQueueTimer(&timer, NULL, tick, (PVOID)flag, MILLISECONDS,
                             MILLISECONDS, WT_EXECUTEINTIMERTHREAD))
    timer = NULL;
}

void
ticker_stop(void)
{ /* waits for a tick that is under way */
  if (timer) (void)DeleteTimerQueueTimer(NULL, timer, INVALID_HANDLE_VALUE);
  timer = NULL;
}

#elif defined(PARI_POLL_INTERRUPTS)
/* To test what Windows does on another system. */
#  include <pthread.h>
#  include <sys/time.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t stopped = PTHREAD_COND_INITIALIZER;
static pthread_t thread;
static int running = 0;

static void *
tick(void *flag)
{
  struct timeval now;
  struct timespec next;
  pthread_mutex_lock(&lock);
  while (running)
  {
    gettimeofday(&now, NULL);
    next.tv_sec = now.tv_sec;
    next.tv_nsec = 1000 * now.tv_usec + 1000000 * MILLISECONDS;
    if (next.tv_nsec >= 1000000000) { next.tv_sec++; next.tv_nsec -= 1000000000; }
    (void)pthread_cond_timedwait(&stopped, &lock, &next);
    *(volatile int *)flag = 1;
  }
  pthread_mutex_unlock(&lock);
  return NULL;
}

void
ticker_start(volatile int *flag)
{
  running = 1;
  if (pthread_create(&thread, NULL, tick, (void *)flag)) running = 0;
}

void
ticker_stop(void)
{
  if (!running) return;
  pthread_mutex_lock(&lock);
  running = 0;
  pthread_cond_signal(&stopped);
  pthread_mutex_unlock(&lock);
  pthread_join(thread, NULL);
}

#else
void ticker_start(volatile int *flag) { (void)flag; }
void ticker_stop(void) { }
#endif
