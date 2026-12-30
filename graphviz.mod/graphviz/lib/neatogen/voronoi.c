/*************************************************************************
 * Copyright (c) 2011 AT&T Intellectual Property 
 * All rights reserved. This program and the accompanying materials
 * are made available under the terms of the Eclipse Public License v1.0
 * which accompanies this distribution, and is available at
 * https://www.eclipse.org/legal/epl-v10.html
 *
 * Contributors: Details at https://graphviz.org
 *************************************************************************/

#include <neatogen/mem.h>
#include <neatogen/geometry.h>
#include <neatogen/edges.h>
#include <neatogen/hedges.h>
#include <neatogen/heap.h>
#include <neatogen/voronoi.h>

#include <stdlib.h>
#include <util/alloc.h>

typedef struct {
    Site *sites;
    size_t cursor;
    int *edges;
    size_t count, capacity;
} dual_t;

static void record_pair(dual_t *d, const Site *a, const Site *b) {
    if (d->count == d->capacity) {
        d->edges = gv_recalloc(d->edges, d->capacity, 2 * d->capacity, 2 * sizeof(int));
        d->capacity *= 2;
    }
    d->edges[2 * d->count] = (int)a->sitenbr;
    d->edges[2 * d->count + 1] = (int)b->sitenbr;
    ++d->count;
}

static void sweep(Site *(*nextsite)(void *context), void *context, dual_t *dual) {
    Site *newsite, *bot, *top, *temp, *p;
    Site *v;
    Point newintstar = {0};
    char pm;
    Halfedge *lbnd, *rbnd, *llbnd, *rrbnd, *bisector;
    Edge *e;

    edgeinit();
    siteinit();
    pq_t *pq = PQinitialize();
    bottomsite = nextsite(context);
    ELinitialize();

    newsite = nextsite(context);
    while (1) {
	if (!PQempty(pq))
	    newintstar = PQ_min(pq);

	if (newsite != NULL &&
      (PQempty(pq) || newsite->coord.y < newintstar.y ||
       (newsite->coord.y ==newintstar.y && newsite->coord.x < newintstar.x))) {
	    /* new site is smallest */
	    lbnd = ELleftbnd(&newsite->coord);
	    rbnd = ELright(lbnd);
	    bot = rightreg(lbnd);
	    if (dual) record_pair(dual, bot, newsite);
	    e = gvbisect(bot, newsite);
	    bisector = HEcreate(e, le);
	    ELinsert(lbnd, bisector);
	    if ((p = hintersect(lbnd, bisector)) != NULL) {
		PQdelete(pq, lbnd);
		PQinsert(pq, lbnd, p, dist(p, newsite));
	    }
	    lbnd = bisector;
	    bisector = HEcreate(e, re);
	    ELinsert(lbnd, bisector);
	    if ((p = hintersect(bisector, rbnd)) != NULL)
		PQinsert(pq, bisector, p, dist(p, newsite));
	    newsite = nextsite(context);
	} else if (!PQempty(pq)) {
	    /* intersection is smallest */
	    lbnd = PQextractmin(pq);
	    llbnd = ELleft(lbnd);
	    rbnd = ELright(lbnd);
	    rrbnd = ELright(rbnd);
	    bot = leftreg(lbnd);
	    top = rightreg(rbnd);
	    v = lbnd->vertex;
	    makevertex(v);
	    endpoint(lbnd->ELedge, lbnd->ELpm, v, dual == NULL);
	    endpoint(rbnd->ELedge, rbnd->ELpm, v, dual == NULL);
	    ELdelete(lbnd);
	    PQdelete(pq, rbnd);
	    ELdelete(rbnd);
	    pm = le;
	    if (bot->coord.y > top->coord.y) {
		temp = bot;
		bot = top;
		top = temp;
		pm = re;
	    }
	    if (dual) record_pair(dual, bot, top);
	    e = gvbisect(bot, top);
	    bisector = HEcreate(e, pm);
	    ELinsert(llbnd, bisector);
	    endpoint(e, re - pm, v, dual == NULL);
	    deref(v);
	    if ((p = hintersect(llbnd, bisector)) != NULL) {
		PQdelete(pq, llbnd);
		PQinsert(pq, llbnd, p, dist(p, bot));
	    }
	    if ((p = hintersect(bisector, rrbnd)) != NULL) {
		PQinsert(pq, bisector, p, dist(p, bot));
	    }
	} else
	    break;
    }

    for (lbnd = ELright(ELleftend); lbnd != ELrightend; lbnd = ELright(lbnd)) {
	e = lbnd->ELedge;
	if (!dual) clip_line(e);
    }

    // `PQcleanup` relies on the number of sites, so should be discarded and
    // at least every time we use `vAdjust`. See note in adjust.c:cleanup().
    PQcleanup(pq);
}

void voronoi(Site *(*nextsite)(void *), void *context) {
    sweep(nextsite, context, NULL);
}

static Site *dual_next(void *ctx) {
    dual_t *d = ctx;
    return d->cursor < nsites ? &d->sites[d->cursor++] : NULL;
}

static int by_yx(const void *aa, const void *bb) {
    const Site *a = aa, *b = bb;
    if (a->coord.y != b->coord.y) return a->coord.y < b->coord.y ? -1 : 1;
    if (a->coord.x != b->coord.x) return a->coord.x < b->coord.x ? -1 : 1;
    return (a->sitenbr > b->sitenbr) - (a->sitenbr < b->sitenbr);
}

// Each new bisector in Fortune's sweep contributes a Delaunay adjacency.
// Coincident sites share a representative and retain an explicit link to it.
int *prism_edges(const double *x, const double *y, int n, int *count) {
    *count = 0;
    if (n < 2) return NULL;

    dual_t d = {0};
    d.sites = gv_calloc(n, sizeof(Site));
    d.capacity = (size_t)n * 3;
    d.edges = gv_calloc(d.capacity, 2 * sizeof(int));
    for (int i = 0; i < n; i++) {
        d.sites[i].coord.x = x[i];
        d.sites[i].coord.y = y[i];
        d.sites[i].sitenbr = i;
        d.sites[i].refcnt = 1;
    }
    qsort(d.sites, n, sizeof(Site), by_yx);

    // The sweep uses the same file-scope workspace as Voronoi adjustment.
    // Each invocation, including each solver iteration, starts a fresh sweep.
    xmin = xmax = x[0];
    nsites = 0;
    for (int i = 0; i < n; i++) {
        Site *s = &d.sites[i];
        if (nsites && s->coord.x == d.sites[nsites - 1].coord.x &&
                      s->coord.y == d.sites[nsites - 1].coord.y) {
            record_pair(&d, s, &d.sites[nsites - 1]);
            continue;
        }
        if (s->coord.x < xmin) xmin = s->coord.x;
        if (s->coord.x > xmax) xmax = s->coord.x;
        d.sites[nsites++] = *s;
    }
    ymin = d.sites[0].coord.y;
    ymax = d.sites[nsites - 1].coord.y;
    deltax = xmax - xmin;
    if (!deltax || ymin == ymax) {
        // A zero-width or zero-height hash domain needs only a sorted chain.
        for (size_t i = 1; i < nsites; i++)
            record_pair(&d, &d.sites[i - 1], &d.sites[i]);
    } else {
        geominit();
        sweep(dual_next, &d, &d);
        ELcleanup();
        siteinit();
        edgeinit();
        bottomsite = NULL;
        ELleftend = ELrightend = NULL;
    }
    free(d.sites);
    *count = (int)d.count;
    return d.edges;
}
