"""Tests modzip.h: python ziptest.py   (builds ziptest.exe first, needs Visual Studio's C++ tools; about 20 s)"""
import os, random, shutil, struct, subprocess, sys, tempfile, zipfile
here = os.path.dirname(os.path.abspath(__file__))
vc = r'C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat'
work = tempfile.mkdtemp(prefix='ziptest_')
exe = os.path.join(work, 'ziptest.exe')
bat = os.path.join(work, 'b.bat')
open(bat, 'w').write(f'@call "{vc}" >nul\n@cl /nologo /O2 /MT /W3 /EHsc /RTC1- "{here}\\ziptest.cpp" /Fo"{work}\\\\" /Fe"{exe}"\n'.replace(' /RTC1-', ''))
p = subprocess.run(['cmd', '/c', bat], capture_output=True, text=True)
if not os.path.exists(exe):
    sys.exit(p.stdout + p.stderr)

game = os.path.join(work, 'Viscera')
mods = os.path.join(game, 'Mods')
fails = n = 0
random.seed(5)
TXT = b'\xef\xbb\xbfName=My mod\r\nVersion=1\r\n# Main=No.No\r\nReplace=A.B.C -> MyMod.X.C\r\nMain = MyMod.MyMain\r\n'
big = b''.join(random.choice([b'abcabcabc', bytes(random.randrange(256) for _ in range(40)), b'\0' * 700]) for _ in range(20000))
FILES = {'mod.txt': TXT, 'MyMod.u': big, 'MyModSounds.upk': bytes(random.randrange(256) for _ in range(300000)), 'empty.txt': b'', 'Extra/readme.txt': b'hi' * 5000}


def tree(d):
    return {os.path.relpath(os.path.join(a, f), d).replace('\\', '/'): open(os.path.join(a, f), 'rb').read() for a, _, fs in os.walk(d) for f in fs}


def make(path, files, method=zipfile.ZIP_DEFLATED, level=6, raw=None):
    with zipfile.ZipFile(path, 'w', method, compresslevel=level if method == zipfile.ZIP_DEFLATED else None) as z:
        for k, v in files.items():
            i = zipfile.ZipInfo(k)
            i.filename = k          # (ZipInfo cleans names: put the wanted one back)
            i.compress_type = method
            z.writestr(i, v, compresslevel=level if method == zipfile.ZIP_DEFLATED else None)
    if raw:
        d = bytearray(open(path, 'rb').read())
        raw(d)
        open(path, 'wb').write(d)


def case(what, name, build, mod=None, problem=None, before=None):
    """mod: {folder: files} that must be there afterwards; problem: a word of the message, and nothing may have changed"""
    global fails, n
    n += 1
    shutil.rmtree(game, ignore_errors=True)
    os.makedirs(mods)
    open(os.path.join(game, 'outside.txt'), 'w').write('untouched')
    if before:
        before()
    build(os.path.join(mods, name))
    was = tree(game)
    out = subprocess.run([exe, mods, name], capture_output=True, text=True, timeout=60).stdout
    now = tree(game)
    msg = [l[8:] for l in out.splitlines() if l.startswith('PROBLEM')][0].strip() if 'PROBLEM' in out else 'CRASHED: ' + out
    ok = open(os.path.join(game, 'outside.txt')).read() == 'untouched' and not os.path.exists(os.path.join(game, 'QoL unpacking'))
    ok = ok and not os.path.exists(os.path.join(work, 'evil.txt'))
    if problem is not None:
        ok = ok and problem in msg and msg and now == was
    else:
        want = {'outside.txt': b'untouched', 'Mods/Unpacked zips/' + name: was['Mods/' + name]}
        for f, files in mod.items():
            want.update({f'Mods/{f}/{k}': v for k, v in files.items()})
        ok = ok and not msg and now == want
    fails += not ok
    print('PASS' if ok else 'FAIL', what, '' if ok else (msg, sorted(set(now) ^ set(want if problem is None else was))[:6]), ('-> ' + msg) if msg and ok else '')


sub = lambda d, files=FILES: {d + k: v for k, v in files.items()}
for lv in (1, 6, 9):
    case(f'folder in a zip, level {lv}', 'MyMod.zip', lambda p, lv=lv: make(p, sub('MyMod/'), level=lv), {'MyMod': FILES})
case('not compressed', 'MyMod.zip', lambda p: make(p, sub('MyMod/'), zipfile.ZIP_STORED), {'MyMod': FILES})
case('no folder, and the name Nexus gives it', 'My mod-123-1-0-1767000000 (1).zip', lambda p: make(p, FILES), {'MyMod': FILES})
case('one folder too many', 'x.zip', lambda p: make(p, sub('MyMod_1.0/MyMod/')), {'MyMod': FILES})
case('another folder name than the package', 'x.zip', lambda p: make(p, sub('Cool Mod v2/')), {'MyMod': FILES})
case('a mod without code goes by its folder', 'x.zip', lambda p: make(p, {'Sound pack/mod.txt': b'Name=x\n', 'Sound pack/a.upk': b'1'}), {'Sound pack': {'mod.txt': b'Name=x\n', 'a.upk': b'1'}})
two = {'mod.txt': b'Main=Other.M\n', 'Other.u': b'xyz'}
case('two mods in one zip', 'x.zip', lambda p: make(p, {**sub('MyMod/'), **sub('Other/', two)}), {'MyMod': FILES, 'Other': two})


