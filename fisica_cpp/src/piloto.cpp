// Pose do piloto em C++ (porta do carro/piloto/piloto.gd: pose, _anima, _quadro,
// giro_volante, _segura_volante pelo caminho da tabela e _cotovelo_ang).
// Só o desenho: a montagem (carregar, prender_no_volante, _montar_tabela)
// continua no GDScript, que é de onde esta classe copia tudo no configurar.
#include "piloto.h"

#include <godot_cpp/classes/skeleton3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>

#include "mat.h"

using namespace godot;
using namespace atv4;

namespace {
const double TORCAO_ANTEBRACO = 0.5;   // piloto.gd
const double COTOVELO_FORA = 55.0;
const double COTOVELO_DENTRO = 30.0;
inline double deg_to_rad(double d) { return d * (PI_ / 180.0); }
} // namespace

void PilotoCpp::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configurar", "piloto"), &PilotoCpp::configurar);
	ClassDB::bind_method(D_METHOD("pose", "s", "extra"), &PilotoCpp::pose);
	ClassDB::bind_method(D_METHOD("giro_volante", "s"), &PilotoCpp::giro_volante);
	ClassDB::bind_method(D_METHOD("configurar_atv", "piloto"), &PilotoCpp::configurar_atv);
	ClassDB::bind_method(D_METHOD("pose_atv", "d", "r", "i", "ar", "vel", "alvos", "mb", "lod"), &PilotoCpp::pose_atv, DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("configurar_moto", "piloto"), &PilotoCpp::configurar_moto);
	ClassDB::bind_method(D_METHOD("pose_moto", "s", "alvos", "mb"), &PilotoCpp::pose_moto, DEFVAL(Array()));
}

bool PilotoCpp::configurar(Object *pil) {
	ok = false;
	if (pil == nullptr) {
		return false;
	}
	pil_id = pil->get_instance_id();
	Object *sk = pil->get("skel");
	if (sk == nullptr) {
		return false;
	}
	skel_id = sk->get_instance_id();
	PackedInt32Array pais_ = pil->get("_pais");
	PackedInt32Array esp_ = pil->get("_esp");
	n = (int)pais_.size();
	pais.assign(pais_.ptr(), pais_.ptr() + pais_.size());
	esp.assign(esp_.ptr(), esp_.ptr() + esp_.size());
	PackedFloat32Array t = pil->get("_tempos");
	tempos.assign(t.ptr(), t.ptr() + t.size());
	PackedFloat32Array gr = pil->get("_giro");
	giro.assign(gr.ptr(), gr.ptr() + gr.size());
	dur = pil->get("_dur");
	Array ps = pil->get("_pos");
	Array rs = pil->get("_rot");
	pos.clear();
	rot.clear();
	for (int64_t k = 0; k < ps.size(); k++) {
		Array pk = ps[k];
		Array rk = rs[k];
		std::vector<Vector3> vp(n);
		std::vector<Quaternion> vr(n);
		for (int b = 0; b < n; b++) {
			vp[b] = pk[b];
			vr[b] = rk[b];
		}
		pos.push_back(vp);
		rot.push_back(vr);
	}
	if (pos.size() < 2 || (int)esp.size() != n || tempos.size() < 2) {
		return false;
	}
	vol = pil->get("_vol");
	vc = pil->get("_vc");
	ve = pil->get("_ve");
	cabeca = (int)(int64_t)pil->get("_cabeca");
	maos.clear();
	Array ms = pil->get("_maos");
	for (int64_t i = 0; i < ms.size(); i++) {
		Dictionary m = ms[i];
		if (!m.has("tab")) {
			return false;    // sem tabela o GDScript faz (caminho das paredes)
		}
		Mao h;
		h.sup = (int)(int64_t)m["sup"];
		h.inf = (int)(int64_t)m["inf"];
		h.mao = (int)(int64_t)m["mao"];
		h.cent = m["cent"];
		h.pega = m["pega"];
		h.rel0 = m["rel0"];
		PackedVector3Array tb = m["tab"];
		h.tab.assign(tb.ptr(), tb.ptr() + tb.size());
		if (h.tab.size() < 2) {
			return false;
		}
		maos.push_back(h);
	}
	if (vol && giro.size() < tempos.size()) {
		return false;
	}
	lp.assign(n, Vector3());
	lr.assign(n, Quaternion());
	g.assign(n, Transform3D());
	ok = true;
	return true;
}

