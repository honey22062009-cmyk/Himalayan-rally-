import math
import os
import numpy as np
import trimesh
from PIL import Image, ImageFilter
from trimesh.visual.material import PBRMaterial

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VEHICLES = os.path.join(ROOT, "assets", "models", "vehicles")
TEXTURES = os.path.join(ROOT, "assets", "textures")
os.makedirs(VEHICLES, exist_ok=True)
os.makedirs(TEXTURES, exist_ok=True)

def make_texture(filename, base_rgb, grain, seed, crack=False):
    rng = np.random.default_rng(seed)
    size = 512
    low = rng.normal(0, 1, (64, 64)).astype(np.float32)
    low_img = Image.fromarray(np.uint8(np.clip((low + 3.5) * 36, 0, 255))).resize((size, size), Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(2))
    broad = (np.asarray(low_img).astype(np.float32) - 126.0) * 0.11
    fine = rng.normal(0, grain, (size, size)).astype(np.float32)
    rgb = np.zeros((size, size, 3), dtype=np.uint8)
    for c in range(3):
        plane = np.clip(base_rgb[c] + broad + fine, 0, 255)
        rgb[:, :, c] = plane.astype(np.uint8)
    image = Image.fromarray(rgb, "RGB")
    if crack:
        from PIL import ImageDraw
        draw = ImageDraw.Draw(image, "RGBA")
        for _ in range(85):
            x, y = int(rng.integers(0, size)), int(rng.integers(0, size))
            length = int(rng.integers(5, 38))
            end = (x + int(rng.integers(-10, 11)), y + length)
            draw.line((x, y, end[0], end[1]), fill=(16, 18, 18, int(rng.integers(12, 38))), width=1)
        for _ in range(500):
            x, y = int(rng.integers(0, size)), int(rng.integers(0, size))
            r = int(rng.integers(1, 3))
            draw.ellipse((x-r, y-r, x+r, y+r), fill=(8, 9, 9, 30))
    image.save(os.path.join(TEXTURES, filename), optimize=True)

def mat(name, rgb, metallic=0.0, rough=0.65, alpha=255):
    return PBRMaterial(name=name, baseColorFactor=[int(rgb[0]), int(rgb[1]), int(rgb[2]), int(alpha)], metallicFactor=float(metallic), roughnessFactor=float(rough), alphaMode="BLEND" if alpha < 255 else "OPAQUE")

RUBBER = mat("All terrain rubber", (24,27,30), 0.0, 0.94)
DARK = mat("Graphite trim", (29,34,39), 0.55, 0.62)
GLASS = mat("Smoked laminated glass", (39,68,83), 0.28, 0.16, 210)
CHROME = mat("Brushed aluminium", (174,184,192), 0.82, 0.28)
BLACK = mat("Intake black", (8,11,14), 0.18, 0.65)
HEAD = mat("LED headlight", (225,238,242), 0.15, 0.22)
TAIL = mat("Tail lamp red", (168,25,23), 0.25, 0.28)

def box(extents, pos, material, name="part", rot=None):
    mesh = trimesh.creation.box(extents=extents)
    if rot is not None:
        mesh.apply_transform(trimesh.transformations.rotation_matrix(rot[0], rot[1]))
    mesh.apply_translation(pos)
    mesh.visual.material = material
    mesh.metadata["name"] = name
    return mesh

def cyl(radius, height, pos, material, axis="x", sections=32, name="cylinder"):
    mesh = trimesh.creation.cylinder(radius=radius, height=height, sections=sections)
    if axis == "x":
        mesh.apply_transform(trimesh.transformations.rotation_matrix(math.pi/2, [0,0,1]))
    elif axis == "y":
        mesh.apply_transform(trimesh.transformations.rotation_matrix(math.pi/2, [1,0,0]))
    mesh.apply_translation(pos)
    mesh.visual.material = material
    mesh.metadata["name"] = name
    return mesh

