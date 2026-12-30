
#include "config.h"
#include "gvc/gvc.h"
#include "cgraph/cgraph.h"

GVC_t * bmx_gvc_new() {
    return gvContextPlugins(lt_preloaded_symbols, 0);
}

void bmx_graphviz_unflatten(Agraph_t * g, int doFans, int maxMinlen, int chainLimit) {
    graphviz_unflatten_options_t opts = {doFans, maxMinlen, chainLimit};
    graphviz_unflatten(g, &opts);
}

// Keep Graphviz's internal records and macros on the C side of the binding.
void bmx_gv_bounds(Agraph_t *g, double *x0, double *y0, double *x1, double *y1) {
    boxf box = GD_bb(g);
    *x0 = box.LL.x;
    *y0 = box.LL.y;
    *x1 = box.UR.x;
    *y1 = box.UR.y;
}

void bmx_gv_node(Agnode_t *n, double *x, double *y, double *w, double *h) {
    *x = ND_coord(n).x;
    *y = ND_coord(n).y;
    // Graphviz stores node sizes in inches but positions in points.
    *w = ND_width(n) * 72.0;
    *h = ND_height(n) * 72.0;
}

const char *bmx_gv_id(void *obj) {
    return agget(obj, "id");
}

const char *bmx_gv_label(void *obj) {
    return agget(obj, "label");
}

const char *bmx_gv_head(Agedge_t *e) {
    return agnameof(aghead(e));
}

int bmx_gv_edge_label(Agedge_t *e, double *x, double *y) {
    textlabel_t *label = ED_label(e);
    if (!label || !label->set) return 0;
    *x = label->pos.x;
    *y = label->pos.y;
    return 1;
}

size_t bmx_gv_route_count(Agedge_t *e) {
    splines *s = ED_spl(e);
    return s ? s->size : 0;
}

size_t bmx_gv_route(Agedge_t *e, size_t i, int *start, double *sx, double *sy,
                    int *end, double *ex, double *ey) {
    const bezier *b = &ED_spl(e)->list[i];
    *start = b->sflag != 0;
    *end = b->eflag != 0;
    if (*start) {
        *sx = b->sp.x;
        *sy = b->sp.y;
    }
    if (*end) {
        *ex = b->ep.x;
        *ey = b->ep.y;
    }
    return b->size;
}

void bmx_gv_route_points(Agedge_t *e, size_t i, double *xy) {
    const bezier *b = &ED_spl(e)->list[i];
    for (size_t j = 0; j < b->size; ++j) {
        xy[2*j] = b->list[j].x;
        xy[2*j+1] = b->list[j].y;
    }
}