// _quadro: quadro e fração (a fração passa por Vector2, float, como no GDScript)
void PilotoCpp::quadro(double tm, int &k, double &f) const {
	k = 0;
	while (k < (int)tempos.size() - 2 && tm > (double)tempos[k + 1]) {
		k += 1;
	}
	double fr = clampd((tm - (double)tempos[k]) / maxd((double)tempos[k + 1] - (double)tempos[k], 1e-6), 0.0, 1.0);
	f = (double)(real_t)fr;
}

double PilotoCpp::giro_volante(double s) const {
	if (!ok || tempos.size() < 2 || giro.size() < tempos.size()) {
		return 0.0;   // sem o volante (o GDScript não chama assim: _cpp_vol)
	}
	int k;
	double f;
	quadro(absd(s) * dur, k, f);
	double gv = lerpd(giro[k], giro[k + 1], f);
	return -s > 0.0 ? -gv : gv;
}

void PilotoCpp::anima(double s) {
	double s_jogo = -s;
	bool e = s_jogo > 0.0;
	int k;
	double f;
	quadro(absd(s_jogo) * dur, k, f);
	for (int b = 0; b < n; b++) {
		int src = e ? esp[b] : b;
		Vector3 p = pos[k][src].lerp(pos[k + 1][src], (real_t)f);
		Quaternion r = rot[k][src].slerp(rot[k + 1][src], (real_t)f);
		if (e) {
			p.x = -p.x;
			r = Quaternion(r.x, -r.y, -r.z, r.w);
		}
		lp[b] = p;
		lr[b] = r;
	}
}

// _cotovelo_ang
Vector3 PilotoCpp::cotovelo_ang(const Vector3 &a, const Vector3 &w, double l1, double l2, double th,
		const Vector3 &fora, const Vector3 &ref) const {
	Vector3 para = w - a;
	double d = clampd(para.length(), absd(l1 - l2) + 1e-4, l1 + l2 - 1e-4);
	Vector3 dir = para.normalized();
	Vector3 baixo = Vector3(0, -1, 0) - dir * Vector3(0, -1, 0).dot(dir);
	Vector3 polo;
	if ((double)baixo.length_squared() > 1e-8) {
		baixo = baixo.normalized();
		Vector3 lado = dir.cross(baixo);
		if ((double)lado.dot(fora) < 0.0) {
			lado = -lado;
		}
		double t = clampd(th, -deg_to_rad(COTOVELO_DENTRO), deg_to_rad(COTOVELO_FORA));
		polo = baixo * (real_t)std::cos(t) + lado * (real_t)std::sin(t);
	} else {
		polo = ref - dir * ref.dot(dir);
		if ((double)polo.length_squared() < 1e-10) {
			polo = dir.cross(ve);
		}
		polo = polo.normalized();
	}
	double x = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d);
	return a + dir * (real_t)x + polo * (real_t)std::sqrt(maxd(l1 * l1 - x * x, 0.0));
}

