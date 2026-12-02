#!/usr/bin/env python3
"""
Guzzfit MakeHuman CC0 Parametric 3D Mesh Builder (`etl/build_body_mesh.py`).

Builds:
  - preview/assets/guzzfit_body_male.glb
  - preview/assets/guzzfit_body_female.glb
  - GuzzFit/Resources/guzzfit_body_male.glb
  - GuzzFit/Resources/guzzfit_body_female.glb

Asset License: MakeHuman base mesh & targets are CC0 1.0 Universal
(https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md).
"""

from __future__ import annotations

import json
import math
import shutil
import struct
import urllib.request
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import pygltflib

REPO_ROOT = Path(__file__).resolve().parent.parent
CACHE_DIR = REPO_ROOT / "etl" / "raw_cache" / "makehuman"
PREVIEW_ASSETS = REPO_ROOT / "preview" / "assets"
IOS_RESOURCES = REPO_ROOT / "GuzzFit" / "Resources"

MH_RAW_BASE = "https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data"

MEASURE_TARGETS = {
    "chest_incr": "targets/measure/measure-bust-circ-incr.target",
    "chest_decr": "targets/measure/measure-bust-circ-decr.target",
    "waist_incr": "targets/measure/measure-waist-circ-incr.target",
    "waist_decr": "targets/measure/measure-waist-circ-decr.target",
    "hips_incr": "targets/measure/measure-hips-circ-incr.target",
    "hips_decr": "targets/measure/measure-hips-circ-decr.target",
    "arm_incr": "targets/measure/measure-upperarm-circ-incr.target",
    "arm_decr": "targets/measure/measure-upperarm-circ-decr.target",
    "thigh_incr": "targets/measure/measure-thigh-circ-incr.target",
    "thigh_decr": "targets/measure/measure-thigh-circ-decr.target",
    "calf_incr": "targets/measure/measure-calf-circ-incr.target",
    "calf_decr": "targets/measure/measure-calf-circ-decr.target",
    "shoulders_incr": "targets/measure/measure-shoulder-dist-incr.target",
    "neck_incr": "targets/measure/measure-neck-circ-incr.target",
}

MACRO_TARGETS = {
    "male_base": "targets/macrodetails/caucasian-male-young.target",
    "male_muscle": "targets/macrodetails/universal-male-young-maxmuscle-averageweight.target",
    "male_avg": "targets/macrodetails/universal-male-young-averagemuscle-averageweight.target",
    "female_base": "targets/macrodetails/caucasian-female-young.target",
    "female_avg": "targets/macrodetails/universal-female-young-averagemuscle-averageweight.target",
}


