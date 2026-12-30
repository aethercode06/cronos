// Versiones ligeras de los modelos importados (GREYWOOD, 29 dic 2026). Las que hace el importador de Godot no pueden tocar los bordes abiertos ni las
// costuras de la textura: a un armario hecho de tablas sueltas no le quitaba ni un triángulo de ocho mil estando a diez metros.
// Aquí se hacen con meshoptimizer 1.x (github.com/zeux/meshoptimizer, MIT), que sí puede, y con el error medido como se ve: lo que se mueve la
// superficie, lo que resbala la textura y lo que cambia la luz, todo en metros.
//   g++ -O2 -std=c++17 -pthread -I <meshoptimizer>/src ligeros.cpp <meshoptimizer>/src/*.cpp -o ligeros
//   ligeros /tmp/lig            (lee NNNN.bin de tests/gw_ligeros_saca.tscn y deja NNNN.lod)
#include "meshoptimizer.h"
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <thread>
#include <vector>
using std::vector;
typedef uint32_t U;
struct V3 { float x, y, z; };
struct Sup {
	U modo = 0;
	vector<V3> v, n;
	vector<U> ix;
	vector<float> uv, co, we;
	vector<U> bo;
	// lo que sale
	vector<U> base;
	vector<std::pair<float, vector<U>>> lods;
	vector<U> sbase;
	vector<vector<U>> slods;
};
static bool lee(FILE *f, void *p, size_t n) { return n == 0 || fread(p, 1, n, f) == n; }

static double area(const Sup &s, const vector<U> &ix) {
	double a = 0;
	for (size_t k = 0; k + 2 < ix.size(); k += 3) {
		V3 A = s.v[ix[k]], B = s.v[ix[k + 1]], C = s.v[ix[k + 2]];
		double ux = B.x - A.x, uy = B.y - A.y, uz = B.z - A.z, vx = C.x - A.x, vy = C.y - A.y, vz = C.z - A.z;
		double cx = uy * vz - uz * vy, cy = uz * vx - ux * vz, cz = ux * vy - uy * vx;
		a += 0.5 * std::sqrt(cx * cx + cy * cy + cz * cz);
	}
	return a;
}

static float KN = getenv("KN") ? atof(getenv("KN")) : 6.0f;          // cuánto pesa la luz: una cara que gira 1/KN radianes cuenta como mover la forma lo que se permite
static float FINA = getenv("FINA") ? atof(getenv("FINA")) : 0.03f;    // hasta este error (metros) no se tocan ni costuras ni aristas vivas
static float ARISTA = getenv("ARISTA") ? atof(getenv("ARISTA")) : 0.75f;

struct Clave {
	float x, y, z;
	bool operator<(const Clave &o) const { return x != o.x ? x < o.x : y != o.y ? y < o.y : z < o.z; }
};

