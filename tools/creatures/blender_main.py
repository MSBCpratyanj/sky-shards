# Started by build.py inside Blender: blender -b -P blender_main.py -- <species> <quick|full> <preview folder> [angle ...]
import sys, os, importlib, time
import bpy
here = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [here, os.path.join(here, 'species')]
import kit
args = sys.argv[sys.argv.index('--') + 1:]
name, mode, out = args[:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
begin = time.time()
k = kit.Kit(name)
importlib.import_module(name).build(k)
arm, objects = kit.make_objects(k)
kit.report(k, objects)
own = [n for n in objects if n not in kit.LAYERS]; gear = [n for n in objects if n in kit.LAYERS]
print('TIME built %.0f s' % (time.time() - begin))
if mode == 'full':
    path = os.path.join(kit.ROOT, 'assets', 'creatures', name, name); os.makedirs(os.path.dirname(path), exist_ok=True)
    kit.bake([objects[n] for n in own], path, k.texture, [objects[n] for n in gear], k.warm, k.green, k.light)
    if gear: kit.bake([objects[n] for n in gear], path + '_saddle', 1024)
    kit.export(arm, [objects[n] for n in own], path + '.glb')
    if gear: kit.export(arm, [objects[n] for n in gear], path + '_saddle.glb')
    print('TIME baked %.0f s' % (time.time() - begin)); sys.exit(0)
if getattr(k, 'preview', None): kit.pose(arm, k.preview, k)
own = [n for n in own if n not in getattr(k, 'preview_hide', ())] # meshes that the game shows only at times
if mode == 'guide': # like the field guide, beside the art
    import sculpt
    if getattr(k, 'guide_pose', None): kit.pose(arm, k.guide_pose)
    for i, a in enumerate(args[3:] or ['0']): sculpt.portrait(os.path.join(out, '%s_%s.png' % (name, 'abcdefgh'[i])), k, objects, [n for n in own if n != 'bare'] + gear if a.endswith('s') else own, float(a.rstrip('s')))
    print('TIME done %.0f s' % (time.time() - begin)); sys.exit(0)
worn = [n for n in own if n != 'bare'] + gear # 'bare' = what makes room for the saddle
shots = [('a', own, 0), ('b', worn, 0), ('c', own, 95), ('d', worn, 50)]
if len(args) > 3: shots = [(chr(97 + i), worn if a.endswith('s') else own, float(a.rstrip('s'))) for i, a in enumerate(args[3:])]
for tag, shown, angle in shots:
    kit.shoot(os.path.join(out, '%s_%s.png' % (name, tag)), k, objects, shown, angle)
print('TIME done %.0f s' % (time.time() - begin))
