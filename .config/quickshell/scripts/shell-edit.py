#!/usr/bin/env python3
"""kw shell: change the desktop shell in a copy, and swap it in only if it loads.

The shell is also the lock screen and the password prompt, so nobody edits ~/.config/quickshell directly.

  kw shell                 open copies, and what `undo` would take back
  kw shell edit NAME       make a copy (or show the one there is); prints the folder to edit
  kw shell diff NAME       what the copy changes
  kw shell check NAME      compile the copy without showing or starting anything
  kw shell apply NAME      take in newer live edits, check, swap in, watch it load, put it back on failure
  kw shell undo            take back the last apply
  kw shell drop NAME [--force]   delete a copy; --force when it has changes that were never applied
"""
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

LIVE = Path.home() / '.config/quickshell'
STORE = Path.home() / '.local/state/kw/shell'
BACKUPS = STORE / '.applied'
KEEP = 10
PROBE = 'kw-probe.qml'
ANSI = re.compile(r'\x1b\[[0-9;]*m')
SKIP = {'__pycache__', '.git'}


class Stop(Exception):
    pass


def files(root):
    return {str(p.relative_to(root)) for p in root.rglob('*')
            if p.is_file() and not SKIP & set(p.relative_to(root).parts) and p.name != PROBE}


def read(path):
    """Content and executable bit, or None when there is no file."""
    try:
        return path.read_bytes(), bool(path.stat().st_mode & 0o100)
    except FileNotFoundError:
        return None


def put(source, target):
    """Copy one file in a single step, so a watcher never reads half of it."""
    target.parent.mkdir(parents=True, exist_ok=True)
    temp = target.with_name(f'.{target.name}.kw-new')
    shutil.copy2(source, temp)
    os.replace(temp, target)


def changed(old, new):
    return sorted(f for f in files(old) | files(new) if read(old / f) != read(new / f))


def copy_of(name, must=True):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]*', name):
        raise Stop('Use a short name: small letters, digits and dashes.')
    root = STORE / name
    if must and not (root / 'work').is_dir():
        raise Stop(f'No copy called {name}. Start one with: kw shell edit {name}')
    return root / 'base', root / 'work'


def edit(name):
    base, work = copy_of(name, must=False)
    if work.is_dir():
        print(f'Already open, {len(changed(base, work))} changed files:')
    else:
        base.parent.mkdir(parents=True)
        for target in (base, work):
            shutil.copytree(LIVE, target, ignore=shutil.ignore_patterns(*SKIP))
    print(work)


def merge(base, work):
    """Bring live edits made since the copy was taken into the copy; names of files that clash."""
    clashes, taken = [], []
    for f in changed(base, LIVE):
        mine, old, live = read(work / f), read(base / f), read(LIVE / f)
        if mine == old:
            if live:
                put(LIVE / f, work / f)
            else:
                (work / f).unlink()
            taken.append(f)
        elif mine != live:
            if None in (mine, old, live):
                clashes.append(f)
            else:
                code = subprocess.run(['git', 'merge-file', '-L', 'yours', '-L', 'before', '-L', 'live',
                                       work / f, base / f, LIVE / f], stderr=subprocess.DEVNULL).returncode
                (clashes if code else taken).append(f)
        if live:
            put(LIVE / f, base / f)
        else:
            (base / f).unlink(missing_ok=True)
    if taken:
        print('Took in newer live edits: ' + ', '.join(taken))
    if clashes:
        raise Stop('Changed both live and in this copy:\n  ' + '\n  '.join(clashes)
                   + f'\nNothing was applied. Settle these in {work} (<<<<<<< marks the spots; a file that one side '
                     'deleted has none), then apply again.')


def lint(work, name):
    path = work / name
    if path.suffix not in ('.qml', '.py', '.sh', '.json', '') or not path.is_file():
        return ''
    try:
        body = path.read_text()
    except UnicodeDecodeError:
        return ''
    if re.search(r'^(<{7}|>{7}) ', body, re.M):
        return f'{name}: a merge conflict is still in it'
    shebang = body.split('\n', 1)[0]
    try:
        if path.suffix == '.py' or shebang.startswith('#!') and 'python' in shebang:
            compile(body, name, 'exec')
        elif path.suffix == '.json':
            json.loads(body)
        elif shebang.startswith('#!') and re.search(r'\b(ba)?sh\b', shebang):
            result = subprocess.run(['bash', '-n', path], capture_output=True, text=True)
            return result.stderr.replace(str(work) + '/', '').strip()
    except (SyntaxError, ValueError) as error:
        return f'{name}: {error}'
    return ''