// _segura_volante (caminho da tabela)
void PilotoCpp::segura_volante(double giro_, double s, double &alcance) {
	for (int b = 0; b < n; b++) {
		Transform3D t(Basis(lr[b]), lp[b]);
		g[b] = pais[b] < 0 ? t : g[pais[b]] * t;
	}
	Basis rotb(ve, (real_t)giro_);
	Transform3D gira(rotb, vc - rotb.xform(vc));
	for (const Mao &m : maos) {
		Transform3D alvo = gira * m.pega;
		int sup = m.sup, inf = m.inf, mao = m.mao;
		Vector3 a = g[sup].origin;
		Vector3 b0 = g[inf].origin;
		Vector3 w0 = g[mao].origin;
		double l1 = a.distance_to(b0);
		double l2 = b0.distance_to(w0);
		int omb = pais[sup];
		Vector3 s0 = g[omb].origin;
		double alc = (l1 + l2) * 0.98;
		alcance = maxd(alcance, (double)(alvo.origin - a).length() / (l1 + l2));
		Vector3 eixo = (a - s0).cross(alvo.origin - s0);
		if ((double)(alvo.origin - a).length() > alc && (double)eixo.length_squared() > 1e-10) {
			eixo = eixo.normalized();
			double lo = 0.0;
			double hi_ = deg_to_rad(35.0);
			for (int it = 0; it < 12; it++) {
				double meio = (lo + hi_) * 0.5;
				if ((double)(alvo.origin - (s0 + Basis(eixo, (real_t)meio).xform(a - s0))).length() > alc) {
					lo = meio;
				} else {
					hi_ = meio;
				}
			}
			Basis q(eixo, (real_t)hi_);
			lr[omb] = (g[pais[omb]].basis.inverse() * (q * g[omb].basis)).get_rotation_quaternion();
			int os_[4] = { omb, sup, inf, mao };
			for (int o : os_) {
				g[o] = Transform3D(q * g[o].basis, s0 + q.xform(g[o].origin - s0));
			}
			a = g[sup].origin;
			b0 = g[inf].origin;
			w0 = g[mao].origin;
		}
		Vector3 fora((real_t)signd((double)a.x - (double)g[pais[omb]].origin.x), 0, 0);
		Vector3 punho = alvo.xform(m.cent);
		Vector3 raio_p = punho - vc;
		raio_p = (raio_p - ve * raio_p.dot(ve)).normalized();
		Vector3 tg = ve.cross(raio_p).normalized();
		int ts = (int)m.tab.size();
		double x = clampd((s + 1.0) * 0.5, 0.0, 1.0) * (ts - 1);
		int k0 = (int)x < ts - 2 ? (int)x : ts - 2;
		Vector3 sol = m.tab[k0].lerp(m.tab[k0 + 1], (real_t)(x - k0));
		Basis rr = Basis(raio_p, sol.y) * Basis(tg, sol.x);
		alvo = Transform3D(rr * alvo.basis, punho + rr.xform(alvo.origin - punho));
		Vector3 para = alvo.origin - a;
		double d = clampd(para.length(), absd(l1 - l2) + 1e-4, l1 + l2 - 1e-4);
		Vector3 dir = para.normalized();
		Vector3 cot = cotovelo_ang(a, alvo.origin, l1, l2, sol.z, fora, b0 - a);
		Quaternion r1((b0 - a).normalized(), (cot - a).normalized());
		Vector3 w1 = cot + r1.xform(w0 - b0);
		Vector3 ponta = a + dir * (real_t)d;
		Quaternion r2((w1 - cot).normalized(), (ponta - cot).normalized());
		Basis b_sup = Basis(r1) * g[sup].basis;
		Basis b_inf = Basis(r2 * r1) * g[inf].basis;
		Vector3 f = (ponta - cot).normalized();
		Quaternion qq = (alvo.basis * (b_inf * m.rel0).inverse()).get_rotation_quaternion();
		double tor = UtilityFunctions::wrapf(2.0 * std::atan2((double)Vector3(qq.x, qq.y, qq.z).dot(f), (double)qq.w), -PI_, PI_);
		b_inf = Basis(f, (real_t)(tor * TORCAO_ANTEBRACO)) * b_inf;
		lr[sup] = (g[pais[sup]].basis.inverse() * b_sup).get_rotation_quaternion();
		lr[inf] = (b_sup.inverse() * b_inf).get_rotation_quaternion();
		lr[mao] = (b_inf.inverse() * alvo.basis).get_rotation_quaternion();
	}
}

// pose: false = não configurado (o GDScript faz)
bool PilotoCpp::pose(double s, double extra) {
	if (!ok) {
		return false;
	}
	Skeleton3D *sk = Object::cast_to<Skeleton3D>(ObjectDB::get_instance(skel_id));
	Object *pil = ObjectDB::get_instance(pil_id);
	if (sk == nullptr || pil == nullptr) {
		return false;
	}
	anima(s);
	if (vol) {
		double alcance = pil->get("alcance");
		segura_volante(giro_volante(s) + extra, s, alcance);
		pil->set("alcance", alcance);
	}
	for (int b = 0; b < n; b++) {
		sk->set_bone_pose_position(b, lp[b]);
		sk->set_bone_pose_rotation(b, lr[b]);
	}
	if (cabeca >= 0) {
		bool sem = pil->get("sem_cabeca");
		sk->set_bone_pose_scale(cabeca, Vector3(1, 1, 1) * (real_t)(sem ? 0.001 : 1.0));
	}
	return true;
}


