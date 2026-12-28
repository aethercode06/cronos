// Luz calculada de GREYWOOD: fotones que salen de cada lámpara, rebotan en la casa de verdad (muebles incluidos) y dejan su rastro en una
// rejilla de aire. De cada celda se guarda cuánta luz pasa (color) y hacia dónde va (J), y con eso el sombreado saca la luz que recibe
// cualquier cara (E = φ/4 + J·n/2). Lo que cruza una puerta va en una capa aparte por puerta: en el juego vale lo que esté abierta.
// gcc -O3 -march=native -ffast-math -fopenmp hornea.c -o hornea -lm     ·  hornea <carpeta> <fotones por luz>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <omp.h>
typedef struct { float x, y, z; } V;
static inline V v3(float x, float y, float z) { V r = {x, y, z}; return r; }
static inline V add(V a, V b) { return v3(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline V sub(V a, V b) { return v3(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline V mul(V a, float k) { return v3(a.x * k, a.y * k, a.z * k); }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V cross(V a, V b) { return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
static inline V norm(V a) { float l = sqrtf(dot(a, a)); return mul(a, 1.0f / (l > 1e-12f ? l : 1e-12f)); }
typedef struct { V a, e1, e2; unsigned char c[4]; } Tri;
typedef struct { V lo; int izq; V hi; int n; } Nodo;
static Tri *T; static int NT; static Nodo *N; static int NN; static int *I; static V *C, *LO, *HI;
static void *lee(const char *d, const char *f, long *tam) {
	char p[512]; snprintf(p, 512, "%s/%s", d, f); FILE *h = fopen(p, "rb"); if (!h) { fprintf(stderr, "falta %s\n", p); exit(1); }
	fseek(h, 0, SEEK_END); long n = ftell(h); rewind(h); void *b = malloc(n + 8); if (fread(b, 1, n, h) != (size_t)n) exit(2); fclose(h); *tam = n; return b;
}
static void caja(int a, int b, V *lo, V *hi) {
	V l = v3(1e9, 1e9, 1e9), h = v3(-1e9, -1e9, -1e9);
	for (int i = a; i < b; i++) { V p = LO[I[i]], q = HI[I[i]]; l.x = fminf(l.x, p.x); l.y = fminf(l.y, p.y); l.z = fminf(l.z, p.z); h.x = fmaxf(h.x, q.x); h.y = fmaxf(h.y, q.y); h.z = fmaxf(h.z, q.z); }
	*lo = l; *hi = h;
}
static float area(V l, V h) { V d = sub(h, l); return d.x < 0 ? 0 : d.x * d.y + d.y * d.z + d.z * d.x; }
static void parte(int k, int a, int b) {
	caja(a, b, &N[k].lo, &N[k].hi);
	int n = b - a;
	if (n <= 4) { N[k].izq = a; N[k].n = n; return; }
	V cl = v3(1e9, 1e9, 1e9), ch = v3(-1e9, -1e9, -1e9);
	for (int i = a; i < b; i++) { V p = C[I[i]]; cl.x = fminf(cl.x, p.x); cl.y = fminf(cl.y, p.y); cl.z = fminf(cl.z, p.z); ch.x = fmaxf(ch.x, p.x); ch.y = fmaxf(ch.y, p.y); ch.z = fmaxf(ch.z, p.z); }
	float mej = 1e30f; int ej = -1; float co = 0;
	#define B 16
	for (int e = 0; e < 3; e++) {
		float l = (&cl.x)[e], h = (&ch.x)[e]; if (h - l < 1e-6f) continue;
		int cn[B] = {0}; V bl[B], bh[B]; for (int i = 0; i < B; i++) { bl[i] = v3(1e9, 1e9, 1e9); bh[i] = v3(-1e9, -1e9, -1e9); }
		float s = B / (h - l); int paso = n > 200000 ? 7 : 1;
		for (int i = a; i < b; i += paso) { int t = I[i]; int q = (int)(((&C[t].x)[e] - l) * s); if (q > B - 1) q = B - 1; cn[q]++; V p = LO[t], r = HI[t];
			bl[q].x = fminf(bl[q].x, p.x); bl[q].y = fminf(bl[q].y, p.y); bl[q].z = fminf(bl[q].z, p.z); bh[q].x = fmaxf(bh[q].x, r.x); bh[q].y = fmaxf(bh[q].y, r.y); bh[q].z = fmaxf(bh[q].z, r.z); }
		float ar[B]; V x = v3(1e9, 1e9, 1e9), y = v3(-1e9, -1e9, -1e9); int c = 0;
		for (int i = B - 1; i > 0; i--) { x.x = fminf(x.x, bl[i].x); x.y = fminf(x.y, bl[i].y); x.z = fminf(x.z, bl[i].z); y.x = fmaxf(y.x, bh[i].x); y.y = fmaxf(y.y, bh[i].y); y.z = fmaxf(y.z, bh[i].z); c += cn[i]; ar[i] = area(x, y) * c; }
		x = v3(1e9, 1e9, 1e9); y = v3(-1e9, -1e9, -1e9); c = 0;
		for (int i = 0; i < B - 1; i++) { x.x = fminf(x.x, bl[i].x); x.y = fminf(x.y, bl[i].y); x.z = fminf(x.z, bl[i].z); y.x = fmaxf(y.x, bh[i].x); y.y = fmaxf(y.y, bh[i].y); y.z = fmaxf(y.z, bh[i].z); c += cn[i]; float co2 = area(x, y) * c + ar[i + 1]; if (co2 < mej) { mej = co2; ej = e; co = l + (i + 1) / s; } }
	}
	int m = a;
	if (ej >= 0) { for (int i = a; i < b; i++) if ((&C[I[i]].x)[ej] < co) { int t = I[i]; I[i] = I[m]; I[m] = t; m++; } }
	if (m == a || m == b) m = (a + b) / 2;
	int h; 
	#pragma omp atomic capture
	{ h = NN; NN += 2; }
	N[k].izq = h; N[k].n = 0;
	#pragma omp task if (n > 100000)
	parte(h, a, m);
	parte(h + 1, m, b);
	#pragma omp taskwait
}
static inline float toca(const Nodo *n, V o, V inv, float tm) {
	float a = (n->lo.x - o.x) * inv.x, b = (n->hi.x - o.x) * inv.x, t0 = fminf(a, b), t1 = fmaxf(a, b);
	a = (n->lo.y - o.y) * inv.y; b = (n->hi.y - o.y) * inv.y; t0 = fmaxf(t0, fminf(a, b)); t1 = fminf(t1, fmaxf(a, b));
	a = (n->lo.z - o.z) * inv.z; b = (n->hi.z - o.z) * inv.z; t0 = fmaxf(t0, fminf(a, b)); t1 = fminf(t1, fmaxf(a, b));
	return t1 >= fmaxf(t0, 0) && t0 < tm ? t0 : 1e30f;
}
static int rayo(V o, V d, float *tm) {
	V inv = v3(1.0f / (fabsf(d.x) > 1e-9f ? d.x : 1e-9f), 1.0f / (fabsf(d.y) > 1e-9f ? d.y : 1e-9f), 1.0f / (fabsf(d.z) > 1e-9f ? d.z : 1e-9f));
	int pila[96], s = 0, k = 0, r = -1; float t = *tm;
	if (toca(&N[0], o, inv, t) > 1e29f) return -1;
	for (;;) {
		const Nodo *n = &N[k];
		if (n->n) {
			for (int i = 0; i < n->n; i++) {
				const Tri *q = &T[n->izq + i]; V p = cross(d, q->e2); float de = dot(q->e1, p); if (fabsf(de) < 1e-12f) continue;
				float id = 1.0f / de; V v = sub(o, q->a); float u = dot(v, p) * id; if (u < 0 || u > 1) continue;
				V w = cross(v, q->e1); float vv = dot(d, w) * id; if (vv < 0 || u + vv > 1) continue;
				float x = dot(q->e2, w) * id; if (x > 1e-4f && x < t) { t = x; r = n->izq + i; }
			}
		} else {
			float a = toca(&N[n->izq], o, inv, t), b = toca(&N[n->izq + 1], o, inv, t); int ia = n->izq, ib = ia + 1;
			if (a > b) { float x = a; a = b; b = x; ia = ib; ib = n->izq; }
			if (a < 1e29f) { if (b < 1e29f) pila[s++] = ib; k = ia; continue; }
		}
		if (!s) break; k = pila[--s];
	}
	*tm = t; return r;
}
static inline unsigned rnd(unsigned long long *s) { *s = *s * 6364136223846793005ULL + 1442695040888963407ULL; unsigned x = (unsigned)(((*s >> 18u) ^ *s) >> 27u), r = *s >> 59u; return (x >> r) | (x << ((-r) & 31)); }
static inline float u01(unsigned long long *s) { return (rnd(s) >> 8) * (1.0f / 16777216.0f); }
static V esfera(unsigned long long *s) { float z = 2 * u01(s) - 1, a = 6.2831853f * u01(s), r = sqrtf(fmaxf(0, 1 - z * z)); return v3(r * cosf(a), z, r * sinf(a)); }
static V coseno(V n, unsigned long long *s) { V d = esfera(s); return norm(add(n, mul(d, 0.999f))); }
typedef struct { float o[3], paso, alto; int nx, nz, ny, ini; } Pl;   // origen (x, y, z), tamaño de celda y altura de celda
typedef struct { float p[3], c[3], I, d[3]; float tipo, cono; } Luz;  // tipo 0 bola · 1 techo · 2 mesa/pie · 3 aplique · 4 ventana (cielo) · 5 luna
typedef struct { float c[3], n[2], w, y0, y1; } Pu;
static Pl *P; static int np, NC; static Pu *D; static int nd;
static inline void deja(float *q, V a, V b, const float *w) {
	V d = sub(b, a); float L = sqrtf(dot(d, d)); if (L < 1e-5f) return; V u = mul(d, 1 / L);
	float lu = 0.3f * w[0] + 0.59f * w[1] + 0.11f * w[2];
	for (int k = 0; k < np; k++) {
		const Pl *p = &P[k]; float t0 = 0, t1 = L; float g[3] = {p->paso, p->alto, p->paso}; int nn[3] = {p->nx, p->ny, p->nz};
		for (int e = 0; e < 3; e++) { float de = (&u.x)[e], x = (&a.x)[e] - p->o[e], h = g[e] * nn[e]; if (fabsf(de) < 1e-9f) { if (x < 0 || x > h) t0 = 1e9f; continue; } float q0 = -x / de, q1 = (h - x) / de; t0 = fmaxf(t0, fminf(q0, q1)); t1 = fminf(t1, fmaxf(q0, q1)); }
		if (t0 >= t1 - 1e-5f) continue;
		int c[3], pa[3]; float tn[3], dt[3];
		for (int e = 0; e < 3; e++) { float de = (&u.x)[e], x = (&a.x)[e] - p->o[e] + de * (t0 + 1e-5f); c[e] = (int)(x / g[e]); if (c[e] < 0) c[e] = 0; if (c[e] >= nn[e]) c[e] = nn[e] - 1; pa[e] = de > 0 ? 1 : -1; dt[e] = fabsf(de) < 1e-9f ? 1e9f : g[e] / fabsf(de); tn[e] = fabsf(de) < 1e-9f ? 1e9f : ((c[e] + (de > 0)) * g[e] - ((&a.x)[e] - p->o[e])) / de; }
		float t = t0;
		while (t < t1) {
			int e = tn[0] < tn[1] ? (tn[0] < tn[2] ? 0 : 2) : (tn[1] < tn[2] ? 1 : 2); float s = fminf(tn[e], t1) - t;
			if (s > 0) { float *z = q + 6 * (p->ini + (c[1] * p->nz + c[2]) * p->nx + c[0]); z[0] += w[0] * s; z[1] += w[1] * s; z[2] += w[2] * s; float ls = lu * s; z[3] += u.x * ls; z[4] += u.y * ls; z[5] += u.z * ls; }
			t = tn[e]; c[e] += pa[e]; tn[e] += dt[e]; if (c[e] < 0 || c[e] >= nn[e]) break;
		}
	}
}
static inline int puerta(V a, V u, float L, float *t) {      // la primera puerta que cruza
	int r = -1; float m = L;
	for (int i = 0; i < nd; i++) { const Pu *d = &D[i]; float dn = u.x * d->n[0] + u.z * d->n[1]; if (fabsf(dn) < 1e-6f) continue; float x = ((d->c[0] - a.x) * d->n[0] + (d->c[2] - a.z) * d->n[1]) / dn; if (x < 1e-4f || x >= m) continue; float y = a.y + u.y * x; if (y < d->y0 || y > d->y1) continue; float l = (a.x + u.x * x - d->c[0]) * d->n[1] - (a.z + u.z * x - d->c[2]) * d->n[0]; if (fabsf(l) > d->w * 0.5f) continue; m = x; r = i; }
	*t = m; return r;
}
int main(int ac, char **av) {
	const char *dir = av[1]; long nf = atol(av[2]); long t;
	float *cab = lee(dir, "cab.bin", &t); int nl = (int)cab[0]; nd = (int)cab[1]; np = (int)cab[2];
	Luz *L = lee(dir, "luces.bin", &t); D = lee(dir, "puertas.bin", &t); P = lee(dir, "plantas.bin", &t);
	float *tr = lee(dir, "tris.bin", &t); NT = t / 40;
	for (int k = 0; k < np; k++) { P[k].ini = NC; NC += P[k].nx * P[k].ny * P[k].nz; }
	T = malloc(sizeof(Tri) * (size_t)NT); N = malloc(sizeof(Nodo) * (size_t)NT * 2); I = malloc(4L * NT); C = malloc(12L * NT); LO = malloc(12L * NT); HI = malloc(12L * NT);
	for (int i = 0; i < NT; i++) { float *q = tr + i * 10L; I[i] = i; for (int e = 0; e < 3; e++) { float a = q[e], b = q[3 + e], c = q[6 + e]; float l = fminf(a, fminf(b, c)), h = fmaxf(a, fmaxf(b, c)); (&LO[i].x)[e] = l - 1e-5f; (&HI[i].x)[e] = h + 1e-5f; (&C[i].x)[e] = (l + h) * 0.5f; } }
	double x0 = omp_get_wtime(); NN = 1;
	#pragma omp parallel
	#pragma omp single
	parte(0, 0, NT);
	for (int i = 0; i < NT; i++) { float *q = tr + I[i] * 10L; T[i].a = v3(q[0], q[1], q[2]); T[i].e1 = v3(q[3] - q[0], q[4] - q[1], q[5] - q[2]); T[i].e2 = v3(q[6] - q[0], q[7] - q[1], q[8] - q[2]); memcpy(T[i].c, q + 9, 4); }
	free(tr); free(C); free(LO); free(HI); fprintf(stderr, "arbol %.1f s · %d nodos · %d celdas\n", omp_get_wtime() - x0, NN, NC);
	int nh = omp_get_max_threads(); char p[512];
	// ---- capas: por luz, [0] indirecta y lo que no ve el foco, [1] directa dentro del cono, [2 + puerta]
	snprintf(p, 512, "%s/capas.bin", dir); FILE *sa = fopen(p, "wb");
	float ***buf = calloc(nh, sizeof(void *)); for (int h = 0; h < nh; h++) buf[h] = calloc(nd + 2, sizeof(void *));
	int gi = ac > 3 ? atoi(av[3]) : 0, gf = ac > 4 ? atoi(av[4]) : nl;
	for (int l = gi; l < gf; l++) {
		Luz q = L[l]; long n = q.tipo >= 4 ? nf / 3 : nf; x0 = omp_get_wtime();
		// normaliza el reparto (las de mesa echan la luz hacia arriba y hacia abajo por la pantalla)
		float potencia = q.tipo >= 4 ? q.I : 12.566371f * q.I;
		#pragma omp parallel
		{
			int h = omp_get_thread_num(); unsigned long long s = 9781ULL * (l + 1) + 7919ULL * h * 104729ULL; for (int i = 0; i < 5; i++) rnd(&s);
			#pragma omp for schedule(dynamic, 2000)
			for (long f = 0; f < n; f++) {
				V o = v3(q.p[0], q.p[1], q.p[2]), d; float w[3]; int capa = 0, seg0 = 1; float k = 1;
				if (q.tipo < 4) {
					d = esfera(&s);
					if (q.tipo == 1) k = d.y < 0 ? 1.0f : 0.75f;
					else if (q.tipo == 2) k = fabsf(d.y) > 0.72f ? 2.2f : 0.38f;      // por arriba y por abajo de la pantalla; la tela deja pasar algo
					else if (q.tipo == 3) k = d.y > 0.55f ? 2.6f : (d.y < -0.45f ? 1.4f : 0.35f);
					o = add(o, mul(esfera(&s), 0.05f));
					if (q.cono > 0 && -d.y > q.cono) capa = 1;
				} else {      // d = hacia dentro, c lleva el color; ancho y alto en cono (w * 100 + h)
					V nn = v3(q.d[0], 0, q.d[2]); float an = floorf(q.cono) / 100.0f, al = (q.cono - floorf(q.cono)) * 10.0f; V la = v3(-nn.z, 0, nn.x);
					o = add(add(o, mul(la, (u01(&s) - 0.5f) * an)), v3(0, (u01(&s) - 0.5f) * al, 0));
					if (q.tipo < 5) { d = coseno(nn, &s); if (d.y > 0) k = 0.35f; }
					else { V m = norm(v3(cab[3], cab[4], cab[5])); d = m; k = dot(m, nn); if (k <= 0.02f) continue; float tt = 60; if (rayo(add(o, mul(m, -0.3f)), mul(m, -1), &tt) >= 0) continue; seg0 = 0; }
				}
				for (int e = 0; e < 3; e++) w[e] = q.c[e] * potencia * k / n;
				int pu = -1;
				for (int r = 0; r < 7; r++) {
					float tm = 60; int i = rayo(o, d, &tm); float a = 0; V ini = o;
					// las puertas que cruza por el camino
					for (;;) {
						float tp; int z = puerta(ini, d, tm - a, &tp); int slot = pu >= 0 ? 2 + pu : capa; V fin = add(ini, mul(d, z >= 0 ? tp : tm - a));
						if (seg0) { if (!buf[h][slot]) {
							#pragma omp critical
							buf[h][slot] = calloc((size_t)NC * 6, 4); }
							deja(buf[h][slot], ini, fin, w); }
						if (z < 0) break;
						if (pu >= 0 && z != pu) { i = -2; break; }      // dos puertas seguidas: ya no llega
						if (pu < 0) pu = z; else pu = -1;               // vuelve a salir por la misma
						a += tp + 1e-3f; ini = add(fin, mul(d, 1e-3f)); if (a >= tm) break;
					}
					if (i < 0) break;
					seg0 = 1; capa = 0; const Tri *y = &T[i]; V m = norm(cross(y->e1, y->e2)); if (dot(m, d) > 0) m = mul(m, -1);
					float mx = 0; for (int e = 0; e < 3; e++) { w[e] *= y->c[e] / 255.0f; }
					mx = fmaxf(y->c[0], fmaxf(y->c[1], y->c[2])) / 255.0f; if (r > 1) { if (u01(&s) > mx) break; for (int e = 0; e < 3; e++) w[e] /= fmaxf(mx, 0.02f); }
					o = add(add(o, mul(d, tm)), mul(m, 1e-3f)); d = coseno(m, &s);
				}
			}
		}
		int nc = 0;
		for (int c = 0; c < nd + 2; c++) {
			float *a = NULL; for (int h = 0; h < nh; h++) if (buf[h][c]) { if (!a) a = buf[h][c]; else { float *b = buf[h][c]; for (long i = 0; i < NC * 6L; i++) a[i] += b[i]; free(b); } buf[h][c] = NULL; }
			if (!a) continue;
			// solo las celdas con algo: índice y seis números
			float mxx = 0; for (long i = 0; i < NC; i++) { float z = a[i * 6] + a[i * 6 + 1] + a[i * 6 + 2]; if (z > mxx) mxx = z; }
			int cuenta = 0; for (long i = 0; i < NC; i++) if (a[i * 6] + a[i * 6 + 1] + a[i * 6 + 2] > 0) cuenta++;
			int cb[3] = {l, c, cuenta}; fwrite(cb, 4, 3, sa);
			for (int i = 0; i < NC; i++) if (a[i * 6L] + a[i * 6L + 1] + a[i * 6L + 2] > 0) { fwrite(&i, 4, 1, sa); fwrite(a + i * 6L, 4, 6, sa); }
			free(a); nc++;
		}
		fprintf(stderr, "luz %d: %d capas · %.1f s\n", l, nc, omp_get_wtime() - x0);
	}
	fclose(sa);
	// ---- penumbra: cuánto aire hay alrededor de cada celda (oclusión), con su dirección
	if (gi == 0) {
		float *am = calloc((size_t)NC * 5, 4);
		#pragma omp parallel
		{
			unsigned long long s = 31ULL + 977ULL * omp_get_thread_num();
			#pragma omp for schedule(dynamic, 500)
			for (int i = 0; i < NC; i++) {
				int k = 0; while (k < np - 1 && i >= P[k + 1].ini) k++;
				const Pl *q = &P[k]; int j = i - q->ini, x = j % q->nx, z = (j / q->nx) % q->nz, y = j / (q->nx * q->nz); float cie = 0;
				for (int r = 0; r < 96; r++) {
					V o = v3(q->o[0] + (x + u01(&s)) * q->paso, q->o[1] + (y + u01(&s)) * q->alto, q->o[2] + (z + u01(&s)) * q->paso), d = esfera(&s); float tm = 12; int g = rayo(o, d, &tm);
					float v = g < 0 ? 1.0f : fminf(1.0f, tm / 2.2f); am[i * 5L] += v / 96; am[i * 5L + 1] -= d.x * v / 96; am[i * 5L + 2] -= d.y * v / 96; am[i * 5L + 3] -= d.z * v / 96; if (g < 0) cie += 1.0f / 96;
				}
				am[i * 5L + 4] = cie;
			}
		}
		snprintf(p, 512, "%s/amb.bin", dir); sa = fopen(p, "wb"); fwrite(am, 20, NC, sa); fclose(sa);
	}
	return 0;
}