def powershell(p):
    d = os.path.join(work, 'src')
    shutil.rmtree(d, ignore_errors=True)
    for k, v in FILES.items():
        os.makedirs(os.path.dirname(os.path.join(d, 'MyMod', k)), exist_ok=True)
        open(os.path.join(d, 'MyMod', k), 'wb').write(v)
    subprocess.run(['powershell', '-NoProfile', '-Command', f"Compress-Archive -Path '{d}\\MyMod' -DestinationPath '{p}'"], check=True)


case("made by Windows' own Compress-Archive", 'MyMod.zip', powershell, {'MyMod': FILES})


def old():
    os.makedirs(os.path.join(mods, 'MyMod'))
    for f, v in (('mod.txt', b'Version=0'), ('MyMod.u', b'old'), ('Gone.upk', b'not in the new version')):
        open(os.path.join(mods, 'MyMod', f), 'wb').write(v)


case('a newer version replaces the old one, leftovers and all', 'MyMod.zip', lambda p: make(p, sub('MyMod/')), {'MyMod': FILES}, before=old)
case("a damaged update leaves the old version alone", 'MyMod.zip', lambda p: (make(p, sub('MyMod/')), open(p, 'r+b').truncate(200000)), problem='damaged', before=old)
case("a folder that isn't a mod isn't replaced", 'MyMod.zip', lambda p: make(p, sub('MyMod/')), problem="isn't a mod", before=lambda: (os.makedirs(os.path.join(mods, 'MyMod')), open(os.path.join(mods, 'MyMod', 'my notes.txt'), 'w').write('mine')))

case('no mod.txt', 'x.zip', lambda p: make(p, {'a/b.txt': b'1'}), problem='no mod.txt')
case('not a zip', 'x.zip', lambda p: open(p, 'wb').write(b'<html>not found</html>' * 50), problem='damaged')
case('empty file', 'x.zip', lambda p: open(p, 'wb').close(), problem='damaged')
case('a changed byte', 'x.zip', lambda p: make(p, sub('MyMod/'), raw=lambda d: d.__setitem__(150000, d[150000] ^ 1)), problem='damaged')
case('password', 'x.zip', lambda p: make(p, sub('MyMod/'), raw=lambda d: d.__setitem__(d.index(b'PK\x01\x02') + 8, d[d.index(b'PK\x01\x02') + 8] | 1)), problem='password')
case('bzip2 inside', 'x.zip', lambda p: make(p, sub('MyMod/'), zipfile.ZIP_BZIP2), problem='unzip it yourself')
case('claims to be 3 GB', 'x.zip', lambda p: make(p, sub('MyMod/'), raw=lambda d: struct.pack_into('<I', d, d.index(b'PK\x01\x02') + 24, 3 << 30)), problem='too big')
case('says 10 bytes, holds more', 'x.zip', lambda p: make(p, {'MyMod/mod.txt': TXT, 'MyMod/a.u': b'\0' * 100000}, raw=lambda d: struct.pack_into('<I', d, d.rindex(b'PK\x01\x02') + 24, 10)), problem='damaged')
for bad in ('../../evil.txt', 'MyMod/../../../evil.txt', '/evil.txt', 'C:/evil.txt', 'MyMod/..\\..\\..\\evil.txt', 'MyMod/a:b.txt', 'MyMod/CON', 'MyMod/nul.txt', 'MyMod/com1.u', 'MyMod/dot.', 'MyMod//x.txt', 'MyMod/\u00e9.txt', 'MyMod/' + 'n' * 150):
    outside = not bad.startswith('MyMod')
    good = {'MyMod': FILES}
    # files outside the mod's own folder in the zip are simply not unpacked; bad names inside it stop everything
    case('bad name ' + ascii(bad)[:40], 'x.zip', lambda p, bad=bad: make(p, {**sub('MyMod/'), bad: b'evil'}), good if outside else None, None if outside else "isn't allowed")
case('bad name, no folder', 'x.zip', lambda p: make(p, {**FILES, '../../evil.txt': b'evil'}), problem="isn't allowed")
case('a package with a path for a name', 'x.zip', lambda p: make(p, {'mod.txt': b'Main=a' + bytes([92]) + b'b.X'}), problem='name the loader')

# noise: damage a small zip in 3000 places; it may be refused or (where it doesn't matter) unpacked right, never crash or write elsewhere
small = {'MyMod/mod.txt': TXT, 'MyMod/a.u': b'hello world ' * 40}
src = os.path.join(work, 'small.zip')
make(src, small)
base = open(src, 'rb').read()
crash = wrong = 0
for k in range(400):
    shutil.rmtree(game, ignore_errors=True)
    os.makedirs(mods)
    d = bytearray(base)
    for _ in range(random.choice((1, 1, 2, 8))):
        d[random.randrange(len(d))] = random.randrange(256)
    open(os.path.join(mods, 'x.zip'), 'wb').write(d)
    q = subprocess.run([exe, mods, 'x.zip'], capture_output=True, text=True, timeout=30)
    crash += q.returncode != 0
    wrong += any(not f.startswith('Mods/') for f in tree(game))
n += 1
fails += bool(crash or wrong)
print('PASS' if not (crash or wrong) else 'FAIL', '400 randomly damaged zips: crashes', crash, 'files outside Mods', wrong)
print(f'DONE {n} cases, failed={fails}')
shutil.rmtree(work, ignore_errors=True)