static void haz(vector<Sup> &ss, float esc, bool base_igual) {
	// los vértices que comparten sitio con otra superficie (otro material): ahí no se puede abrir una grieta
	std::map<Clave, int> quien;
	for (size_t i = 0; i < ss.size(); i++)
		for (auto &p : ss[i].v) {
			Clave c{ p.x, p.y, p.z };
			auto it = quien.find(c);
			if (it == quien.end()) quien[c] = (int)i;
			else if (it->second != (int)i) it->second = -1;
		}
	V3 a{ 1e9, 1e9, 1e9 }, b{ -1e9, -1e9, -1e9 };
	for (auto &s : ss)
		for (auto &p : s.v) {
			a = { std::min(a.x, p.x), std::min(a.y, p.y), std::min(a.z, p.z) };
			b = { std::max(b.x, p.x), std::max(b.y, p.y), std::max(b.z, p.z) };
		}
	float lado = std::max(b.x - a.x, std::max(b.y - a.y, b.z - a.z));
	for (auto &s : ss) {
		if (s.modo != 3) continue;      // (Mesh.PRIMITIVE_TRIANGLES)
		if (s.ix.empty())
			for (U k = 0; k < s.v.size(); k++) s.ix.push_back(k);
		size_t nv = s.v.size();
		const float *P = &s.v[0].x;
		bool piel = !s.bo.empty();
		// metros de superficie por unidad de textura
		double Aw = area(s, s.ix), At = 0;
		if (!s.uv.empty())
			for (size_t k = 0; k + 2 < s.ix.size(); k += 3) {
				float *a = &s.uv[s.ix[k] * 2], *b = &s.uv[s.ix[k + 1] * 2], *c = &s.uv[s.ix[k + 2] * 2];
				At += 0.5 * std::fabs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]));
			}
		float D = At > 1e-9 ? (float)std::sqrt(Aw / At) : 0.f;
		// los atributos: normal, textura, color
		const int NA = 9;
		vector<float> at(nv * NA, 0.f);
		for (size_t k = 0; k < nv; k++) {
			if (!s.n.empty()) { at[k * NA] = s.n[k].x; at[k * NA + 1] = s.n[k].y; at[k * NA + 2] = s.n[k].z; }
			if (!s.uv.empty()) { at[k * NA + 3] = s.uv[k * 2]; at[k * NA + 4] = s.uv[k * 2 + 1]; }
			if (!s.co.empty()) for (int q = 0; q < 4; q++) at[k * NA + 5 + q] = s.co[k * 4 + q];
		}
		vector<unsigned char> lock_f(nv, 0), lock_g(nv, 0);
		for (size_t k = 0; k < nv; k++) {
			bool comp = quien[Clave{ s.v[k].x, s.v[k].y, s.v[k].z }] == -1;
			lock_f[k] = comp ? meshopt_SimplifyVertex_Lock : 0;
			lock_g[k] = comp ? meshopt_SimplifyVertex_Priority : 0;
		}
		// las costuras de la textura, protegidas en las versiones finas
		{
			vector<U> re(nv);
			meshopt_generatePositionRemap(re.data(), P, nv, 12);
			for (size_t k = 0; k < nv; k++) {
				U r = re[k];
				if (r == k) continue;
				if (!s.uv.empty() && (std::fabs(s.uv[k * 2] - s.uv[r * 2]) + std::fabs(s.uv[k * 2 + 1] - s.uv[r * 2 + 1])) > 1e-4f) {
					lock_f[k] |= meshopt_SimplifyVertex_Protect;
					lock_f[r] |= meshopt_SimplifyVertex_Protect;
				}
				// y las aristas vivas: si se redondean, la cara de al lado coge luz que no le toca
				if (!s.n.empty() && s.n[k].x * s.n[r].x + s.n[k].y * s.n[r].y + s.n[k].z * s.n[r].z < ARISTA) {
					lock_f[k] |= meshopt_SimplifyVertex_Protect;
					lock_f[r] |= meshopt_SimplifyVertex_Protect;
					lock_g[k] |= meshopt_SimplifyVertex_Priority;
					lock_g[r] |= meshopt_SimplifyVertex_Priority;
				}
			}
		}
		auto simplifica = [&](const vector<U> &de, float e, bool fina) {      // e, en unidades de la malla
			float w[NA];
			float kn = KN;
			w[0] = w[1] = w[2] = e * kn;
			w[3] = w[4] = D * (fina ? 0.8f : 0.5f);
			w[5] = w[6] = w[7] = e * 2.f;
			w[8] = e * 1.f;
			vector<U> r(de.size());
			float er = 0;
			unsigned op = meshopt_SimplifyPermissive | meshopt_SimplifyPrune | meshopt_SimplifyErrorAbsolute;
			if (piel) op |= meshopt_SimplifyRegularizeLight;
			size_t n = meshopt_simplifyWithAttributes(r.data(), de.data(), de.size(), P, nv, 12, at.data(), NA * 4, w, NA, (fina ? lock_f : lock_g).data(), 0, e, op, &er);
			r.resize(n);
			return r;
		};
		auto pulir = [&](vector<U> &ix) {
			if (ix.empty()) return;
			vector<U> t(ix.size());
			meshopt_optimizeVertexCache(t.data(), ix.data(), ix.size(), nv);
			ix = t;
		};
		// lo pequeño se mira de cerca (y se coge y se gira delante de los ojos): menos error
		float E0 = std::min(piel ? 0.0009f : 0.0013f, std::max(0.0004f, lado * esc * 0.0025f)) / esc;
		s.base = simplifica(s.ix, E0, true);
		if (base_igual || s.base.size() < 36 || s.base.size() > s.ix.size() * 0.97) s.base = s.ix;
		pulir(s.base);
		vector<U> ant = s.base;
		for (float e = std::max(E0 * esc * 1.7f, 0.0012f); e < 0.6f; e *= 1.6f) {
			if (ant.size() <= 24 * 3) break;
			float eo = e / esc;
			vector<U> r = simplifica(ant, eo * 0.9f, e < FINA);
			if (r.size() < 12 || r.size() > ant.size() * 0.70) continue;
			pulir(r);
			s.lods.push_back({ eo, r });
			ant = r;
		}
		// la sombra: solo la forma
		if (piel || s.base.size() < 240) continue;
		vector<U> re(nv), pi(s.ix.size());
		meshopt_generatePositionRemap(re.data(), P, nv, 12);
		for (size_t k = 0; k < s.ix.size(); k++) pi[k] = re[s.ix[k]];
		auto silueta = [&](const vector<U> &de, float e) {
			vector<U> r(de.size());
			float er = 0;
			size_t n = meshopt_simplify(r.data(), de.data(), de.size(), P, nv, 12, 0, e, meshopt_SimplifyPrune | meshopt_SimplifyErrorAbsolute, &er);
			r.resize(n);
			return r;
		};
		float es = 0.016f / esc;
		s.sbase = silueta(pi, es);
		if (s.sbase.size() < 12) s.sbase = s.base;
		pulir(s.sbase);
		vector<U> sa = s.sbase;
		float ea = es;
		for (auto &l : s.lods) {
			float e = std::max(es, l.first * 1.4f);
			if (e > ea * 1.3f) {
				vector<U> r = silueta(sa, e);
				if (r.size() >= 12 && r.size() < sa.size() * 0.85) { pulir(r); sa = r; ea = e; }
			}
			s.slods.push_back(sa);
		}
	}
}