def check(work, names):
    with ThreadPoolExecutor() as pool:
        errors = [line for line in pool.map(lambda f: lint(work, f), names) if line]
    if errors:
        raise Stop('Does not pass:\n  ' + '\n  '.join(errors))
    # The real root inside a Component: Quickshell compiles every type it uses and creates none of them,
    # so no second bar, notification server or password agent appears.
    source = (work / 'shell.qml').read_text()
    head, found, body = source.partition('ShellRoot {')
    if not found:
        raise Stop('shell.qml has no "ShellRoot {" to check.')
    probe = work / PROBE
    probe.write_text(f'{head}ShellRoot {{ Timer {{ interval: 1; running: true; onTriggered: Qt.quit() }} '
                     f'Component {{ ShellRoot {{{body}\n}} }}\n')
    try:
        result = subprocess.run(['quickshell', '-p', probe], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=20)
        log = ANSI.sub('', result.stdout)
    except subprocess.TimeoutExpired:
        raise Stop('The check hung for 20 seconds.') from None
    finally:
        probe.unlink(missing_ok=True)
    if 'Configuration Loaded' not in log:
        causes = [line.split('caused by ', 1)[1] for line in log.splitlines() if 'caused by ' in line]
        raise Stop('Does not load:\n  ' + '\n  '.join(causes or log.splitlines()[-8:]))


def ready():
    """Refuse at a moment when a reload would get in his way."""
    if subprocess.run(['systemctl', '--user', 'is-active', '-q', 'kw-shell.service']).returncode:
        raise Stop('The shell is not running, so there is no way to see the change load.')
    state = subprocess.run(['qs', 'ipc', 'call', 'kw', 'lockState'], capture_output=True, text=True).stdout.strip()
    if state != 'open':
        raise Stop(f'The screen is locked ({state or "no answer"}). Apply once it is unlocked.')
    if 'namespace: kw-auth' in subprocess.run(['hyprctl', 'layers'], capture_output=True, text=True).stdout:
        raise Stop('A password prompt is open, and a reload would cancel it.')


def journal(since):
    return ANSI.sub('', subprocess.run(['journalctl', '--user', '-u', 'kw-shell.service', '--since', f'@{since:.6f}',
                                        '-o', 'cat', '-q'], capture_output=True, text=True).stdout)


def outcome(since, wait):
    """The last load result since a moment, once no reload is under way: loaded, failed or none."""
    end = time.time() + wait
    last, steady = 'none', 0
    while time.time() < end or last != 'none' and steady < 3:
        time.sleep(.4)
        found = re.findall(r'Reloading configuration|Configuration Loaded|Failed to load configuration', journal(since))
        now = {'C': 'loaded', 'F': 'failed', 'R': 'none'}[found[-1][0]] if found else 'none'
        steady = steady + 1 if now == last else 0
        last = now
        if last != 'none' and steady >= 3:
            break
    return last


def swap(source, names):
    """Make these live files match `source`; returns the load result and the log since."""
    since = time.time()
    for f in sorted(names, key=lambda f: ((LIVE / f).exists(), f == 'shell.qml')):
        if (source / f).exists():
            put(source / f, LIVE / f)
    for f in names:
        if not (source / f).exists():
            (LIVE / f).unlink(missing_ok=True)
    if not any(f.endswith(('.qml', '.js')) for f in names):
        return 'loaded', ''
    result = outcome(since, 4)
    if result == 'none':  # the file watcher misses some edits
        put(LIVE / 'shell.qml', LIVE / 'shell.qml')
        result = outcome(since, 5)
    return result, journal(since)


