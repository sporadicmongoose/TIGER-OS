/* SPDX-FileCopyrightText: 2026 The TIGER contributors
 * SPDX-License-Identifier: GPL-2.0-or-later WITH LicenseRef-TIGER-program-exception
 *
 * traceprof MAP < trace > profile - how often a program in banks goes from one
 * of its routines to another, from XRoar's -trace output (2026-12-28; a program
 * on a machine without an MMU: its pieces are in 2K frames). MAP is what
 * tools/mkprog.py --map wrote for the same build; the output is for its
 * --profile. fc_cur ($91FB) and fc_base ($91FC) as the far calls store them say
 * which piece runs and where; also counts the pieces' reloads (stderr). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define N 1200
static struct { int off, id; } at[128][400];
static int n[128], ids;
static char name[N][40];
static unsigned cnt[N][N];
static int hx(const char *s, int k) { int v = 0; while (k--) { int c = *s++; v = v * 16 + (c <= '9' ? c - '0' : (c | 32) - 'a' + 10); } return v; }
static int id(const char *s) { int i; for (i = 0; i < ids; i++) if (!strcmp(name[i], s)) return i; strcpy(name[ids], s); return ids++; }
int main(int c, char **v)
{
    char l[256], w[64]; int u, o, cur = 255, base = 0, last = -1, lu = -1;
    long lines = 0, runs = 0, moves = 0;
    FILE *f = fopen(v[1], "r");
    if (!f) return 1;
    while (fscanf(f, "%d %d %63s", &u, &o, w) == 3) { at[u][n[u]].off = o; at[u][n[u]++].id = id(w); }
    while (fgets(l, sizeof l, stdin)) {
        if (l[4] != '|') continue;
        lines++;
        int pc = hx(l, 4);
        const char *r = strstr(l + 20, " a=");
        if (!r) continue;
        if (!strncmp(l + 6, "f791fb", 6)) cur = hx(r + 8, 2);
        else if (!strncmp(l + 6, "b791fb", 6)) cur = hx(r + 3, 2);
        else if (!strncmp(l + 6, "10bf91fc", 8)) { const char *y = strstr(r, " y="); base = hx(y + 3, 4); }
        if (cur > 127 || pc < base || pc >= base + 2048) continue;
        o = pc - base;
        int a = 0, b = n[cur] - 1;
        if (b < 0) continue;
        while (a < b) { int m = (a + b + 1) / 2; if (at[cur][m].off <= o) a = m; else b = m - 1; }
        int i = at[cur][a].id;
        if (i != last) { if (last >= 0) cnt[last][i]++; last = i; runs++; }
        if (cur != lu) { moves++; lu = cur; }
    }
    for (u = 0; u < ids; u++) for (o = 0; o < ids; o++) if (cnt[u][o]) printf("%s %s %u\n", name[u], name[o], cnt[u][o]);
    fprintf(stderr, "%ld instructions, %ld steps between routines, %ld between pieces\n", lines, runs, moves);
    return 0;
}
