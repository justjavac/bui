#ifndef _WIN32
#define _POSIX_C_SOURCE 200809L
#endif
#include <stdint.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
#else
#include <time.h>
#endif

double bench_now_ms(void) {
#ifdef _WIN32
  static LARGE_INTEGER freq;
  static int have_freq = 0;
  LARGE_INTEGER now;
  if (!have_freq) {
    QueryPerformanceFrequency(&freq);
    have_freq = 1;
  }
  QueryPerformanceCounter(&now);
  return (double)now.QuadPart * 1000.0 / (double)freq.QuadPart;
#else
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1000000.0;
#endif
}

void bench_exit(int32_t code) {
  exit((int)code);
}
