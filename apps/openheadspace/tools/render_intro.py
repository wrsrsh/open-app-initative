"""Build and animate an original miniature set for OpenHeadspace’s evening practice.

Run on the render host with Python, bpy 5.3.1 and FFmpeg. A sample invocation:
  python render_intro.py /tmp/guide --width 720 --samples 20
Pass --frames 0 62 164 to inspect poses without encoding. No image or character imports.
"""
import argparse
from math import cos, exp, pi, sin, sqrt
from pathlib import Path
import random
import subprocess
import time

import bpy
from mathutils import Vector
import numpy as np


ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Sources/Resources"
FPS = 20
LENGTH = 10
random.seed(39)
scene = bpy.context.scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("After dusk")
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.render.threads_mode = "FIXED"
scene.render.threads = 4
scene.render.use_persistent_data = True
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 2
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = .035
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.fps = FPS
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = -.05
scene.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.12, .16, .29, 1)
scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .32
mats = {}


def linear(code):
    def transform(a):
        return a / 12.92 if a < .04045 else ((a+.055)/1.055)**2.4
    return tuple(transform(int(code[i:i+2], 16)/255) for i in [0, 2, 4])+(1,)


def paint(name, code, rough=.62, metallic=0, glow=0, fluff=0):
    mat = bpy.data.materials.new(name)
    shader = mat.node_tree.nodes.get('Principled BSDF')
    color = linear(code)
    shader.inputs['Base Color'].default_value = color
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metallic
    shader.inputs['Specular IOR Level'].default_value = .25
    if glow:
        shader.inputs['Emission Color'].default_value = color
        shader.inputs['Emission Strength'].default_value = glow
    if fluff:
        shader.inputs['Sheen Weight'].default_value = .21
        noise = mat.node_tree.nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = fluff
        noise.inputs['Detail'].default_value = 2
        bump = mat.node_tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = .14
        bump.inputs['Distance'].default_value = .009
        mat.node_tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        mat.node_tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    mats[name] = mat


for key, value in {
    "skin":"A56045", "lip":"8C3834", "brow":"35202A", "mouth":"491E24", "nose":"803D32",
    "cheek":"BB6049", "hair":"34202B", "coil":"412633", "highlight":"533039",
    "wall":"644857", "wood":"8F5244", "frame":"AA6752", "leaf":"356D66", "paper":"FFE2BF",
    "book":"CF6852", "pine":"1C494D", "moss":"72A497", "moonshadow":"414675",
    "honey":"F5B45F", "coral":"ED886D", "midnight":"27294B",
}.items():
    paint(key, value)
paint("eye", "26121B", .22)
paint("iris", "583125", .27)
paint("white", "FFF2E7", .34)
paint("spark", "FFFBEB", glow=.7)
paint("moon", "FFF3CE", glow=2.4)
paint("shade", "FFC27F", glow=.73)
paint("sky", "3C497A", glow=.55)
paint("gold", "F2B46D", rough=.34, metallic=.53)
paint("tea", "70A596", rough=.24)
paint("knit", "FFE6C3", fluff=135)
paint("rib", "F6D3A9", fluff=83)
paint("pants", "966F80", fluff=94)
paint("top", "C45E46", fluff=90)
paint("sofa", "B96852", fluff=89)
paint("pillow", "D98F60", fluff=73)
paint("velvet", "35576D", fluff=70)


def node(name, pos, parent=None, data=None):
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    obj.location = pos
    return obj