// ------------------------------------------------- piloto do ATV (pose_atv)
// configurar_atv: copia os clipes do ATV_Riding e os ossos dos braços do
// piloto.gd (carregar_atv). Precisa do configurar antes (pais, espelho)
bool PilotoCpp::configurar_atv(Object *pil) {
	atv = false;
	if (pil == nullptr || n == 0) {
		return false;
	}
	Array cps = pil->get("_cp");
	Array crs = pil->get("_cr");
	Array bracos = pil->get("_braco_atv");
	PackedInt32Array mb = pil->get("_mascara_base");
	if (cps.size() != 11 || crs.size() != 11 || bracos.size() != 2) {
		return false;
	}
	mascara_base.clear();
	for (int64_t k = 0; k < mb.size(); k++) {
		int b = mb.ptr()[k];
		if (b < 0 || b >= n) {
			return false;
		}
		mascara_base.push_back(b);
	}
	cp.assign(11, {});
	cr.assign(11, {});
	for (int c = 0; c < 11; c++) {
		Array qp = cps[c];
		Array qr = crs[c];
		if (qp.size() < 2) {
			return false;
		}
		for (int k = 0; k < 2; k++) {
			Array bp = qp[k];
			Array br = qr[k];
			std::vector<Vector3> vp(n);
			std::vector<Quaternion> vr(n);
			for (int b = 0; b < n; b++) {
				vp[b] = bp[b];
				vr[b] = br[b];
			}
			cp[c].push_back(vp);
			cr[c].push_back(vr);
		}
	}
	for (int m = 0; m < 2; m++) {
		Array o = bracos[m];
		for (int j = 0; j < 3; j++) {
			braco[m][j] = (int)(int64_t)o[j];
		}
	}
	lp.assign(n, Vector3());
	lr.assign(n, Quaternion());
	g.assign(n, Transform3D());
	carregar_manobras(pil);
	atv = true;
	return true;
}

// manobras (piloto.gd _carregar_manobras: ATV_Stunts no ATV, Bike_Stunts
// na moto): pode faltar (sem o arquivo)
void PilotoCpp::carregar_manobras(Object *pil) {
	mp.clear();
	mr.clear();
	mt.clear();
	Array mps = pil->get("_mp");
	Array mrs = pil->get("_mr");
	Array mts = pil->get("_mt");
	mid = pil->get("_mid");
	for (int64_t k = 0; k < mps.size() && k < mrs.size() && k < mts.size(); k++) {
		Array qp = mps[k];
		Array qr = mrs[k];
		PackedFloat32Array tt = mts[k];
		std::vector<std::vector<Vector3>> vq;
		std::vector<std::vector<Quaternion>> rq;
		for (int64_t q = 0; q < qp.size(); q++) {
			Array bp = qp[q];
			Array br = qr[q];
			std::vector<Vector3> vp(n);
			std::vector<Quaternion> vr(n);
			for (int b = 0; b < n; b++) {
				vp[b] = bp[b];
				vr[b] = br[b];
			}
			vq.push_back(vp);
			rq.push_back(vr);
		}
		mp.push_back(vq);
		mr.push_back(rq);
		const float *pt = tt.ptr();
		mt.push_back(std::vector<float>(pt, pt + tt.size()));
	}
}

// _clipe_manobra: o clipe no tempo t, entre os 2 quadros vizinhos
void PilotoCpp::clipe_manobra(int c, double t, Pose &o) const {
	const std::vector<float> &tt = mt[c];
	int nq = (int)tt.size();
	int k = 0;
	while (k < nq - 2 && tt[k + 1] <= t) {
		k++;
	}
	double f = 0.0;
	if (nq > 1 && tt[k + 1] > tt[k]) {
		f = (t - tt[k]) / (tt[k + 1] - tt[k]);
		f = f < 0.0 ? 0.0 : (f > 1.0 ? 1.0 : f);
	}
	int k1 = k + 1 < nq ? k + 1 : nq - 1;
	o.p.resize(n);
	o.r.resize(n);
	for (int b = 0; b < n; b++) {
		o.p[b] = mp[c][k][b].lerp(mp[c][k1][b], (real_t)f);
		o.r[b] = mr[c][k][b].slerp(mr[c][k1][b], (real_t)f);
	}
}

// _entrada_manobra (0 pilotagem, 1 principal, 2 saída)
void PilotoCpp::entrada_manobra(int k, const Pose &pil, const Array &mb, Pose &o) const {
	if (k == 0) {
		o = pil;
		return;
	}
	String nome = mb[k == 1 ? 3 : 5];
	if (!mid.has(nome)) {
		o = pil;
		return;
	}
	int c = (int)(int64_t)mid[nome];
	if (c < 0 || c >= (int)mp.size()) {
		o = pil;
		return;
	}
	clipe_manobra(c, (double)mb[k == 1 ? 4 : 6], o);
}

// _clipe_atv: entre os 2 quadros em linha reta sem normalizar (0x22f230)
void PilotoCpp::clipe_atv(int c, double f, bool espelha, Pose &o) const {
	amostra(cp[c][0], cp[c][1], cr[c][0], cr[c][1], f, espelha, o, true);
}

