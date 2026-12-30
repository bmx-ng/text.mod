/* The BlitzMax build reuses the Voronoi sweep for Prism's proximity graph.
 * This does not provide the constrained triangulation required by GTS routing.
 * Keep the existing engine defaults when only this fallback is available. */
#pragma once
#include "config.h"

#if defined(SFDP) && !defined(HAVE_GTS) && !defined(HAVE_TRIANGLE)
#define BMX_PRISM 1
#endif
