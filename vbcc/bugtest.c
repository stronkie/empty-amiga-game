typedef struct { const char *label, *full; char kind; unsigned char ref; } IDef;
static const IDef idef[3] = {{"A","AA",'b',0},{"B","BB",'b',3},{"C","CC",'u',4}};
extern int need(int);
static unsigned long credits; static int prod_type;
int icon_avail(int ic)
{
    const IDef *d = &idef[ic];
    if (d->kind != 'b') return 0;
    if (d->ref == 0) return 0;
    if (!need(d->ref)) return 0;
    if (credits < 1 && !(prod_type == d->ref)) return 0;
    return 1;
}
