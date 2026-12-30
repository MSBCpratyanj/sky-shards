"""Makes the game for other PCs:  python tools/make_game.py

  build/SkyShards/       the folder to copy: SkyShards.exe, SkyShards.pck, README.txt, GODOT_LICENSE.txt
  build/SkyShards.zip    the same in one file

SkyShards.exe is the Godot program of this PC under another name. It plays the .pck beside it, so both files
have to stay together. With Godot's export templates installed, Project > Export in the editor makes a smaller one.
"""
import os, shutil, subprocess, sys, zipfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, 'build', 'SkyShards'); pck = os.path.join(out, 'SkyShards.pck')
godot = shutil.which('Godot_v4.7.2-stable_win64.exe') or sys.exit('Godot_v4.7.2-stable_win64.exe is not on the PATH')
os.makedirs(out, exist_ok=True)
open(os.path.join(root, 'build', '.gdignore'), 'w').close()  # Godot leaves this folder alone
if os.path.exists(pck): os.remove(pck)


def run(*args):
    r = subprocess.run([godot, '--headless', '--path', root, *args], capture_output=True, text=True, encoding='utf-8', errors='replace', creationflags=0x08000000)
    return r.stdout + r.stderr


run('--import')
log = run('--export-pack', 'Windows', pck)
if not os.path.exists(pck) or 'SCRIPT ERROR' in log: sys.exit('Packing failed:\n' + log[-3000:])
shutil.copyfile(godot, os.path.join(out, 'SkyShards.exe'))
script = os.path.join(root, 'build', 'license.gd')
open(script, 'w').write('extends SceneTree\nfunc _init() -> void:\n\tFileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(Engine.get_license_text())\n\tquit()\n')
run('--script', script, '--', os.path.join(out, 'GODOT_LICENSE.txt')); os.remove(script)
open(os.path.join(out, 'README.txt'), 'w', newline='\r\n').write('''SKY SHARDS

Start: SkyShards.exe. Keep SkyShards.pck in the same folder.
Windows may say "Windows protected your PC", because the program is not signed.
Choose "More info", then "Run anyway".

Needs: Windows 10 or 11, 64 bit, and a graphics card with Vulkan or OpenGL 3.3.
Slow? Press Esc and choose a lower preset under Graphics.
If the picture stays black, start it from a command window with:
    SkyShards.exe --rendering-method gl_compatibility
If it became black after you chose another renderer in the menu, delete
renderer.cfg in the folder of the saves (see below).

F1 shows the controls. The game saves by itself.
Saves are in %APPDATA%\\Godot\\app_userdata\\Sky Shards
Copy home.json from there to another PC to go on with the same home,
and the folder "homes" too if you have more than one.

Made with Godot Engine, see GODOT_LICENSE.txt.
''')
target = os.path.join(root, 'build', 'SkyShards.zip')
with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for f in sorted(os.listdir(out)): z.write(os.path.join(out, f), 'SkyShards/' + f)
for f in [*(os.path.join(out, x) for x in sorted(os.listdir(out))), target]: print('%7.1f MB  %s' % (os.path.getsize(f) / 1e6, os.path.relpath(f, root)))
