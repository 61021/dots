#!/usr/bin/env python3
"""Backend of the Settings window (settings/).

  settings.py read PAGE            the page's values as JSON
  settings.py hypr KEY JSON        a Hyprland option, live and in ~/.config/hypr/settings.lua
  settings.py idle STEP MINUTES    a step of hypridle.conf, then restart hypridle
  settings.py scale NAME SCALE | mode NAME MODE | hdr NAME on|off | arrange HOW | wallpaper PATH | wallpaper-add | default MIME,MIME APP.desktop
  settings.py autostart FILE on|off | timezone ZONE | ntp on|off | light N | forget UUID...

An action prints nothing, or the line to show and exits 1.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HOME = Path.home()
HYPR = HOME / '.config/hypr'
SAVED = HYPR / 'settings.lua'
IDLE = HYPR / 'hypridle.conf'
WALLS = HOME / 'stuff/constants/wallpapers'
AUTOSTART = HOME / '.config/autostart'
# key -> (path in hl.config, option name for hyprctl, type)
OPTIONS = {
    'mouseSpeed': ('input.sensitivity', 'input:sensitivity', float),
    'leftHanded': ('input.left_handed', 'input:left_handed', bool),
    'mouseNatural': ('input.natural_scroll', 'input:natural_scroll', bool),
    'accel': ('input.accel_profile', 'input:accel_profile', str),
    'natural': ('input.touchpad.natural_scroll', 'input:touchpad:natural_scroll', bool),
    'tap': ('input.touchpad.tap_to_click', 'input:touchpad:tap-to-click', bool),
    'typing': ('input.touchpad.disable_while_typing', 'input:touchpad:disable_while_typing', bool),
    'scroll': ('input.touchpad.scroll_factor', 'input:touchpad:scroll_factor', float),
    'layouts': ('input.kb_layout', 'input:kb_layout', str),
    'repeatRate': ('input.repeat_rate', 'input:repeat_rate', int),
    'repeatDelay': ('input.repeat_delay', 'input:repeat_delay', int),
    'animations': ('animations.enabled', 'animations:enabled', bool),
}
IDLE_STEPS = {'dim': 'set 5%', 'lock': 'lock-session', 'off': 'action = "off"', 'sleep': 'systemctl suspend'}
APPS = [
    ('Web', 'globe-simple', ['x-scheme-handler/https', 'x-scheme-handler/http', 'text/html']),
    ('Mail', 'envelope-simple', ['x-scheme-handler/mailto']),
    ('Files', 'folder', ['inode/directory']),
    ('Videos', 'video-camera', ['video/mp4', 'video/x-matroska', 'video/webm', 'video/quicktime']),
    ('Music', 'music-notes', ['audio/mpeg', 'audio/flac', 'audio/ogg', 'audio/x-wav']),
    ('Photos', 'image', ['image/png', 'image/jpeg', 'image/webp', 'image/gif']),
    ('PDF', 'file-pdf', ['application/pdf']),
    ('Text', 'file-text', ['text/plain', 'text/markdown']),
]


class Fail(Exception):
    pass


def text(path):
    try:
        return Path(path).read_text(errors='replace').strip()
    except OSError:
        return ''


def output(*args, timeout=4):
    try:
        return subprocess.run(args, text=True, capture_output=True, timeout=timeout).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ''


def atomic(path, value):
    with tempfile.NamedTemporaryFile('w', prefix='.kw-041640964002-', dir=path.parent, delete=False) as handle:
        handle.write(value)
    if path.exists():
        shutil.copymode(path, handle.name)
    else:
        os.chmod(handle.name, 0o644)
    os.replace(handle.name, path)


def lua(value):
    if isinstance(value, bool):
        return str(value).lower()
    return json.dumps(value, ensure_ascii=False)


def config(key, value):
    parts = OPTIONS[key][0].split('.')
    return 'hl.config({ ' + ' = { '.join(parts) + ' = ' + lua(value) + ' }' * (len(parts) - 1) + ' })'


def evaluate(code):
    answer = output('hyprctl', 'eval', code)
    if answer != 'ok':
        raise Fail('Hyprland refused it: ' + (answer.splitlines() or ['no answer'])[0])


def saved():
    match = re.search(r'^-- (\{.*\})$', text(SAVED), re.M)
    return json.loads(match[1]) if match else {}


def option(key):
    data = json.loads(output('hyprctl', 'getoption', OPTIONS[key][1], '-j') or '{}')
    value = next((data[k] for k in ('bool', 'int', 'float', 'str') if k in data), None)
    return '' if value == '[[EMPTY]]' else value


def idle():
    result = {}
    for block in re.findall(r'^listener \{.*?^\}', text(IDLE), re.M | re.S):
        for step, mark in IDLE_STEPS.items():
            line = re.search(r'^\s*on-timeout\s*=.*$', block, re.M)
            seconds = re.search(r'^\s*timeout\s*=\s*(\d+)', block, re.M)
            if line and seconds and mark in line[0]:
                result[step] = round(int(seconds[1]) / 60)
    return result


def layout_names():
    names, section = [], ''
    for line in text('/usr/share/X11/xkb/rules/evdev.lst').splitlines():
        if line.startswith('!'):
            section = line[1:].strip()
        elif section == 'layout' and line.strip():
            code, name = line.split(maxsplit=1)
            if code != 'custom':
                names.append(dict(id=code, name=name))
    return names


def displays():
    result = []
    for item in json.loads(output('hyprctl', '-j', 'monitors', 'all') or '[]'):
        scales = [s for s in (1, 1.25, 1.5, 1.6, 2, 2.5, 3)
                  if (item['width'] / s).is_integer() and (item['height'] / s).is_integer() and item['width'] / s >= 960]
        panel = item['name'].startswith('eDP')
        result.append(dict(
            name=item['name'], panel=panel, title='Built-in display' if panel else item.get('model') or item['name'],
            width=item['width'], height=item['height'], rate=round(item['refreshRate'], 2), scale=item['scale'],
            scales=scales, enabled=not item.get('disabled'), hdr=item.get('colorManagementPreset') == 'hdr',
            mirror=item.get('mirrorOf', 'none') != 'none', modes=list(dict.fromkeys(item.get('availableModes', [])))))
    return result


def apps():
    import gi
    gi.require_version('Gio', '2.0')
    from gi.repository import Gio
    groups = []
    for title, icon, mimes in APPS:
        found = {}
        for app in Gio.AppInfo.get_all_for_type(mimes[0]):
            found.setdefault(app.get_id(), app.get_name())
        current = Gio.AppInfo.get_default_for_type(mimes[0], False)
        groups.append(dict(title=title, icon=icon, mimes=','.join(mimes), current=current.get_id() if current else '',
                           apps=[dict(id=k, name=v) for k, v in sorted(found.items(), key=lambda kv: kv[1].lower())]))
    startup = []
    for path in sorted(AUTOSTART.glob('*.desktop')):
        body = text(path)
        name = re.search(r'^Name=(.+)$', body, re.M)
        startup.append(dict(file=path.name, name=name[1] if name else path.stem,
                            on=not re.search(r'^Hidden=true$', body, re.M | re.I)))
    return dict(groups=groups, startup=startup)


def size(count):
    return f'{count / 1024 ** 3:.0f} GB'


def system():
    release = dict(re.findall(r'^(\w+)="?([^"\n]*)', text('/etc/os-release'), re.M))
    memory = re.search(r'^MemTotal:\s+(\d+)', text('/proc/meminfo'), re.M)
    cpu = re.search(r'^model name\s*:\s*(.+)$', text('/proc/cpuinfo'), re.M)
    gpus = []
    # From sysfs and the id list: lspci would wake the sleeping NVIDIA card.
    ids = text('/usr/share/hwdata/pci.ids')
    for device in sorted(Path('/sys/bus/pci/devices').iterdir()):
        if text(device / 'class').startswith('0x03'):
            vendor, code = text(device / 'vendor')[2:], text(device / 'device')[2:]
            block = re.search(rf'^{vendor}  .*\n((?:\t.*\n|#.*\n)*)', ids, re.M)
            model = re.search(rf'^\t{code}  (.*)$', block[1], re.M) if block else None
            inner = re.findall(r'\[([^\]]+)\]', model[1]) if model else []
            gpus.append({'10de': 'NVIDIA ', '1002': 'AMD '}.get(vendor, '') + (inner[-1] if inner else model[1] if model else code))
    disks = []
    for title, mount in (('System', '/'), ('Home', '/home')):
        usage = shutil.disk_usage(mount)
        disks.append(dict(title=title, used=usage.used / usage.total, line=f'{size(usage.free)} free of {size(usage.total)}'))
    update = [line for line in text('/var/log/pacman.log').splitlines() if 'starting full system upgrade' in line]
    backup = HOME / '.local/state/kw-notify/last-backup'
    clock = dict(line.split('=', 1) for line in output('timedatectl', 'show').splitlines() if '=' in line)
    days = int(float(text('/proc/uptime').split()[0]) // 60)
    return dict(
        host=os.uname().nodename, model=re.sub(r'_.*$', '', text('/sys/class/dmi/id/product_name')),
        cpu=re.sub(r'\s+w/.*$', '', cpu[1]) if cpu else '', gpus=gpus, memory=f'{int(memory[1]) / 1024 ** 2:.0f} GB' if memory else '',
        os=release.get('PRETTY_NAME', 'Linux'), kernel=os.uname().release, bios=text('/sys/class/dmi/id/bios_version'),
        hyprland=output('pacman', '-Q', 'hyprland').split(' ')[-1], packages=len(output('pacman', '-Qq').splitlines()),
        uptime=f'{days // 1440} d {days % 1440 // 60} h' if days >= 1440 else f'{days // 60} h {days % 60} min',
        disks=disks, updated=update[-1][1:11] if update else '',
        backup=time.strftime('%Y-%m-%d', time.localtime(backup.stat().st_mtime)) if backup.exists() else '',
        zone=clock.get('Timezone', ''), ntp=clock.get('NTP') == 'yes')


def saved_networks():
    rows, active = [], output('nmcli', '-t', '-f', 'UUID', 'connection', 'show', '--active').split()
    for line in output('nmcli', '-t', '-f', 'UUID,TYPE,TIMESTAMP,NAME', 'connection', 'show').splitlines():
        uuid, kind, stamp, name = line.split(':', 3)
        if kind == '802-11-wireless':
            rows.append(dict(uuid=uuid, name=name.replace('\\:', ':').replace('\\\\', '\\'), at=int(stamp or 0), active=uuid in active))
    rows.sort(key=lambda row: -row['at'])
    for row in rows:
        row['last'] = time.strftime('Last used %-d/%-m/%Y', time.localtime(row['at'])) if row['at'] else 'Never used'
    return rows


def read(page):
    if page == 'display':
        return dict(displays=displays())
    if page == 'power':
        return dict(idle=idle())
    if page == 'appearance':
        walls = sorted(p for p in WALLS.iterdir() if p.suffix.lower() in ('.jpg', '.jpeg', '.png', '.webp')) if WALLS.is_dir() else []
        return dict(walls=[str(p) for p in walls], wall=text(HOME / '.cache/last-wallpaper'), animations=option('animations'))
    if page == 'mouse':
        return {key: option(key) for key in ('mouseSpeed', 'leftHanded', 'mouseNatural', 'accel', 'natural', 'tap', 'typing', 'scroll')}
    if page == 'keyboard':
        names = layout_names()
        led = output('brightnessctl', '-d', 'asus::kbd_backlight', '-m').split(',')
        return dict(layouts=[code.strip() for code in (option('layouts') or 'us').split(',')], names=names,
                    repeatRate=option('repeatRate'), repeatDelay=option('repeatDelay'),
                    light=int(led[2]) if len(led) > 4 else -1, lightMax=int(led[4]) if len(led) > 4 else 0,
                    keys=json.loads(output(sys.executable, str(Path(__file__).with_name('keys-data.py'))) or '[]'))
    if page == 'apps':
        return apps()
    if page == 'system':
        return system()
    if page == 'zones':
        return dict(zones=output('timedatectl', 'list-timezones').splitlines())
    if page == 'saved':
        return dict(saved=saved_networks())
    raise Fail('Unknown page')


def run(*args, timeout=60):
    done = subprocess.run(args, text=True, capture_output=True, timeout=timeout)
    if done.returncode:
        raise Fail((done.stderr or done.stdout).strip().splitlines()[-1] if (done.stderr or done.stdout).strip() else 'It did not work')


def wallpaper(path):
    run('awww', 'img', str(path), '--transition-type', 'wipe', '--transition-fps', '60', '--transition-duration', '1')
    (HOME / '.cache/last-wallpaper').write_text(f'{path}\n')
    run('ln', '-sfn', str(path), str(HOME / '.cache/current-wallpaper'))  # hyprlock reads this one


def act(args):
    match args:
        case ['hypr', key, value] if key in OPTIONS:
            value = json.loads(value)
            kind = OPTIONS[key][2]
            value = float(value) if kind is float and isinstance(value, (int, float)) and not isinstance(value, bool) else value
            if not isinstance(value, kind) or (kind is int and isinstance(value, bool)):
                raise Fail('Unusable value')
            if kind is str and not re.fullmatch(r'[\w, ()-]*', value):
                raise Fail('Unusable value')
            evaluate(config(key, value))
            values = {**saved(), key: value}
            atomic(SAVED, '-- Written by the Settings window (quickshell/scripts/settings.py). hyprland.lua loads it last,\n'
                          '-- so a value here wins. Delete a line, or the file, to fall back to hyprland.lua.\n'
                          f'-- {json.dumps(values, ensure_ascii=False)}\n' + ''.join(config(k, v) + '\n' for k, v in values.items() if k in OPTIONS))
        case ['idle', step, minutes] if step in IDLE_STEPS and minutes.isdigit() and 1 <= int(minutes) <= 600:
            body, count = IDLE.read_text(), 0

            def swap(match):
                nonlocal count
                line = re.search(r'^\s*on-timeout\s*=.*$', match[0], re.M)
                if not line or IDLE_STEPS[step] not in line[0]:
                    return match[0]
                count += 1
                return re.sub(r'^(\s*timeout\s*=\s*)\d+( *)[^\n]*', lambda m: f'{m[1]}{int(minutes) * 60}{m[2] or "  "}# {minutes}min.', match[0], count=1, flags=re.M)

            body = re.sub(r'^listener \{.*?^\}', swap, body, flags=re.M | re.S)
            if count != 1:
                raise Fail('hypridle.conf has no such step')
            atomic(IDLE, body)
            # Not running means Keep awake, TV or Away mode stopped it; they start it again themselves.
            pids = output('pgrep', '-u', str(os.getuid()), '-x', 'hypridle').split()
            for pid in pids:
                os.kill(int(pid), 15)
            if pids:
                time.sleep(.3)
                evaluate('hl.exec_cmd("hypridle")')
        case ['scale', name, scale] if re.fullmatch(r'[\w-]+', name):
            screen = next((s for s in displays() if s['name'] == name), None)
            if not screen or float(scale) not in screen['scales']:
                raise Fail('That scale does not fit this screen')
            evaluate(f'hl.monitor({{ output = "{name}", scale = {float(scale)} }})')
        case ['mode', name, mode] if re.fullmatch(r'[\w-]+', name) and re.fullmatch(r'\d+x\d+@[\d.]+Hz', mode):
            if not any(s['name'] == name and mode in s['modes'] for s in displays()):
                raise Fail('That screen does not offer this mode')
            evaluate(f'hl.monitor({{ output = "{name}", mode = "{mode[:-2]}" }})')
        case ['hdr', name, 'on' | 'off' as state] if re.fullmatch(r'[\w-]+', name) and not name.startswith('eDP'):
            evaluate(f'hl.monitor({{ output = "{name}", cm = "{"hdr" if state == "on" else "srgb"}" }})')
        case ['arrange', 'extend' | 'mirror' | 'external' | 'laptop' as mode]:
            run(str(HYPR / 'scripts/display-mode.sh'), mode)
        case ['wallpaper', path] if Path(path).is_file():
            wallpaper(Path(path))
        case ['wallpaper-add']:
            picked = output('zenity', '--file-selection', '--title=Add a wallpaper', '--file-filter=Pictures | *.jpg *.jpeg *.png *.webp', timeout=600)
            if picked:
                target = WALLS / Path(picked).name
                if not target.exists():
                    shutil.copy2(picked, target)
                wallpaper(target)
        case ['default', mimes, app] if app.endswith('.desktop'):
            run('xdg-mime', 'default', app, *mimes.split(','))
        case ['autostart', name, 'on' | 'off' as state] if (AUTOSTART / name).is_file() and '/' not in name:
            path = AUTOSTART / name
            body = re.sub(r'^Hidden=.*\n?', '', path.read_text(), flags=re.M | re.I)
            if state == 'off':
                body = re.sub(r'^\[Desktop Entry\]\n', '[Desktop Entry]\nHidden=true\n', body, count=1, flags=re.M)
            atomic(path.resolve(), body)
        case ['timezone', zone] if zone in output('timedatectl', 'list-timezones').splitlines():
            run('timedatectl', 'set-timezone', zone, timeout=180)
        case ['ntp', 'on' | 'off' as state]:
            run('timedatectl', 'set-ntp', 'true' if state == 'on' else 'false', timeout=180)
        case ['light', level] if level.isdigit():
            run('brightnessctl', '-q', '-d', 'asus::kbd_backlight', 'set', level)
        case ['forget', *uuids] if uuids and all(re.fullmatch(r'[0-9a-f-]{36}', u) for u in uuids):
            for uuid in uuids:
                run('nmcli', 'connection', 'delete', 'uuid', uuid)
        case _:
            raise Fail('Unknown action')


if __name__ == '__main__':
    os.environ['LC_ALL'] = 'C.UTF-8'
    try:
        if len(sys.argv) == 3 and sys.argv[1] == 'read':
            print(json.dumps(read(sys.argv[2])))
        else:
            act(sys.argv[1:])
    except Fail as error:
        print(error)
        sys.exit(1)
    except (OSError, subprocess.SubprocessError, ValueError, KeyError) as error:
        print('It did not work: ' + str(error).splitlines()[0])
        sys.exit(1)