int main(int c, char **a) {
	std::string dir = a[1];
	FILE *f = fopen((dir + "/escalas.txt").c_str(), "r");
	struct T { std::string first; float second; int igual; };
	vector<T> tareas;
	char no[64];
	float e;
	int ig;
	while (f && fscanf(f, "%63s %f %d", no, &e, &ig) == 3) tareas.push_back({ no, e, ig });
	if (f) fclose(f);
	std::atomic<size_t> sig{ 0 };
	auto hilo = [&]() {
		while (true) {
			size_t k = sig++;
			if (k >= tareas.size()) return;
			FILE *g = fopen((dir + "/" + tareas[k].first + ".bin").c_str(), "rb");
			if (!g) continue;
			U ns = 0;
			lee(g, &ns, 4);
			vector<Sup> ss(ns);
			for (auto &s : ss) {
				U h[7];
				lee(g, h, 28);
				s.modo = h[0];
				s.v.resize(h[1]); s.ix.resize(h[2]); s.n.resize(h[3]); s.uv.resize(h[4] * 2); s.co.resize(h[5] * 4); s.bo.resize(h[6]); s.we.resize(h[6]);
				lee(g, s.v.data(), h[1] * 12); lee(g, s.ix.data(), h[2] * 4); lee(g, s.n.data(), h[3] * 12); lee(g, s.uv.data(), h[4] * 8);
				lee(g, s.co.data(), h[5] * 16); lee(g, s.bo.data(), h[6] * 4); lee(g, s.we.data(), h[6] * 4);
			}
			fclose(g);
			haz(ss, tareas[k].second, tareas[k].igual != 0);
			g = fopen((dir + "/" + tareas[k].first + ".lod").c_str(), "wb");
			auto pon = [&](const vector<U> &x) { U n = (U)x.size(); fwrite(&n, 4, 1, g); if (n) fwrite(x.data(), 4, n, g); };
			fwrite(&ns, 4, 1, g);
			for (auto &s : ss) {
				pon(s.base);
				U n = (U)s.lods.size();
				fwrite(&n, 4, 1, g);
				for (auto &l : s.lods) { fwrite(&l.first, 4, 1, g); pon(l.second); }
				pon(s.sbase);
				n = (U)s.slods.size();
				fwrite(&n, 4, 1, g);
				for (auto &l : s.slods) pon(l);
			}
			fclose(g);
		}
	};
	vector<std::thread> hs;
	for (unsigned i = 0; i < std::max(1u, std::thread::hardware_concurrency()); i++) hs.emplace_back(hilo);
	for (auto &h : hs) h.join();
	return 0;
}
