"""Builds creatures from their descriptions in species/.

  python tools/creatures/build.py mossback            a quick look: pictures only
  python tools/creatures/build.py mossback --full     textures and GLB files for the game, too
  python tools/creatures/build.py --all --full
  python tools/creatures/build.py mossback --angles 0 90s 180    other views (degrees; s = with saddle)
  python tools/creatures/build.py mossback --guide [0 90s]       the light and the view of the field guide (k.guide)

The picture tools/creatures/preview/<id>.png shows the concept art beside the model.
Afterwards run  Godot --headless --path . --import  so that the game sees new files.
"""
import argparse, msvcrt, os, subprocess, sys, tempfile, time
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(os.path.dirname(here))
BLENDER = os.environ.get('BLENDER', r'C:\Program Files\Blender Foundation\Blender 4.5\blender.exe')
p = argparse.ArgumentParser(); p.add_argument('names', nargs='*'); p.add_argument('--all', action='store_true')
p.add_argument('--full', action='store_true'); p.add_argument('--angles', nargs='*', default=[]); p.add_argument('--guide', nargs='*'); a = p.parse_args()
if a.guide is not None: a.angles = a.guide or ['0']
names = a.names or sorted(f[:-3] for f in os.listdir(os.path.join(here, 'species')) if f.endswith('.py')) if a.all or a.names else sys.exit(__doc__)
out = os.path.join(here, 'preview'); os.makedirs(out, exist_ok=True); bad = 0


def slot(most=int(os.environ.get('BUILDS', 4))):
    """Waits until fewer than `most` builds run, so several people can build without filling the memory. First come, first served."""
    line = os.path.join(tempfile.gettempdir(), 'sky_shards_build_line'); os.makedirs(line, exist_ok=True)
    mine = '%020d_%d' % (time.time_ns(), os.getpid()); ticket = open(os.path.join(line, mine), 'w')  # Windows cannot delete it while this program holds it
    try:
        while True:
            ahead = 0
            for t in sorted(os.listdir(line)):
                if t >= mine: break
                try: os.remove(os.path.join(line, t))  # left behind by a build that was stopped
                except OSError: ahead += 1
            for i in range(most if ahead < most else 0):
                f = open(os.path.join(tempfile.gettempdir(), 'sky_shards_build_%d.lock' % i), 'a+b'); f.seek(0)
                try:
                    msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1); return f  # free again when this program ends
                except OSError:
                    f.close()
            time.sleep(1)
    finally:
        ticket.close()
        try: os.remove(os.path.join(line, mine))
        except OSError: pass


held = slot()
for name in names:
    r = subprocess.run([BLENDER, '-b', '--factory-startup', '-t', '4', '-P', os.path.join(here, 'blender_main.py'), '--', name, 'full' if a.full else 'guide' if a.guide is not None else 'quick', out, *a.angles],
        capture_output=True, text=True, encoding='utf-8', errors='replace', creationflags=0x08004000)  # no window, low priority
    text = r.stdout + r.stderr
    lines = [l for l in text.splitlines() if l.startswith(('REPORT', 'TIME'))]
    if 'Traceback' in text: lines.append(text[text.index('Traceback'):][:2500]); bad += 1
    print('\n'.join(lines))
    if 'Traceback' in text: continue
    if a.full:
        for f in os.listdir(os.path.join(root, 'assets', 'creatures', name)):  # how the game should read the pictures
            file = os.path.join(root, 'assets', 'creatures', name, f)
            if f.startswith(name + '_') and f.endswith('.png') and (not os.path.exists(file + '.import') or 'compress/mode=2' not in open(file + '.import').read()):
                open(file + '.import', 'w', newline='\n').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/creatures/%s/%s"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n' % (name, f, 1 if f.endswith('_normal.png') else 2))
        made = [n for n in (name, name + '_saddle') if os.path.exists(os.path.join(root, 'assets', 'creatures', name, n + '_orm.png'))]  # a boss has no saddle
        subprocess.run([sys.executable, os.path.join(here, 'fill_gaps.py'), *made])
        continue
    ref = [os.path.join(root, 'docs', 'reference', name + s + '.png') for s in ('', '_saddle')]
    shots = [os.path.join(out, '%s_%s.png' % (name, c)) for c in ('abcdefgh'[:len(a.angles)] if a.angles else 'abcd')]
    if a.guide is not None:
        art = ref[a.angles[0].endswith('s')]; pics = ([Image.open(art).convert('RGB')] if os.path.exists(art) else []) + [Image.open(x).convert('RGBA') for x in shots]; w, h = pics[-1].size  # a boss has no drawing
        sheet = Image.new('RGB', (w * len(pics), h), '#c6ccbf')
        for i, im in enumerate(pics): im = im.resize((w, round(im.height * w / im.width))); sheet.paste(im, (w * i, 0), im if im.mode == 'RGBA' else None)
        sheet.save(os.path.join(out, name + '_guide.png')); print('PICTURE', os.path.join(out, name + '_guide.png'))
        for s in shots: os.remove(s)
        continue
    rows = [ref[0], shots[0], shots[2], ref[1], shots[1], shots[3]] if not a.angles else shots
    pics = [Image.open(x).convert('RGB') for x in rows]; w, h = 640, 540
    sheet = Image.new('RGB', (w * min(3, len(pics)), h * ((len(pics) + 2) // 3)), '#c8cdc0')
    for i, im in enumerate(pics):
        im.thumbnail((w, h)); sheet.paste(im, (i % 3 * w + (w - im.width) // 2, i // 3 * h + (h - im.height) // 2))
    sheet.save(os.path.join(out, name + ('.png' if not a.angles else '_angles.png')))
    for s in shots: os.remove(s)
    print('PICTURE', os.path.join(out, name + ('.png' if not a.angles else '_angles.png')))

sys.exit(bad)