def settle(base, names):
    """Record what is live now as the copy's starting point."""
    for f in names:
        if (LIVE / f).exists():
            put(LIVE / f, base / f)
        else:
            (base / f).unlink(missing_ok=True)


def land(source, names, before):
    result, log = swap(source, names)
    if result != 'loaded':
        back, _ = swap(before, names)
        causes = [line.split('caused by ', 1)[1] for line in log.splitlines() if 'caused by ' in line]
        raise Stop(('It failed to load live' if result == 'failed' else 'The shell never reloaded')
                   + f', so the old files are back ({back}).' + ''.join(f'\n  {c}' for c in causes))
    for line in dict.fromkeys(re.findall(r'.*(?:TypeError|ReferenceError|Binding loop|binding loop).*', log)):
        print('Loaded, but warns: ' + line.strip())


def apply(name):
    base, work = copy_of(name)
    merge(base, work)
    names = changed(LIVE, work)
    if not names:
        print('Nothing to apply.')
        return
    check(work, names)
    ready()
    entry = BACKUPS / f'{time.time_ns()}-{name}'
    for side, root in (('before', LIVE), ('after', work)):
        (entry / side).mkdir(parents=True)
        for f in names:
            if (root / f).exists():
                put(root / f, entry / side / f)
    (entry / 'files.json').write_text(json.dumps(names))
    try:
        land(work, names, entry / 'before')
    except Stop:
        shutil.rmtree(entry)
        raise
    settle(base, names)
    for old in sorted(BACKUPS.iterdir())[:-KEEP]:
        shutil.rmtree(old)
    print('Live now:\n  ' + '\n  '.join(names) + '\nNot committed. kw shell undo takes it back.')


def label(entry):
    stamp, name = entry.name.split('-', 1)
    return f'{name}, applied {time.strftime("%F %H:%M", time.localtime(int(stamp) / 1e9))}'


def undo():
    entries = sorted(BACKUPS.iterdir()) if BACKUPS.is_dir() else []
    if not entries:
        raise Stop('Nothing to undo.')
    entry = entries[-1]
    names = json.loads((entry / 'files.json').read_text())
    later = [f for f in names if read(LIVE / f) != read(entry / 'after' / f)]
    if later:
        raise Stop('Changed again since that apply, so undo would lose newer work: ' + ', '.join(later))
    ready()
    land(entry / 'before', names, entry / 'after')
    base = STORE / entry.name.split('-', 1)[1] / 'base'
    if base.is_dir():  # its copy keeps the edit, as not applied
        settle(base, names)
    shutil.rmtree(entry)
    print(f'Took back {label(entry)}: ' + ', '.join(names))


def drop(name, force):
    base, work = copy_of(name)
    left = changed(base, work)
    if left and not force:
        raise Stop('Not applied yet: ' + ', '.join(left) + f'\nTo delete them anyway: kw shell drop {name} --force')
    shutil.rmtree(work.parent)
    print(f'Deleted the copy {name}.')


def status():
    copies = sorted(p for p in STORE.iterdir() if (p / 'work').is_dir()) if STORE.is_dir() else []
    for path in copies:
        print(f'{path.name}: {len(changed(path / "base", path / "work"))} changed files · {path / "work"}')
    if not copies:
        print('No open copies. Start one with: kw shell edit NAME')
    entries = sorted(BACKUPS.iterdir()) if BACKUPS.is_dir() else []
    if entries:
        print(f'Undo would take back: {label(entries[-1])}')


def main(args):
    STORE.mkdir(parents=True, exist_ok=True)
    with open(STORE / '.lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)  # two sessions never swap at once
        match args:
            case []:
                status()
            case ['edit', name]:
                edit(name)
            case ['diff', name]:
                base, work = copy_of(name)
                subprocess.run(['git', '--no-pager', 'diff', '--no-index', '--', base, work])
            case ['check', name]:
                base, work = copy_of(name)
                check(work, changed(base, work))
                print('Loads.')
            case ['apply', name]:
                apply(name)
            case ['undo']:
                undo()
            case ['drop', name]:
                drop(name, False)
            case ['drop', name, '--force']:
                drop(name, True)
            case _:
                raise Stop(__doc__.strip())


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except Stop as error:
        sys.exit(str(error))
