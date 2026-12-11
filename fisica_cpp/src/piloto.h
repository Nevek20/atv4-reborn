// Pose do piloto em C++ (carro/piloto/piloto.gd usa quando a biblioteca existe).
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/object_id.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/quaternion.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <vector>

namespace godot {

class PilotoCpp : public RefCounted {
	GDCLASS(PilotoCpp, RefCounted)

	struct Mao {
		int sup = 0, inf = 0, mao = 0;
		Vector3 cent;
		Transform3D pega;
		Basis rel0;
		std::vector<Vector3> tab;
	};

	bool ok = false;
	ObjectID pil_id, skel_id;
	int n = 0;
	std::vector<int> pais, esp;
	std::vector<float> tempos, giro;
	double dur = 0.0;
	std::vector<std::vector<Vector3>> pos;
	std::vector<std::vector<Quaternion>> rot;
	bool vol = false;
	Vector3 vc, ve;
	int cabeca = -1;
	std::vector<Mao> maos;
	std::vector<Vector3> lp;
	std::vector<Quaternion> lr;
	std::vector<Transform3D> g;

	void quadro(double tm, int &k, double &f) const;
	void anima(double s);
	Vector3 cotovelo_ang(const Vector3 &a, const Vector3 &w, double l1, double l2, double th,
			const Vector3 &fora, const Vector3 &ref) const;
	void segura_volante(double giro, double s, double &alcance);

	// piloto do ATV (pose_atv do piloto.gd: ATV_Riding, grafo do 0x18d5d0)
	struct Pose {
		std::vector<Vector3> p;
		std::vector<Quaternion> r;
	};
	bool atv = false;
	std::vector<std::vector<std::vector<Vector3>>> cp;      // [clipe][quadro][osso]
	std::vector<std::vector<std::vector<Quaternion>>> cr;
	int braco[2][3] = { { 0, 0, 0 }, { 0, 0, 0 } };         // [mão][braço, antebraço, palma]
	void clipe_atv(int c, double f, bool espelha, Pose &o) const;
	void saida_atv(Pose &o) const;
	static void mistura_atv(const Pose &a, const Pose &b, double w, Pose &o);
	void ik_mao(const int *ossos, const Vector3 &alvo, double peso = 1.0);
	// manobras (ATV_Stunts / Bike_Stunts; carro/piloto/manobra_anima.gd diz clipe, tempo e mistura)
	std::vector<std::vector<std::vector<Vector3>>> mp;      // [clipe][quadro][osso]
	std::vector<std::vector<std::vector<Quaternion>>> mr;
	std::vector<std::vector<float>> mt;                     // [clipe] tempos
	Dictionary mid;                                          // nome -> clipe
	void clipe_manobra(int c, double t, Pose &o) const;
	void entrada_manobra(int k, const Pose &pil, const Array &mb, Pose &o) const;
	void carregar_manobras(Object *pil);
	void manobra(Pose &out, const Array &mb, double *w_ik) const;
	// a pose do grafo no esqueleto, com o IK de cada mão (_aplicar_pose)
	void aplicar_pose(Object *sk, Object *pil, const Pose &out, const Array &alvos, const double *w_ik);
	// piloto da moto (pose_moto do piloto.gd: Bike_Riding, grafo do 0x18f1f8)
	bool moto = false;
	std::vector<std::vector<std::vector<Vector3>>> kp;      // [clipe][quadro][osso]
	std::vector<std::vector<std::vector<Quaternion>>> kr;
	std::vector<std::vector<float>> kt;                     // [clipe] tempos
	std::vector<float> kd;                                  // [clipe] duração
	void clipe_moto(int c, double fr, bool espelha, Pose &o) const;
	std::vector<int> mascara_base;                          // dedos e panos (Mask_Base da moto, fixos no ATV)
	static void mx(const Pose *a, const Pose *b, double w, Pose &o);
	void saida_moto(Pose &o) const;
	void amostra(const std::vector<Vector3> &p0, const std::vector<Vector3> &p1,
			const std::vector<Quaternion> &r0, const std::vector<Quaternion> &r1,
			double f, bool espelha, Pose &o, bool linear = false) const;

protected:
	static void _bind_methods();

public:
	bool configurar(Object *piloto);
	bool pose(double s, double extra);
	double giro_volante(double s) const;
	bool configurar_atv(Object *piloto);
	bool pose_atv(double d, double r, double i, double ar, double vel, const Array &alvos, const Array &mb, double lod = 1.0);
	bool configurar_moto(Object *piloto);
	bool pose_moto(const PackedFloat32Array &s, const Array &alvos, const Array &mb = Array());
};

} // namespace godot
