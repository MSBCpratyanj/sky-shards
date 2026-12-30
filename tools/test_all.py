"""Runs every test that needs no window, several at once, and says what failed. Takes 30 to 60 minutes.

    python tools/test_all.py               everything
    python tools/test_all.py boss_ du_     only groups whose name begins like this
    python tools/test_all.py --list        the names
    python tools/test_all.py --jobs=3      how many at once (5)

Logs: .godot/logs/<group>.log. Tests with a window (save, build, game, anchor, settings): tools/run_hidden.ps1."""
import concurrent.futures, glob, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = "Godot_v4.7.2-stable_win64_console.exe"
LIMIT = 900  # seconds for one group
sp = [one["id"] for one in (lambda d: d if isinstance(d, list) else d["species"])(json.load(open(os.path.join(ROOT, "data/species.json"), encoding="utf8")))]
A = []


def t(name, file, options=""):
    A.append((name, file, options.split()))


# fmt: off
for i in range(4): t(f'ta{i}','test_taming.gd','--limit=400 --only='+','.join(sp[i*6:i*6+6]))
for i in range(8): t(f'ri{i}','test_riding.gd','--limit=400 --only='+','.join(sp[i*3:i*3+3]))
for p in 'grove quarry marsh hollow storm skyheart places rules'.split(): t('gu_'+p,'test_guardians.gd','--only='+p)
for p in 'calendar weather events currents glider save'.split(): t('sk_'+p,'test_sky.gd','--only='+p)
for p in 'visit kinds walk save odd crowded creature friends sky'.split(): t('wr_'+p,'test_wrecks.gd','--only='+p)
for p in 'room grove quarry marsh hollow storm'.split(): t('is_'+p,'test_islands.gd','--only='+p)
for p in '123': t('hl'+p,'test_home_life.gd','--part='+p)
for p in '1234': t('we'+p,'test_weapons.gd','--part='+p)
for n in 'menus homes modes photo sound'.split(): t(n,f'test_{n}.gd')
t('homes_old','test_homes.gd','--only=old')
t('su1','test_survival.gd','--only=hunger,cooking'); t('su2','test_survival.gd','--only=bed,bags,saving')
for p in 'gliders hook shore limits weather charms save'.split(): t('hk_'+p,'test_hook.gd','--only='+p)
for n in 'grid seams stuck water inventory gathering map levels storage old_home story progress ruins restoration energy companions'.split(): t(n,f'test_{n}.gd')
for p in '123': t('fp'+p,'test_friend_page.gd','--part='+p)
for p in '12': t('bo'+p,'test_boosts.gd','--part='+p)
for n in 'jobs eggs'.split(): t(n,f'test_{n}.gd')
for p in 'plan files isle save gates travel wake base finds climate story pages'.split(): t('ou_'+p,'test_outer.gd','--only='+p)
t('ou_ground','test_outer.gd','--isles=ember --only=ground')
t('ou_caves','test_outer.gd','--isles=1,frost --only=caves')
t('ou_egg','test_outer.gd','--isles=1,frost,ember --only=egg')
t('ou_lava','test_outer.gd','--isles=1,ember --only=finds')
t('du_plan','test_dungeons.gd','--only=plan')
for p,i in zip('light weights water leaps song guards rules save'.split(),'ember jungle frost salt bones dunes frost ember'.split()): t('du_'+p,'test_dungeons.gd',f'--only={p} --isles=1,{i} --limit=900')
for p in 'base mycel_matron tidecrown facet'.split(): t('boss_'+p,'test_bosses.gd',f'--only={p}')
for p in 'sandmaw rimehorn cinderjaw'.split(): t('boss_'+p,'test_bosses.gd',f'--only={p} --seed=8')
for p in 'dunes frost coral mushroom salt ember'.split(): t('du_boss_'+p,'test_dungeons.gd',f'--only=boss --isles=1,{p} --limit=1500')
t('biomes','test_biomes.gd','--isles=1,mushroom,coral,blossom')
t('journey','test_journey.gd')
t('release_home','test_release_home.gd','--isles=1,dunes')
for p in 'beaten tamed stays whistle photo images finished dying'.split(): t('mishap_'+p,'test_mishaps.gd','--isles=1,frost --only='+p)
t('goods','test_isle_goods.gd','--isles=1')
for p in 'dunes frost ember bones salt jungle mushroom coral blossom'.split(): t(f'near_{p}','test_islands.gd',f'--isles={p} --only={p} --near --limit=900')
for d,i in zip([1,2,3,5,6,9,7,8,4],'dunes frost ember bones salt jungle mushroom coral blossom'.split()): t(f'du_play{d}','test_dungeons.gd',f'--only=play --dice={d} --isles=1,{i} --limit=1500')
for p in sorted(os.path.basename(f)[:-5] for f in glob.glob(os.path.join(ROOT,'data/isles/*.json'))): t('isle_'+p,'test_islands.gd',f'--isles={p} --only={p} --limit=900')
for n in 'supply tips renderer'.split(): t(n,f'test_{n}.gd')
# fmt: on


def run(group):
    name, file, options = group
    home = os.path.join(ROOT, ".godot", "test_user")
    logs = os.path.join(ROOT, ".godot", "logs")
    os.makedirs(home, exist_ok=True)
    os.makedirs(logs, exist_ok=True)
    call = [GODOT, "--headless", "--fixed-fps", "60", "--path", ROOT, "--script", "res://tests/" + file] + (["--"] + options if options else [])
    try:
        text, late = subprocess.run(call, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=dict(os.environ, APPDATA=home), timeout=LIMIT).stdout, False
    except subprocess.TimeoutExpired as error:
        text, late = error.stdout or b"", True
    lines = text.decode("utf-8", "replace").splitlines()
    with open(os.path.join(logs, name + ".log"), "w", encoding="utf-8") as file:
        file.write("\n".join(lines))
    bad = [line for line in lines if line.startswith("FAIL") or "SCRIPT ERROR" in line or "Parse Error" in line]
    if late or not any(line.startswith("Results: 0 failed") for line in lines):
        bad.append("out of time" if late else "it did not end with 'Results: 0 failed'")
    return name, sum(line.startswith("PASS") for line in lines), bad


words = [word for word in sys.argv[1:] if not word.startswith("--")]
if words:
    A = [group for group in A if group[0].startswith(tuple(words))]
if "--list" in sys.argv:
    sys.exit(print("\n".join(group[0] for group in A)))
jobs = next((int(word[7:]) for word in sys.argv if word.startswith("--jobs=")), 5)
passed, failed = 0, []
with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    for name, count, bad in pool.map(run, A):
        passed += count
        print(f"{name}: {count} passed" + "".join("\n    " + line[:300] for line in bad), flush=True)
        if bad:
            failed.append(name)
print(f"{len(A)} groups, {passed} checks passed, {len(failed)} groups with faults" + (": " + ", ".join(failed) if failed else ""))
sys.exit(1 if failed else 0)
