/*************************************************************************
 * Copyright (c) 2011 AT&T Intellectual Property
 * All rights reserved. This program and the accompanying materials
 * are made available under the terms of the Eclipse Public License v1.0
 * which accompanies this distribution, and is available at
 * https://www.eclipse.org/legal/epl-v10.html
 *
 * Contributors: Details at https://graphviz.org
 *************************************************************************/

#pragma once

#ifdef __cplusplus
extern "C" {
#endif

#include <neatogen/site.h>

void voronoi(Site *(*)(void *), void *);

/// Return pairs of original site indices for Prism. The caller frees the array.
int *prism_edges(const double *x, const double *y, int n, int *count);

#ifdef __cplusplus
}
#endif