// _clipe_moto: o clipe na fração fr da duração, entre os 2 quadros vizinhos
// (quatérnio em linha reta sem normalizar, como o jogo)
void PilotoCpp::clipe_moto(int c, double fr, bool espelha, Pose &o) const {
	const std::vector<float> &tt = kt[c];
	double t = fr * kd[c];
	int nq = (int)tt.size();
	int k = 0;
	while (k < nq - 2 && tt[k + 1] <= t) {
		k++;
	}
	double f = 0.0;
	if (nq > 1 && tt[k + 1] > tt[k]) {
		f = (t - tt[k]) / (tt[k + 1] - tt[k]);
		f = f < 0.0 ? 0.0 : (f > 1.0 ? 1.0 : f);
	}
	int k1 = k + 1 < nq ? k + 1 : nq - 1;
	amostra(kp[c][k], kp[c][k1], kr[c][k], kr[c][k1], f, espelha, o, true);
}

// _amostra: entre 2 quadros, espelhado como no STEER_LEFT (linear = o
// quatérnio em linha reta sem normalizar, o jogo; senão slerp, as manobras)
void PilotoCpp::amostra(const std::vector<Vector3> &p0, const std::vector<Vector3> &p1,
		const std::vector<Quaternion> &r0, const std::vector<Quaternion> &r1,
		double f, bool espelha, Pose &o, bool linear) const {
	o.p.resize(n);
	o.r.resize(n);
	for (int b = 0; b < n; b++) {
		int src = espelha ? esp[b] : b;
		Vector3 p = p0[src].lerp(p1[src], (real_t)f);
		Quaternion r = linear ? r0[src] + (r1[src] - r0[src]) * (real_t)f : r0[src].slerp(r1[src], (real_t)f);
		if (espelha) {
			p.x = -p.x;
			r = Quaternion(r.x, -r.y, -r.z, r.w);
		}
		o.p[b] = p;
		o.r[b] = r;
	}
}

// _mistura_atv: slerp (manobra; o grafo de pilotagem usa o mx = 0x230ad8)
void PilotoCpp::mistura_atv(const Pose &a, const Pose &b, double w, Pose &o) {
	if (w <= 0.0) {
		o = a;
		return;
	}
	if (w >= 1.0) {
		o = b;
		return;
	}
	size_t m = a.p.size();
	o.p.resize(m);
	o.r.resize(m);
	for (size_t k = 0; k < m; k++) {
		o.p[k] = a.p[k].lerp(b.p[k], (real_t)w);
		o.r[k] = a.r[k].slerp(b.r[k], (real_t)w);
	}
}

// _ik_mao
void PilotoCpp::ik_mao(const int *ossos, const Vector3 &alvo, double peso) {
	if (peso <= 0.0) {
		return;
	}
	int sup = ossos[0], inf = ossos[1], palma = ossos[2];
	Quaternion antes_sup = lr[sup], antes_inf = lr[inf];
	for (int b = 0; b < n; b++) {
		Transform3D t(Basis(lr[b]), lp[b]);
		g[b] = pais[b] < 0 ? t : g[pais[b]] * t;
	}
	Vector3 s = g[sup].origin, e = g[inf].origin, p = g[palma].origin;
	double a = e.distance_to(s);
	double bb = p.distance_to(e);
	Vector3 para = alvo - s;
	double c = para.length();
	double lo = std::abs(a - bb) + 1e-4, hi = a + bb - 1e-4;
	c = c < lo ? lo : (c > hi ? hi : c);
	Vector3 nn = (e - s).cross(p - s);
	if (nn.length_squared() < 1e-10) {
		nn = (e - s).cross(Vector3(0, 1, 0));
	}
	nn = nn.normalized();
	Vector3 dir = para.normalized();
	double cs = (a * a + c * c - bb * bb) / (2.0 * a * c);
	cs = cs < -1.0 ? -1.0 : (cs > 1.0 ? 1.0 : cs);
	double ang = std::acos(cs);
	Vector3 e2 = s + dir.rotated(nn, (real_t)-ang) * (real_t)a;   // giro negativo (piloto.gd)
	Quaternion q1((e - s).normalized(), (e2 - s).normalized());
	Quaternion r_sup = q1 * g[sup].basis.get_rotation_quaternion();
	Quaternion r_pai_sup = g[pais[sup]].basis.get_rotation_quaternion();
	lr[sup] = (r_pai_sup.inverse() * r_sup).normalized();
	Vector3 p1 = e2 + q1.xform(p - e);
	Quaternion q2((p1 - e2).normalized(), (alvo - e2).normalized());
	Quaternion r_inf = q2 * q1 * g[inf].basis.get_rotation_quaternion();
	lr[inf] = (r_sup.inverse() * r_inf).normalized();
	if (peso < 1.0) {               // entrando / saindo (0.05 s, 0x194bb0)
		lr[sup] = antes_sup.slerp(lr[sup], (real_t)peso);
		lr[inf] = antes_inf.slerp(lr[inf], (real_t)peso);
	}
}