def download_cached(rel_path: str) -> Path:
    dest = CACHE_DIR / rel_path
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 100:
        return dest
    url = f"{MH_RAW_BASE}/{rel_path}"
    req = urllib.request.Request(url, headers={"User-Agent": "Guzzfit-Mesh-ETL/1.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        dest.write_bytes(resp.read())
    return dest


def load_obj_body(obj_path: Path) -> Tuple[np.ndarray, np.ndarray, Dict[int, int]]:
    """Loads `base.obj` and keeps ONLY the outer anatomical `'body'` group."""
    raw_verts: List[List[float]] = []
    body_faces: List[Tuple[int, int, int]] = []
    cur_group = "default"

    with obj_path.open("r", encoding="utf-8") as f:
        for line in f:
            if line.startswith("v "):
                parts = line.split()
                raw_verts.append([float(parts[1]), float(parts[2]), float(parts[3])])
            elif line.startswith("g "):
                cur_group = line.strip()[2:]
            elif line.startswith("f ") and cur_group == "body":
                idxs = [int(tok.split("/")[0]) - 1 for tok in line.split()[1:]]
                if len(idxs) == 3:
                    body_faces.append((idxs[0], idxs[1], idxs[2]))
                elif len(idxs) == 4:
                    body_faces.append((idxs[0], idxs[1], idxs[2]))
                    body_faces.append((idxs[0], idxs[2], idxs[3]))

    used_orig = sorted({i for tri in body_faces for i in tri})
    orig_to_compact = {orig: new_i for new_i, orig in enumerate(used_orig)}
    compact_verts = np.array([raw_verts[i] for i in used_orig], dtype=np.float32)
    compact_tris = np.array(
        [[orig_to_compact[a], orig_to_compact[b], orig_to_compact[c]] for a, b, c in body_faces],
        dtype=np.uint32,
    )
    return compact_verts, compact_tris, orig_to_compact


def load_target_deltas(target_path: Path, orig_to_compact: Dict[int, int], num_compact: int) -> np.ndarray:
    deltas = np.zeros((num_compact, 3), dtype=np.float32)
    with target_path.open("r", encoding="utf-8") as f:
        for line in f:
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            parts = s.split()
            if len(parts) < 4:
                continue
            orig_idx = int(parts[0])
            c_idx = orig_to_compact.get(orig_idx)
            if c_idx is not None:
                deltas[c_idx, 0] = float(parts[1])
                deltas[c_idx, 1] = float(parts[2])
                deltas[c_idx, 2] = float(parts[3])
    return deltas


def compute_smooth_normals(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    normals = np.zeros_like(verts, dtype=np.float32)
    v0 = verts[tris[:, 0]]
    v1 = verts[tris[:, 1]]
    v2 = verts[tris[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0)
    np.add.at(normals, tris[:, 0], fn)
    np.add.at(normals, tris[:, 1], fn)
    np.add.at(normals, tris[:, 2], fn)
    norms = np.linalg.norm(normals, axis=1, keepdims=True)
    norms = np.where(norms > 1e-8, norms, 1.0)
    return (normals / norms).astype(np.float32)


def ring_circumference_cm(verts_m: np.ndarray, y_norm: float, x_abs_max: float = 0.25, x_center: float | None = None) -> float:
    """Estimates horizontal perimeter (cm) of a horizontal cross-section ring via polar convex boundary."""
    min_y = float(verts_m[:, 1].min())
    max_y = float(verts_m[:, 1].max())
    y_target = min_y + y_norm * (max_y - min_y)
    band = np.abs(verts_m[:, 1] - y_target) < 0.025
    if x_center is not None:
        band &= np.abs(verts_m[:, 0] - x_center) < x_abs_max
    else:
        band &= np.abs(verts_m[:, 0]) < x_abs_max
    pts = verts_m[band]
    if len(pts) < 8:
        return 0.0
    cx = float(pts[:, 0].mean())
    cz = float(pts[:, 2].mean())
    angles = np.arctan2(pts[:, 2] - cz, pts[:, 0] - cx)
    order = np.argsort(angles)
    # Bin by 24 angular sectors taking max radius for clean outer skin perimeter
    sectors = np.linspace(-math.pi, math.pi, 25)
    ring_pts = []
    for k in range(24):
        mask = (angles >= sectors[k]) & (angles < sectors[k + 1])
        if np.any(mask):
            sub = pts[mask]
            r2 = (sub[:, 0] - cx) ** 2 + (sub[:, 2] - cz) ** 2
            best = sub[int(np.argmax(r2))]
            ring_pts.append((best[0], best[2]))
    if len(ring_pts) < 6:
        return 0.0
    perim = 0.0
    for i in range(len(ring_pts)):
        x1, z1 = ring_pts[i]
        x2, z2 = ring_pts[(i + 1) % len(ring_pts)]
        perim += math.hypot(x2 - x1, z2 - z1)
    return round(perim * 100.0, 2)


def export_glb(
    out_path: Path,
    verts_m: np.ndarray,
    tris: np.ndarray,
    morph_deltas_m: Dict[str, np.ndarray],
    calibration_meta: dict,
) -> None:
    normals = compute_smooth_normals(verts_m, tris)
    pos_bytes = verts_m.astype(np.float32).tobytes()
    norm_bytes = normals.astype(np.float32).tobytes()
    idx_bytes = tris.astype(np.uint32).tobytes()

    blob = bytearray()
    buffer_views = []
    accessors = []

    def push_data(raw: bytes, target: int, comp_type: int, acc_type: str, count: int, vmin=None, vmax=None) -> int:
        offset = len(blob)
        blob.extend(raw)
        while len(blob) % 4 != 0:
            blob.append(0)
        bv_idx = len(buffer_views)
        buffer_views.append(pygltflib.BufferView(buffer=0, byteOffset=offset, byteLength=len(raw), target=target))
        acc_idx = len(accessors)
        acc = pygltflib.Accessor(
            bufferView=bv_idx,
            componentType=comp_type,
            count=count,
            type=acc_type,
            min=vmin,
            max=vmax,
        )
        accessors.append(acc)
        return acc_idx

    pos_min = verts_m.min(axis=0).astype(float).tolist()
    pos_max = verts_m.max(axis=0).astype(float).tolist()
    pos_acc = push_data(pos_bytes, pygltflib.ARRAY_BUFFER, pygltflib.FLOAT, "VEC3", len(verts_m), pos_min, pos_max)
    norm_acc = push_data(norm_bytes, pygltflib.ARRAY_BUFFER, pygltflib.FLOAT, "VEC3", len(normals))
    idx_acc = push_data(idx_bytes, pygltflib.ELEMENT_ARRAY_BUFFER, pygltflib.UNSIGNED_INT, "SCALAR", int(tris.size))

    target_names = list(morph_deltas_m.keys())
    targets = []
    for name in target_names:
        d = morph_deltas_m[name].astype(np.float32)
        d_min = d.min(axis=0).astype(float).tolist()
        d_max = d.max(axis=0).astype(float).tolist()
        d_acc = push_data(d.tobytes(), pygltflib.ARRAY_BUFFER, pygltflib.FLOAT, "VEC3", len(d), d_min, d_max)
        targets.append(pygltflib.Attributes(POSITION=d_acc))

    mat = pygltflib.Material(
        name="GuzzfitBodyMat",
        pbrMetallicRoughness=pygltflib.PbrMetallicRoughness(
            baseColorFactor=[0.27, 0.30, 0.36, 1.0],
            metallicFactor=0.22,
            roughnessFactor=0.52,
        ),
    )

    prim = pygltflib.Primitive(
        attributes=pygltflib.Attributes(POSITION=pos_acc, NORMAL=norm_acc),
        indices=idx_acc,
        material=0,
        targets=targets,
    )

    mesh = pygltflib.Mesh(
        name="GuzzfitBody",
        primitives=[prim],
        weights=[0.0] * len(target_names),
        extras={"targetNames": target_names, "calibration": calibration_meta},
    )

    gltf = pygltflib.GLTF2(
        asset=pygltflib.Asset(version="2.0", generator="Guzzfit-MakeHuman-CC0-ETL", extras={"calibration": calibration_meta}),
        scenes=[pygltflib.Scene(nodes=[0])],
        scene=0,
        nodes=[pygltflib.Node(mesh=0, name="GuzzfitBodyNode")],
        meshes=[mesh],
        materials=[mat],
        accessors=accessors,
        bufferViews=buffer_views,
        buffers=[pygltflib.Buffer(byteLength=len(blob))],
    )
    gltf.set_binary_blob(bytes(blob))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    gltf.save_binary(str(out_path))


def build_variant(
    sex: str,
    base_verts_dm: np.ndarray,
    tris: np.ndarray,
    orig_to_compact: Dict[int, int],
    macro_deltas: Dict[str, np.ndarray],
    measure_deltas: Dict[str, np.ndarray],
    out_preview: Path,
    out_ios: Path,
) -> None:
    verts = base_verts_dm.copy()
    if sex == "male":
        verts += (
            1.00 * macro_deltas["male_base"]
            + 0.40 * macro_deltas["male_avg"]
            + 0.25 * macro_deltas["male_muscle"]
            + 0.35 * measure_deltas["shoulders_incr"]
            + 0.35 * measure_deltas["hips_decr"]
        )
    else:
        verts += 1.00 * macro_deltas["female_base"] + 0.45 * macro_deltas["female_avg"]

    # Convert decimeters -> meters standing upright with feet at y = 0.0
    min_y = float(verts[:, 1].min())
    verts_m = (verts - np.array([0.0, min_y, 0.0], dtype=np.float32)) * 0.1

    morphs_m: Dict[str, np.ndarray] = {}
    for k, d_dm in measure_deltas.items():
        morphs_m[k] = (d_dm * 0.1).astype(np.float32)
    if sex == "male":
        morphs_m["muscle"] = ((macro_deltas["male_muscle"] - macro_deltas["male_avg"]) * 0.1).astype(np.float32)

    # Measure base circumferences & target sensitivities (cm) at 1.0 weight
    height_cm = round(float(verts_m[:, 1].max() - verts_m[:, 1].min()) * 100.0, 2)
    zones = {
        "chest": (0.72, 0.21, None),
        "waist": (0.59, 0.19, None),
        "hips": (0.50, 0.21, None),
        "thigh": (0.41, 0.13, 0.10),
        "calf": (0.20, 0.10, 0.10),
    }
    base_cm = {z: ring_circumference_cm(verts_m, yn, xr, xc) for z, (yn, xr, xc) in zones.items()}
    # Measure delta cm at +1.0 for each zone
    delta_cm: Dict[str, float] = {}
    for z, (yn, xr, xc) in zones.items():
        inc_key = f"{z}_incr"
        if inc_key in morphs_m:
            mod_cm = ring_circumference_cm(verts_m + morphs_m[inc_key], yn, xr, xc)
            delta_cm[inc_key] = round(mod_cm - base_cm[z], 2)
        dec_key = f"{z}_decr"
        if dec_key in morphs_m:
            mod_cm = ring_circumference_cm(verts_m + morphs_m[dec_key], yn, xr, xc)
            delta_cm[dec_key] = round(mod_cm - base_cm[z], 2)

    meta = {
        "sex": sex,
        "license": "CC0-1.0 (MakeHuman)",
        "baseHeightCm": height_cm,
        "baseCircumferenceCm": base_cm,
        "morphDeltaCm": delta_cm,
    }
    export_glb(out_preview, verts_m, tris, morphs_m, meta)
    out_ios.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(out_preview, out_ios)
    print(f"[MESH] Built {out_preview.name} ({out_preview.stat().st_size / 1024:.1f} KB) | height={height_cm}cm | baseCm={base_cm} | deltaCm={delta_cm}")


def main() -> None:
    obj_path = download_cached("3dobjs/base.obj")
    verts_dm, tris, orig_to_compact = load_obj_body(obj_path)
    n = len(verts_dm)

    macro_deltas = {}
    for k, rel in MACRO_TARGETS.items():
        p = download_cached(rel)
        macro_deltas[k] = load_target_deltas(p, orig_to_compact, n)

    measure_deltas = {}
    for k, rel in MEASURE_TARGETS.items():
        p = download_cached(rel)
        measure_deltas[k] = load_target_deltas(p, orig_to_compact, n)

    build_variant(
        "male", verts_dm, tris, orig_to_compact, macro_deltas, measure_deltas,
        PREVIEW_ASSETS / "guzzfit_body_male.glb",
        IOS_RESOURCES / "guzzfit_body_male.glb",
    )
    build_variant(
        "female", verts_dm, tris, orig_to_compact, macro_deltas, measure_deltas,
        PREVIEW_ASSETS / "guzzfit_body_female.glb",
        IOS_RESOURCES / "guzzfit_body_female.glb",
    )

    legacy_xbot = PREVIEW_ASSETS / "guzzfit_body.glb"
    if legacy_xbot.exists():
        legacy_xbot.unlink()
        print("[MESH] Removed legacy Mixamo guzzfit_body.glb (Xbot)")


if __name__ == "__main__":
    main()