def mesh(name, points, faces, mat, pos=(0,0,0), parent=None, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    data.update()
    if smooth:
        data.polygons.foreach_set("use_smooth", [True]*len(faces))
    data.materials.append(mats[mat])
    return node(name, pos, parent, data)


def rings(name, profile, mat, parent=None, pos=(0,0,0), n=48, smooth=1):
    # Cross-sections, from the bottom, with independent centers and elliptical radii.
    points, faces = [], []
    for j, (z, x, y, rx, ry) in enumerate(profile):
        for i in range(n):
            a = 2*pi*i/n
            points.append((x+rx*cos(a), y+ry*sin(a), z))
            if j:
                k = j*n+i
                t = j*n+(i+1)%n
                faces.append((k-n,t-n,t,k))
    faces += [list(reversed(range(n))), list(range(len(points)-n, len(points)))]
    obj = mesh(name, points, faces, mat, pos, parent)
    if smooth:
        sub = obj.modifiers.new("Soft form", "SUBSURF")
        sub.levels = sub.render_levels = smooth
    return obj


sphere_meshes = {}


def ell(name, pos, radius, mat, parent=None, rot=None):
    if mat not in sphere_meshes:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20)
        obj = bpy.context.object
        data = obj.data
        data.materials.append(mats[mat])
        data.polygons.foreach_set("use_smooth", [True]*len(data.polygons))
        sphere_meshes[mat] = data
        bpy.data.objects.remove(obj, do_unlink=True)
    obj = node(name, pos, parent, sphere_meshes[mat])
    obj.scale = radius
    if rot:
        obj.rotation_euler = rot
    return obj