def make_car(kind, body_rgb, filename):
    body = mat("Premium metallic paint", body_rgb, 0.74, 0.29)
    parts = []
    if kind == "suv":
        parts += [box((1.86,.42,4.18),(0,.68,0),DARK,"ladder_chassis"),
                  box((1.94,.68,3.96),(0,1.03,0),body,"main_body"),
                  box((1.89,.25,1.00),(0,1.43,-1.34),body,"sculpted_hood"),
                  box((1.82,.15,1.05),(0,.76,1.63),DARK,"rear_bumper")]
        cab = (1.57,.88,1.93,1.76,.28)
    elif kind == "pickup":
        parts += [box((1.88,.42,4.48),(0,.68,0),DARK,"ladder_chassis"),
                  box((1.96,.65,4.35),(0,1.00,0),body,"double_cab_body"),
                  box((1.92,.24,1.10),(0,1.38,-1.48),body,"hood"),
                  box((1.88,.30,1.15),(0,1.16,1.47),DARK,"pickup_bed_floor"),
                  box((1.90,.60,1.17),(0,1.48,1.47),body,"pickup_bed_sides")]
        cab = (1.61,.78,1.70,1.70,.14)
    else:
        parts += [box((1.80,.32,3.92),(0,.58,0),DARK,"rally_chassis"),
                  box((1.89,.57,3.92),(0,.91,0),body,"hatch_body"),
                  box((1.82,.20,1.08),(0,1.20,-1.34),body,"hood"),
                  box((1.78,.18,1.00),(0,1.18,1.39),body,"rear_hatch")]
        cab = (1.53,.72,1.63,1.48,.15)
    cw,ch,cl,cy,cz = cab
    parts += [box((cw+.08,.13,cl+.12),(0,cy+ch/2,cz),body,"roof_panel"),
              box((cw,.16,cl),(0,cy-ch/2+.12,cz),body,"window_beltline"),
              box((.095,ch*.88,.12),(-cw*.46,cy,cz-cl*.43),DARK,"left_a_pillar",(.34,[1,0,0])),
              box((.095,ch*.88,.12),(cw*.46,cy,cz-cl*.43),DARK,"right_a_pillar",(.34,[1,0,0])),
              box((.09,ch*.92,.12),(-cw*.46,cy,cz+cl*.44),DARK,"left_c_pillar",(-.28,[1,0,0])),
              box((.09,ch*.92,.12),(cw*.46,cy,cz+cl*.44),DARK,"right_c_pillar",(-.28,[1,0,0]))]
    parts += [box((cw-.19,.56,.055),(0,cy+.03,cz-cl*.45),GLASS,"front_windshield",(.34,[1,0,0])),
              box((cw-.19,.52,.055),(0,cy+.02,cz+cl*.45),GLASS,"rear_glass",(-.28,[1,0,0]))]
    for side in [-1,1]:
        parts.append(box((.05,.49,.68),(side*(cw/2+.005),cy+.015,cz-.39),GLASS,"front_side_glass"))
        parts.append(box((.05,.49,.66),(side*(cw/2+.005),cy+.015,cz+.43),GLASS,"rear_side_glass"))
        parts.append(box((.075,.55,.10),(side*(cw/2+.01),cy,.04),DARK,"b_pillar"))
        parts.append(box((.18,.05,.10),(side*1.02,1.62,-.48),DARK,"mirror_stem"))
        parts.append(box((.20,.15,.24),(side*1.10,1.67,-.49),body,"mirror_housing"))
        for z in [-.25,.70]:
            parts.append(box((.035,.045,.20),(side*.985,1.02,z),CHROME,"door_handle"))
        parts.append(box((.12,.14,2.00),(side*.98,.66,.18),DARK,"side_step"))
    parts += [box((1.42,.32,.12),(0,1.02,-2.01),DARK,"front_bumper"),
              box((.78,.38,.08),(0,1.27,-2.025),BLACK,"front_grille"),
              box((.80,.10,.10),(0,.80,-2.03),BLACK,"lower_air_intake"),
              box((1.86,.17,.11),(0,1.36,-2.00),CHROME,"grille_trim")]
    for x in [-.70,.70]:
        parts += [box((.30,.18,.11),(x,1.36,-2.025),HEAD,"led_headlamp"),
                  box((.18,.10,.10),(x,.95,-2.03),HEAD,"fog_lamp"),
                  box((.28,.20,.10),(x,1.13,2.00),TAIL,"tail_lamp")]
    wheel_z = [-1.38,1.38] if kind != "pickup" else [-1.52,1.52]
    for side in [-1,1]:
        for z in wheel_z:
            x,y = side*.96,.47
            parts += [cyl(.47,.30,(x,y,z),RUBBER,"x",48,"all_terrain_tire"),
                      cyl(.285,.315,(x+side*.012,y,z),DARK,"x",36,"alloy_rim"),
                      cyl(.115,.335,(x+side*.02,y,z),CHROME,"x",24,"hub_cap")]
            for j in range(24):
                a = 2*math.pi*j/24
                tx,ty,tz = x+side*.155,y+math.cos(a)*.435,z+math.sin(a)*.435
                parts.append(box((.045,.09,.135),(tx,ty,tz),DARK,"tread_block",(.32,[1,0,0])))
            for j in range(5):
                a = 2*math.pi*j/5
                parts.append(box((.035,.20,.075),(x+side*.18,y+math.cos(a)*.17,z+math.sin(a)*.17),CHROME,"alloy_spoke",(a,[1,0,0])))
            parts.append(box((.16,.16,.93),(side*1.00,.93,z),DARK,"wheel_arch_flare"))
    if kind in ("suv","pickup"):
        for side in [-1,1]:
            parts.append(box((.06,.12,1.74),(side*.69,2.24,cz),DARK,"roof_rail"))
        parts += [box((.10,.66,.12),(-.92,1.55,-1.0),DARK,"snorkel_body"),
                  box((.18,.12,.22),(-.92,1.93,-1.0),BLACK,"snorkel_head"),
                  box((1.28,.08,.12),(0,2.24,.25),DARK,"roof_rack_front")]
    if kind == "pickup":
        parts += [box((1.72,.18,.17),(0,1.93,1.52),DARK,"bed_roll_bar"),
                  box((1.78,.16,.09),(0,1.96,1.38),CHROME,"bed_bar_highlight")]
    if kind == "hatch":
        parts += [box((1.56,.12,.48),(0,1.73,1.68),DARK,"rally_rear_spoiler"),
                  box((.12,.24,.10),(-.58,1.59,1.62),DARK,"spoiler_mount"),
                  box((.12,.24,.10),(.58,1.59,1.62),DARK,"spoiler_mount"),
                  box((.38,.15,.46),(0,1.92,.12),DARK,"roof_scoop")]
    parts += [box((.30,.12,.20),(0,.44,-2.05),CHROME,"front_tow_point"),
              box((.30,.12,.20),(0,.44,2.05),CHROME,"rear_tow_point"),
              box((1.35,.10,.58),(0,.39,-1.25),CHROME,"front_skid_plate")]
    scene = trimesh.Scene()
    grouped = {}
    for mesh in parts:
        key = mesh.visual.material.name if mesh.visual.material else "default"
        grouped.setdefault(key, []).append(mesh)
    for i,(key,items) in enumerate(grouped.items()):
        merged = trimesh.util.concatenate(items)
        merged.visual.material = items[0].visual.material
        scene.add_geometry(merged, geom_name=f"{kind}_{key}", node_name=f"{kind}_{i:02d}")
    path = os.path.join(VEHICLES, filename)
    scene.export(path)
    print("Wrote", path, os.path.getsize(path), "bytes")

if __name__ == "__main__":
    make_texture("asphalt.png", (55,59,58), 13, 41, True)
    make_texture("gravel.png", (112,105,83), 22, 93, True)
    make_texture("forest_ground.png", (82,101,70), 19, 117, False)
    make_car("suv",(176,68,32),"himachal_4x4.glb")
    make_car("pickup",(36,108,96),"rally_pickup.glb")
    make_car("hatch",(215,177,52),"rally_hatch.glb")