// _saida_atv: o ATV não tem Mask_Base; os dedos e panos ficam no
// TURN_CENTRE_SLOW quadro 0 sem espelho (matrizes da RAM); normaliza no fim
void PilotoCpp::saida_atv(Pose &o) const {
	for (int b : mascara_base) {
		o.p[b] = cp[0][0][b];
		o.r[b] = cr[0][0][b];
	}
	for (Quaternion &q : o.r) {
		q = q.normalized();
	}
}

// pose_atv: false = não configurado (o GDScript faz). lod = o fator do jogo
// em todos os pesos (piloto.gd pose_atv)
bool PilotoCpp::pose_atv(double d, double r, double i, double ar, double vel, const Array &alvos, const Array &mb, double lod) {
	if (!atv) {
		return false;
	}
	Skeleton3D *sk = Object::cast_to<Skeleton3D>(ObjectDB::get_instance(skel_id));
	Object *pil = ObjectDB::get_instance(pil_id);
	if (sk == nullptr || pil == nullptr) {
		return false;
	}
	bool esp_d = d < 0.0;
	double f = std::abs(d);
	Pose x1, x2, n8, n9, n13, out;
	double wv = vel * lod, wa = ar * lod;
	if (wv <= 0.0) {
		clipe_atv(0, f, esp_d, n8);
	} else if (wv >= 1.0) {
		clipe_atv(1, f, esp_d, n8);
	} else {
		clipe_atv(0, f, esp_d, x1);
		clipe_atv(1, f, esp_d, x2);
		mx(&x1, &x2, wv, n8);
	}
	if (wa <= 0.0) {
		n9 = n8;
	} else {
		clipe_atv(2, f, esp_d, x1);
		mx(&n8, &x1, wa, n9);
	}
	double ia = std::abs(i);
	n13 = n9;
	if (ia > 0.0) {
		int gc = i >= 0.0 ? 7 : 9;
		Pose n10;
		clipe_atv(gc, f, esp_d, n10);
		if (wa > 0.0) {
			clipe_atv(gc + 1, f, esp_d, x1);
			Pose t;
			mx(&n10, &x1, wa, t);
			n10 = t;
		}
		mx(&n9, &n10, ia * lod, n13);
	}
	double r2 = 2.0 * r;
	r2 = r2 < -1.0 ? -1.0 : (r2 > 1.0 ? 1.0 : r2);
	int lento;
	bool esp_r;
	if (r2 > 0.0) {
		lento = esp_d ? 3 : 5;
		esp_r = false;
	} else {
		lento = esp_d ? 5 : 3;
		esp_r = true;
		r2 = -r2;
	}
	out = n13;
	if (r2 > 0.0) {
		Pose n11, n12;
		if (wv <= 0.0) {
			clipe_atv(lento, f, esp_r, n11);
		} else if (wv >= 1.0) {
			clipe_atv(lento + 1, f, esp_r, n11);
		} else {
			clipe_atv(lento, f, esp_r, x1);
			clipe_atv(lento + 1, f, esp_r, x2);
			mx(&x1, &x2, wv, n11);
		}
		mx(&n9, &n11, r2 * lod, n12);
		mx(&n13, &n12, r2 / (r2 + ia) * lod, out);
	}
	saida_atv(out);
	double w_ik[2] = { 1.0, 1.0 };
	manobra(out, mb, w_ik);
	aplicar_pose(sk, pil, out, alvos, w_ik);
	return true;
}