def block(name, pos, size, mat, bevel=.02, parent=None, rot=None):
    corners = [(sx*size[0]/2, sy*size[1]/2, sz*size[2]/2)
               for sz in [-1,1] for sx, sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    faces = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    obj = mesh(name, corners, faces, mat, pos, parent, smooth=False)
    if bevel:
        edge = obj.modifiers.new("Rounded edge", "BEVEL")
        edge.width, edge.segments = bevel, 5
        obj.modifiers.new("Smooth face", "WEIGHTED_NORMAL")
    if rot:
        obj.rotation_euler = rot
    return obj


def stroke(name, points, radius, mat, parent=None, weights=None, cyclic=False):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 8
    data.bevel_depth, data.bevel_resolution, data.use_fill_caps = radius, 3, True
    line = data.splines.new("BEZIER")
    line.bezier_points.add(len(points)-1)
    line.use_cyclic_u = cyclic
    for i, (p, coords) in enumerate(zip(line.bezier_points, points, strict=True)):
        p.co = coords
        p.handle_left_type = p.handle_right_type = "AUTO"
        if weights:
            p.radius = weights[i]
    data.materials.append(mats[mat])
    return node(name, (0,0,0), parent, data)


def between(name, a, b, width, depth, mat, parent=None):
    a, b = Vector(a), Vector(b)
    obj = ell(name, (a+b)/2, (width, depth, (a-b).length/2), mat, parent)
    obj.rotation_euler = (b-a).to_track_quat('Z', 'Y').to_euler()
    return obj


def lamp(name, location, target, strength, size, color, kind="AREA"):
    data = bpy.data.lights.new(name, type=kind)
    data.energy, data.color = strength, linear(color)[:3]
    if kind == "AREA":
        data.shape, data.size = 'DISK', size
    else:
        data.shadow_soft_size = size
    light = node(name, location, data=data)
    light.rotation_euler = (Vector(target)-light.location).to_track_quat('-Z','Y').to_euler()


def studio():
    block("Clay wall", (0,2.15,2.0), (10,.25,7), "wall")
    block("Shelf", (1.18,1.72,2.11), (2.12,.48,.105), "wood")
    block("Window frame", (-1.38,1.98,3.16), (2.37,.15,3.34), "wood", .075)
    block("Deep sky", (-1.38,1.89,3.16), (2.15,.05,3.12), "sky")
    ell("Moon", (-1.03,1.83,3.72), (.265,.055,.265), "moon")
    for i in range(29):
        x, z = random.uniform(-2.3,-.43), random.uniform(2.45,4.6)
        if (x+1.03)**2+(z-3.72)**2<.11:
            continue
        r = random.uniform(.008,.022)
        ell("Star", (x,1.84,z), (r,.01,r), "moon")
    for i in range(13):
        x = -2.18+i*.149
        h = random.uniform(.23,1.2)
        block("City", (x,1.8,1.6+h/2), (.16,.05,h), "moonshadow" if i%3 else "midnight")
        for j in range(random.randrange(3)):
            ell("Light", (x,1.764,1.6+random.uniform(.14,h)), (.024,.012,.023), "shade")
    block("Window bar", (-1.55,1.71,3.12), (.065,.14,3.21), "frame")
    block("Window bar", (-1.37,1.71,3.19), (2.21,.14,.061), "frame")
    block("Window sill", (-1.35,1.7,1.53), (2.5,.59,.14), "wood", .05)
    # A brass table lamp and a short stack of clothbound books.
    for j, mat in enumerate(["book", "pine", "honey"]):
        block("Book", (.98,1.64,2.22+.105*j), (.63,.46,.1), mat, .018, rot=(0,0,-.15+.18*j))
    ell("Lamp base", (.98,1.63,2.53), (.21,.21,.055), "gold")
    stroke("Brass stem",[(.98,1.63,2.52),(.98,1.63,3.09)],.026,"gold")
    rings("Lantern",[(2.91,0,0,.35,.35),(2.94,0,0,.37,.37),(3.37,0,0,.22,.22),
                     (3.39,0,0,.205,.205)],"shade",pos=(.98,1.63,0))
    for i in range(24):
        a = i*2*pi/24
        stroke("Shade pleat",[(.98+.363*cos(a),1.63+.363*sin(a),2.936),
                              (.98+.225*cos(a),1.63+.225*sin(a),3.365)],.005,"honey")
    lamp("Pool of light", (.96,1.55,2.87), (0,0,0), 25,.25,"FFAF65","POINT")
    block("Art frame", (1.18,1.93,4.01), (1.39,.095,.98),"wood",.037)
    block("Print", (1.18,1.87,4.01), (1.24,.035,.83),"paper",.009)
    ell("Sun", (1.2,1.84,4.13), (.205,.01,.205), "book")
    ell("Hill", (1.07,1.815,3.82), (.44,.012,.132),"moss",rot=(0,.16,0))
    ell("Hill", (1.35,1.78,3.78), (.43,.012,.118),"pine",rot=(0,-.09,0))
    # Broad leaves lean over the arm of the sofa.
    for i in range(10):
        base = Vector((-1.31,.67,1.11))
        end = Vector((-1.27+random.uniform(-.27,.47),.62+random.uniform(-.18,.25),random.uniform(1.66,2.81)))
        mid = base.lerp(end,.6)+Vector((.08,0,.02))
        stroke("Stem",[base,mid,end],.011,"leaf")
        leaf = between("Leaf",end.lerp(mid,.43),end+(end-mid).normalized()*.26,.10,.043,
                       ["pine","moss","leaf"][i%3])
        leaf.rotation_euler.z += .21
    block("Seat", (0,.04,.78), (3.48,1.62,.42), "sofa",.19)
    block("Back", (0,.56,1.52), (3.44,.38,1.55), "sofa",.19,rot=(-.10,0,0))
    for x in [-1.17,1.17]:
        block("Arm rest", (x,0,1.25), (.52,1.61,.95), "sofa",.23)
    block("Cushion", (-.805,-.033,1.595), (.83,.44,1.06), "velvet",.195,rot=(-.13,-.31,-.21))
    block("Cushion", (.80,.013,1.58), (.81,.38,1.04), "pillow",.18,rot=(-.07,.20,.16))
    for j in range(7):
        x = .62+j*.092
        stroke("Stitched stripes",[(x,-.214,1.25),(x+.074,-.215,1.68),(x+.138,-.192,1.955)],.009,"honey")
    lamp("Window",(-1.66,.51,3.9),(0,0,2.23),112,1.35,"9EBDFF")
    lamp("Key",(-2.12,-3.47,4.38),(0,-.12,2.4),230,2.38,"FFE1C2")
    lamp("Softbox",(2.12,-3.09,2.89),(0,-.14,2.28),109,2.73,"E3DDFF")
    lamp("Hair light",(1.77,.79,4.0),(0,-.09,2.87),124,1.32,"FFAF72")


def host():
    body = node("Breathing", (0,-.19,1.48))
    neck = node("Neck", (0,-.015,1.06), body)
    head = node("Head", (0,-.008,.34), neck)
    # A soft linen t-shirt under a peach seed-stitch cardigan.
    rings("T-shirt", [
        (-.47,0,.04,.56,.36),(-.41,0,.04,.60,.39),(-.14,0,.01,.49,.333),
        (.17,0,0,.457,.316),(.43,0,-.01,.524,.34),(.605,0,0,.56,.30),
        (.699,0,0,.505,.257),(.754,0,0,.27,.218),(.771,0,0,.224,.19)],
        "top",body,smooth=2)
    rings("Neck", [
        (.63,0,0,.245,.203),(.764,0,0,.192,.176),(.962,0,0,.176,.156),
        (1.14,0,.004,.214,.18)],"skin",body,smooth=2)
    stroke("Neckline",[(-.232,-.016,.761),(-.16,-.16,.722),(0,-.219,.71),
                         (.16,-.16,.722),(.232,-.016,.761)],.019,"coral",body)
    # Rounded garment panels, cuffs, and a restrained necklace.
    for side in [-1,1]:
        p = node("Sleeve", (0,0,0),body)
        p.scale.x = side
        rings("Panel",[
            (-.5,.42,-.10,.339,.33),(-.28,.389,-.132,.298,.344),(.08,.369,-.108,.242,.29),
            (.43,.387,-.095,.25,.308),(.664,.416,-.022,.263,.285),
            (.766,.351,.006,.216,.236),(.8,.272,.018,.108,.12)],"knit",p,smooth=2)
        stroke("Trim",[(.231,-.071,.78),(.237,-.286,.66),(.225,-.363,.436),(.174,-.372,.14),
                       (.13,-.37,-.17),(.154,-.412,-.4)],.058,"rib",p,[.38,.97,1.06,1.15,1,.74])
        for i in range(3):
            stroke("Ribbing",[(.24+i*.012,-.157,.753),(.216+i*.02,-.357,.626),
                              (.202+i*.021,-.418,.421),(.149+i*.021,-.434,.12),
                              (.115+i*.019,-.416,-.175)],.0065,"knit",p)
        stroke("Necklace",[(.181,-.093,.798),(.147,-.183,.679),(.086,-.30,.581),
                           (0,-.355,.519)],.006,"gold",p)
        rings("Cardigan upper sleeve",[
            (-.32,.667,-.223,.154,.158),(-.22,.692,-.194,.203,.209),(-.089,.728,-.128,.185,.19),
            (.168,.679,-.069,.176,.19),(.37,.647,-.012,.164,.18),(.532,.592,0,.2,.222),
            (.689,.542,0,.162,.20),(.734,.467,0,.099,.144)],"knit",p,smooth=2)
        stroke("Cardigan forearm",[(.697,-.161,-.093),(.672,-.251,-.174),(.534,-.413,-.18),
                                   (.318,-.55,-.083),(.225,-.582,-.021)],.183,"knit",p,
               [.93,1.01,1.10,.84,.65])
        for i in range(10):
            x, y, z = .35-.011*i,-.536-.006*i,-.09+.0053*i
            between("Cuff",(x+.028,y+.014,z-.013),(x-.028,y-.014,z+.013),.139,.139,
                    "knit" if i%2 else "rib",p)
        # Small hands cup the warm mug, with separate thumbs and four curved fingers.
        between("Hand",(.302,-.57,-.049),(.113,-.699,.072),.092,.083,"skin",p)
        for i in range(4):
            x = .216+i*.004
            z = .073-i*.043
            stroke("Finger",[(x,-.64,z-.012),(.167,-.719,z-.005),(.118,-.774,z),
                             (.069+i*.010,-.799,z-.008)],.023,"skin",p,[1.2,1,.95,.62])
            ell("Fingertip",(.069+i*.010,-.799,z-.008),(.018,.016,.016),"skin",p)
        stroke("Thumb",[(.25,-.603,.018),(.207,-.632,.106),(.167,-.674,.147)],
               .037,"skin",p,[1.1,1,.80])
        ell("Thumb tip",(.167,-.674,.147),(.03,.029,.03),"skin",p)
    ell("Pendant",(0,-.358,.497),(.033,.016,.043),"gold",body)
    rings("Cup",[
        (-.127,0,0,.098,.098),(-.114,0,0,.145,.145),(-.073,0,0,.17,.17),
        (.14,0,0,.183,.183),(.166,0,0,.186,.186),(.177,0,0,.182,.182),
        (.177,0,0,.166,.166),(.155,0,0,.164,.164),(-.082,0,0,.146,.146)],"tea",body,
        (0,-.633,0),smooth=2)
    ell("Tea",(0,-.633,.148),(.165,.165,.008),"wood",body)
    # Shift both knees to one side and sweep a continuous trouser leg over each knee.
    ell("Lap",(0,-.24,1.048),(.624,.356,.207),"pants")
    for side in [-1,1]:
        x = .253*side+.072
        y = -.784-.053*side
        rings("Trousers",[
            (-.20,x-.19,y-.08,.154,.148),
            (.18,x-.173,y-.144,.16,.169),
            (.41,x-.132,y-.125,.198,.188),
            (.57,x-.098,y-.098,.194,.206),
            (.78,x-.034,y-.039,.208,.217),
            (.891,x-.012,y+.046,.219,.274),
            (.964,x,y+.134,.237,.368),
            (1.044,x+.014,y+.18,.248,.397),
            (1.149,x+.012,y+.191,.229,.371),
            (1.206,x+.004,y+.214,.18,.33),
            (1.246,x+.003,y+.229,.101,.235),
            (1.26,x,y+.21,.04,.137)],"pants",smooth=2)
    return body, neck, head


def portrait(head):
    rings("Face",[
        (-.484,0,-.092,.13,.124),(-.461,0,-.102,.219,.225),(-.373,0,-.074,.34,.306),
        (-.229,0,-.052,.446,.373),(-.071,0,-.018,.496,.425),
        (.121,0,.006,.499,.449),(.281,0,.026,.48,.421),
        (.47,0,.065,.383,.348),(.543,0,.07,.21,.227),(.564,0,.066,.061,.067)],"skin",head,n=80,smooth=2)
    ell("Updo",(0,.148,.125),(.552,.47,.546),"hair",head)
    ell("Topknot",(.094,.203,.622),(.362,.312,.31),"hair",head)
    ell("Tie",(.078,.172,.53),(.276,.307,.077),"honey",head)
    for i in range(17):
        a = 2*pi*i/17
        ell("Natural curls",(.104+.229*cos(a),.18+.19*sin(a),.699+.059*cos(3*a)),
            (.148,.144,.171),["hair","coil","hair"][i%3],head,rot=(.29*cos(a),.5*sin(a),a))
    eyes, brows = [], []
    for side in [-1,1]:
        p = node("Symmetry",(0,0,0),head)
        p.scale.x = side
        ell("Ear",(.479,.008,-.105),(.094,.06,.134),"skin",p)
        ell("Ear detail",(.506,-.044,-.095),(.045,.019,.071),"nose",p)
        ell("Piercing",(.508,-.064,-.177),(.033,.023,.032),"gold",p)
        stroke("Hoop",[(.511,-.061,-.188),(.56,-.078,-.254),(.509,-.082,-.322),
                       (.465,-.075,-.254)],.011,"gold",p,cyclic=True)
        for i in range(11):
            x = i/10
            z = -.087+.487*x
            stroke("Coil",[(.494*(1-x**2*.86),-.067-.22*x,z),
                (.533*(1-x**2*.9),-.148-.22*x,.13+.34*x),
                (.506*(1-x**2*.81),-.061-.171*x,.32+.268*x),
                (.369*(1-x**2*.78),.047-.036*x,.464+.199*x),
                (.237*(1-x**2*.68),.146,.55+.107*x)],.079,["hair","coil","hair"][i%3],
                p,[.55,.94,1.11,1,.83])
        stroke("Baby curl",[(.494,-.107,.177),(.482,-.123,.091),
                (.489,-.128,-.021),(.463,-.153,-.072)],.012,"hair",p,[.72,1,.76,.09])
        eye = node("Lid",(.190,-.404,-.021),p)
        eye.rotation_euler = (0,-.05,.34)
        ell("Sclera",(0,0,0),(.106,.035,.084),"white",eye)
        iris = node("Iris",(-.01,-.028,0),eye)
        ell("Brown iris",(0,0,0),(.068,.019,.076),"iris",iris)
        ell("Pupil",(0,-.013,.002),(.046,.015,.053),"eye",iris)
        ell("Catchlight",(-side*.018,-.029,.031),(.015,.007,.016),"spark",iris)
        stroke("Eyelash",[(-.116,-.016,-.001),(-.075,-.014,.059),(-.005,-.017,.084),
                          (.067,-.014,.07),(.106,-.014,.032),(.133,-.012,.04)],
               .012,"brow",eye,[.1,.79,1,1,.9,.06])
        closed = stroke("Resting eyes",[(.081,-.449,-.013),(.184,-.432,-.048),(.295,-.365,-.003)],
                        .011,"brow",p,[.15,1,.19])
        eyes.append((eye,iris,closed))
        brow = stroke("Brow",[(.077,-.441,.127),(.141,-.429,.152),(.228,-.398,.161),
                              (.315,-.344,.128)],.024,"brow",p,[.53,1,1,.18])
        brows.append(brow)
        for i, (x,z) in enumerate([(.249,-.127),(.284,-.149),(.31,-.112)]):
            ell("Freckle",(x,-.043-.4*sqrt(max(.2,1-(x/.477)**2))-.007,z),(.009,.011,.009),"nose",p)
    ell("Nose",(0,-.437,-.128),(.064,.047,.047),"skin",head)
    stroke("Nose shadow",[(-.034,-.475,-.144),(0,-.477,-.157),(.034,-.475,-.144)],.007,"nose",head,
           [.04,.94,.04])
    # Local coordinates keep the mouth on the curved lower face during articulation.
    mouth = node("Expression",(0,-.419,-.255),head)
    mouth.rotation_euler.x = -.18
    lips = stroke("Smile",[(-.132,.013,.029),(-.083,.001,.012),(0,-.004,.003),
                          (.084,.001,.014),(.132,.013,.03)],.012,"mouth",mouth,[.27,.9,1,.9,.27])
    cavity = ell("Voice",(0,-.002,0),(.118,.012,.022),"mouth",mouth)
    lower = ell("Lower lip",(0,-.007,-.021),(.084,.009,.016),"lip",mouth)
    teeth = ell("Teeth",(0,-.013,.016),(.081,.005,.009),"white",mouth)
    return eyes,brows,(lips,cavity,lower,teeth)


def soundtrack(root):
    output = root / "intro.wav"
    args = ["ffmpeg","-v","error","-nostdin","-y"]
    for n in range(2):
        args += ["-i",str(MEDIA / f"voice_unwind_{n:02}.m4a")]
    filters = ("[0:a]aresample=48000,adelay=650:all=1[a];"
               "[1:a]aresample=48000,adelay=6200:all=1[b];"
               "[a][b]amix=inputs=2:normalize=0,apad,atrim=duration=10,alimiter=limit=0.92:attack=5")
    subprocess.run(args+["-filter_complex",filters,"-ac","1",str(output)],check=True)
    raw = subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(output),
                                   "-ac","1","-ar","16000","-f","f32le","-"])
    values = np.frombuffer(raw,dtype="<f4").reshape(LENGTH*FPS,-1)
    level = np.sqrt((values**2).mean(axis=1))
    peak = max(.001, np.percentile(level, 94))
    energy = np.convolve(np.clip((level-.001)/peak,0,1)**.65, [.23,.55,.22], mode="same")
    return energy


