/* Sets a flag ten times a second while an entry runs: see bridge.c, INTERRUPTS.
 * Includes no header of PARI or R. */
#ifndef ZUPARI_TICKER_H
#define ZUPARI_TICKER_H

/* The flag must stay valid until ticker_stop() returns, after which nothing
 * writes to it. Without memory for a timer there is none. */
void ticker_start(volatile int *flag);
void ticker_stop(void);

#endif