// manobra (nó 0x191de8, a entrada base+1 = a saída do grafo de pilotagem):
// mistura pilotagem / principal / saída, depois o IK de cada mão com o peso
// da máscara (piloto.gd _manobra)
void PilotoCpp::manobra(Pose &out, const Array &mb, double *w_ik) const {
	if (mb.size() < 9) {
		return;
	}
	Pose pa, pb, mixo;
	int ka = (int)(int64_t)mb[0], kb = (int)(int64_t)mb[1];
	entrada_manobra(ka, out, mb, pa);
	if (kb == ka) {
		pb = pa;
	} else {
		entrada_manobra(kb, out, mb, pb);
	}
	mistura_atv(pa, pb, (double)mb[2], mixo);
	out = mixo;
	w_ik[0] = (double)mb[7];
	w_ik[1] = (double)mb[8];
}

// _aplicar_pose
void PilotoCpp::aplicar_pose(Object *sko, Object *pil, const Pose &out, const Array &alvos, const double *w_ik) {
	Skeleton3D *sk = Object::cast_to<Skeleton3D>(sko);
	lp = out.p;
	lr = out.r;
	for (int64_t k = 0; k < alvos.size() && k < 2; k++) {
		ik_mao(braco[k], alvos[k], w_ik[k]);
	}
	for (int b = 0; b < n; b++) {
		sk->set_bone_pose_position(b, lp[b]);
		sk->set_bone_pose_rotation(b, lr[b]);
	}
	if (cabeca >= 0) {
		bool sem = pil->get("sem_cabeca");
		sk->set_bone_pose_scale(cabeca, Vector3(1, 1, 1) * (real_t)(sem ? 0.001 : 1.0));
	}
}


// ------------------------------------------------ piloto da moto (pose_moto)
// configurar_moto: copia os 14 clipes do Bike_Riding e os ossos dos braços
// do piloto.gd (carregar_moto). Precisa do configurar antes (pais, espelho)
bool PilotoCpp::configurar_moto(Object *pil) {
	moto = false;
	if (pil == nullptr || n == 0) {
		return false;
	}
	Array kps = pil->get("_kp");
	Array krs = pil->get("_kr");
	Array kts = pil->get("_kt");
	PackedFloat32Array kds = pil->get("_kd");
	Array bracos = pil->get("_braco_atv");
	PackedInt32Array mb = pil->get("_mascara_base");
	int nc = (int)kps.size();
	if (nc != 14 || krs.size() != nc || kts.size() != nc || kds.size() != nc || bracos.size() != 2) {
		return false;
	}
	kp.assign(nc, {});
	kr.assign(nc, {});
	kt.assign(nc, {});
	kd.assign(nc, 0.0f);
	for (int c = 0; c < nc; c++) {
		Array qp = kps[c];
		Array qr = krs[c];
		PackedFloat32Array tt = kts[c];
		if (qp.size() < 1 || qp.size() != qr.size() || tt.size() != qp.size()) {
			return false;
		}
		for (int64_t k = 0; k < qp.size(); k++) {
			Array bp = qp[k];
			Array br = qr[k];
			std::vector<Vector3> vp(n);
			std::vector<Quaternion> vr(n);
			for (int b = 0; b < n; b++) {
				vp[b] = bp[b];
				vr[b] = br[b];
			}
			kp[c].push_back(vp);
			kr[c].push_back(vr);
		}
		const float *pt = tt.ptr();
		kt[c] = std::vector<float>(pt, pt + tt.size());
		kd[c] = kds.ptr()[c];
	}
	for (int m = 0; m < 2; m++) {
		Array o = bracos[m];
		for (int j = 0; j < 3; j++) {
			braco[m][j] = (int)(int64_t)o[j];
		}
	}
	mascara_base.clear();
	for (int64_t k = 0; k < mb.size(); k++) {
		int b = mb.ptr()[k];
		if (b < 0 || b >= n) {
			return false;
		}
		mascara_base.push_back(b);
	}
	lp.assign(n, Vector3());
	lr.assign(n, Quaternion());
	g.assign(n, Transform3D());
	carregar_manobras(pil);
	moto = true;
	return true;
}

// _mx: 0x230ad8 sem calcular o lado que não entra (peso 0 ou 1); no meio
// o 0x22cd08: posição e quatérnio em linha reta, sem normalizar, com o B
// virado pro lado do A
void PilotoCpp::mx(const Pose *a, const Pose *b, double w, Pose &o) {
	if (w <= 0.0) {
		o = *a;
	} else if (w >= 1.0) {
		o = *b;
	} else {
		size_t m = a->p.size();
		o.p.resize(m);
		o.r.resize(m);
		real_t ww = (real_t)w;
		for (size_t k = 0; k < m; k++) {
			o.p[k] = a->p[k].lerp(b->p[k], ww);
			Quaternion rb = a->r[k].dot(b->r[k]) < 0.0f ? -b->r[k] : b->r[k];
			o.r[k] = a->r[k] + (rb - a->r[k]) * ww;
		}
	}
}