def animate(rig, cam, frame, energy):
    body, neck, head, eyes, brows, mouth = rig
    t = frame/FPS
    def impulse(center, width):
        return exp(-((t-center)/width)**2)
    breath = sin(t*1.53-.55)
    body.scale.z = 1+.012*breath
    body.rotation_euler.y = .013*sin(t*1.14+.2)
    neck.rotation_euler.z = -.045+.036*sin(t*1.21)
    neck.rotation_euler.y = .027*sin(t*.91-.3)
    nod = impulse(2.24,.32)+.69*impulse(4.98,.33)+.86*impulse(8.15,.53)
    head.rotation_euler = (.02+.014*sin(t*2.81)-.061*nod, -.042+.049*sin(t*1.08+.5),
                           .027+.028*sin(t*1.81))
    blink = max(impulse(1.35,.080),impulse(3.65,.092),impulse(5.84,.086),impulse(7.83,.085),
                min(1,1.45*impulse(8.16,.49)))
    for i, (lid,pupil,closed) in enumerate(eyes):
        lid.scale.z = max(.025,1-blink)
        for feature in lid.children_recursive:
            feature.hide_render = blink>.77
        closed.hide_render = blink<=.77
        pupil.location.x = -.009+(-1 if i==0 else 1)*(.003*cos(t*6)-.012*impulse(3.0,.18))
        pupil.location.z = -.009*nod+.004*sin(t*1.86)
        brows[i].location.z = .008*breath+.022*impulse(.94,.51)+.018*impulse(6.56,.27)
    speech = float(energy[frame])
    lips,cavity,lower,teeth = mouth
    amount = speech*(.048+.009*cos(t*32))
    width = 1-.21*speech+.09*sin(t*28)*speech
    lips.scale.x = width
    lips.scale.z = max(.22, 1-speech*.82)
    cavity.scale.x = .125*width
    cavity.scale.z = .006+amount
    cavity.location.z = .002-.19*amount
    lower.location.z = -.012-amount*1.06
    lower.scale.x = .078*width
    teeth.hide_render = speech<.38
    teeth.scale.x = .077*width
    teeth.location.z = .69*amount-.005
    teeth.scale.z = .006*speech
    head.location.z = .34-.009*speech
    cam.location.y = -6.12+.13*(.5-.5*cos(t*pi/LENGTH))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    parser.add_argument("--frames",type=int,nargs="+")
    parser.add_argument("--width",type=int,default=540)
    parser.add_argument("--samples",type=int,default=14)
    parser.add_argument("--resume",action="store_true")
    options = parser.parse_args()
    root = options.output.resolve()
    root.mkdir(parents=True,exist_ok=True)
    scene.render.resolution_x = options.width
    scene.render.resolution_y = round(options.width*16/9)
    scene.render.resolution_percentage = 100
    scene.cycles.samples = options.samples
    energy = soundtrack(root)
    studio()
    body, neck, head = host()
    rig = body, neck, head, *portrait(head)
    cam = node("Camera",(0,-6.12,2.555),data=bpy.data.cameras.new("Portrait lens"))
    cam.data.lens = 36.6
    cam.data.sensor_fit = "VERTICAL"
    cam.rotation_euler = (Vector((0,-.12,2.144))-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = 5.63
    cam.data.dof.aperture_fstop = .64
    scene.camera = cam
    for frame in options.frames or range(FPS*LENGTH):
        output = root / f"evening-{frame:04}.png"
        if options.resume and output.exists():
            continue
        start = time.monotonic()
        animate(rig,cam,frame,energy)
        scene.render.filepath = str(output)
        bpy.ops.render.render(write_still=True)
        print("Frame",frame,round(time.monotonic()-start,2),"seconds",flush=True)
    if not options.frames:
        unit = options.width/720
        crop = f"crop={round(626*unit)}:{round(626*unit)}:{round(47*unit)}:{round(49*unit)}"
        subprocess.run(["ffmpeg","-v","error","-nostdin","-y","-i",str(root/"evening-0000.png"),
                        "-vf",crop+",scale=500:500:flags=lanczos","-frames:v","1","-q:v","2",
                        str(root/"EveningPoster.jpg")],check=True)
        subprocess.run(["ffmpeg","-v","error","-nostdin","-y","-framerate",str(FPS),"-i",str(root/"evening-%04d.png"),
                        "-i",str(root/"intro.wav"),"-map","0:v:0","-map","1:a:0","-t",str(LENGTH),
                        "-c:v","libx264","-threads","3","-crf","16","-preset","slow","-pix_fmt","yuv420p",
                        "-c:a","aac","-b:a","128k","-movflags","+faststart",str(root/"EveningIntro.mp4")],check=True)


if __name__ == "__main__":
    main()