// _saida_moto: Merge_Mask (0x230430): os ossos da máscara base (dedos e
// panos) vêm do TURN_CENTRE_SLOW no tempo 0; normaliza no fim
void PilotoCpp::saida_moto(Pose &o) const {
	for (int b : mascara_base) {
		o.p[b] = kp[1][0][b];
		o.r[b] = kr[1][0][b];
	}
	for (Quaternion &q : o.r) {
		q = q.normalized();
	}
}

// pose_moto (grafo 0x18f1f8): false = não configurado (o GDScript faz).
// mb = a manobra (manobra_anima.pose), como no pose_atv
bool PilotoCpp::pose_moto(const PackedFloat32Array &st, const Array &alvos, const Array &mb) {
	if (!moto || st.size() < 21) {
		return false;
	}
	Skeleton3D *sk = Object::cast_to<Skeleton3D>(ObjectDB::get_instance(skel_id));
	Object *pil = ObjectDB::get_instance(pil_id);
	if (sk == nullptr || pil == nullptr) {
		return false;
	}
	const float *s = st.ptr();
	auto cl = [](double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); };
	double f14 = -(double)s[0];
	double lr_ = cl((double)s[1] * 0.75 + (double)s[8] * 0.75, -1.0, 1.0);
	double fb = cl((double)s[2] * 0.75 + (double)s[9] * 0.75, -1.0, 1.0);
	double pe = cl((double)s[3] * 0.75 + (double)s[10] * 0.75, 0.0, 1.0);
	double td = std::abs(f14);
	bool esp_d = f14 < 0.0;
	bool esp_l = lr_ < 0.0;
	double lra = std::abs(lr_);
	double f13 = esp_l ? -f14 : f14;
	f13 = f13 < 0.0 ? 0.0 : f13;
	bool frente = fb >= 0.0;
	double fba = std::abs(fb);
	double s4 = s[4], s5 = s[5], s7 = s[7], s19 = s[19];
	double w16 = s4 * lra;
	double w15 = std::abs(s5);
	bool q16 = s7 < 1.0;
	bool q12 = q16 && w16 < 1.0;
	bool q15 = q16 && w16 > 0.0;
	bool q8 = q12 && pe < 1.0;
	bool q11 = q12 && pe > 0.0;
	bool q4 = q8 && lra < 1.0;
	bool q7 = q8 && lra > 0.0;
	Pose a, b, n2, n4, n7, n8, n11, n12, n15, n16, n17, out;
	if (q16) {
		if (q12) {
			if (q8) {
				if (q4) {
					if (fba > 0.0) {
						if (frente) {
							clipe_moto(2, td, esp_d, n2);
						} else {
							if (s19 < 1.0) clipe_moto(3, td, esp_d, a);
							if (s19 > 0.0) clipe_moto(13, 0.0, false, b);
							mx(&a, &b, s19, n2);
						}
					}
					if (fba < 1.0) clipe_moto(1, td, esp_d, a);
					mx(&a, &n2, fba, n4);
				}
				if (q7) {
					if (fba < 1.0) clipe_moto(7, f13, esp_l, a);
					if (fba > 0.0) clipe_moto(frente ? 8 : 9, f13, esp_l, b);
					mx(&a, &b, fba, n7);
				}
				mx(&n4, &n7, lra, n8);
			}
			if (q11) {
				if (fba < 1.0) clipe_moto(4, td, esp_d, a);
				if (fba > 0.0) clipe_moto(frente ? 5 : 6, td, esp_d, b);
				mx(&a, &b, fba, n11);
			}
			mx(&n8, &n11, pe, n12);
		}
		if (q15) {
			if (w15 < 1.0) clipe_moto(10, f13, esp_l, a);
			if (w15 > 0.0) clipe_moto(s5 <= 0.0 ? 11 : 12, f13, esp_l, b);
			mx(&a, &b, w15, n15);
		}
		mx(&n12, &n15, w16, n16);
	}
	if (s7 > 0.0) {
		clipe_moto(0, (1.0 - f14) * 0.5, false, n17);
	}
	mx(&n16, &n17, s7, out);
	saida_moto(out);
	double w_ik[2] = { 1.0, 1.0 };
	manobra(out, mb, w_ik);
	aplicar_pose(sk, pil, out, alvos, w_ik);
	return true;
}
