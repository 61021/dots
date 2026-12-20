#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HOME = Path.home()
STATE = HOME / '.local/state/kw'
RUN = Path(os.environ['XDG_RUNTIME_DIR'])
HYPR = HOME / '.config/hypr/scripts'
STEAM = HOME / '.local/share/Steam/steamapps'
TIERS = ('light', 'standard', 'aaa')
LIMITS = ('0', '30', '60', '90', '120')
MEDIA = ('qbittorrent-nox', 'sonarr', 'radarr', 'prowlarr', 'lidarr', 'bazarr')


def text(path):
    try:
        return Path(path).read_text(errors='replace').strip()
    except OSError:
        return ''


def output(*args):
    try:
        return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL, timeout=2).strip()
    except (OSError, subprocess.SubprocessError):
        return ''


def run(*args):
    subprocess.run(args, check=True, timeout=12, stdout=subprocess.DEVNULL)


def atomic(path, value):
    path.parent.mkdir(mode=0o700, exist_ok=True, parents=True)
    with tempfile.NamedTemporaryFile('w', dir=path.parent, delete=False) as handle:
        handle.write(value + '\n')
    os.replace(handle.name, path)


def games():
    catalog = {}
    for line in text(HOME / '.config/kw/games.conf').splitlines():
        parts = line.split(maxsplit=2)
        if len(parts) == 3 and parts[0].isdigit() and parts[1] in TIERS:
            catalog[parts[0]] = (parts[1], parts[2])
    active, downloads = {}, []
    for pid in output('pgrep', '-u', str(os.getuid()), '-x', 'reaper').split():
        args = text(f'/proc/{pid}/cmdline').split('\0', 3)
        if len(args) >= 3 and args[1] == 'SteamLaunch' and re.fullmatch('AppId=[0-9]+', args[2]):
            active[args[2][6:]] = pid
    for manifest in STEAM.glob('appmanifest_*.acf'):
        fields = dict(re.findall(r'"(appid|name|BytesDownloaded|BytesToDownload|StateFlags)"\s+"([^"]*)"', text(manifest)))
        app = fields.get('appid', '')
        if not app.isdigit():
            continue
        if app in active:
            catalog.setdefault(app, ('standard', fields.get('name') or 'Steam ' + app))
        total = int(fields.get('BytesToDownload') or 0)
        if total and int(fields.get('StateFlags') or 0) & 0x100000:
            downloads.append('Steam · ' + str(int(fields.get('BytesDownloaded') or 0) * 100 // total) + '%')
    for path in (STATE / 'games').glob('*'):
        if path.name.isdigit():
            catalog.setdefault(path.name, ('standard', 'Steam ' + path.name))
    result = []
    for app in dict.fromkeys([*active, *catalog]):
        tier, title = catalog.get(app, ('standard', 'Steam ' + app))
        options = text(STATE / 'games' / app).split()
        if len(options) != 3 or options[0] not in TIERS or options[1] not in LIMITS or options[2] not in ('0', '1'):
            options = [tier, '0', '0']
        elapsed = output('ps', '-o', 'etimes=', '-p', active[app]) if app in active else ''
        result.append(dict(id=app, title=title, tier=options[0], fps=options[1], hud=options[2] == '1',
                           running=app in active, minutes=int(elapsed or 0) // 60))
    return result, downloads, list(active.values())


def renderers(roots):
    found = set()
    visited = set()
    while roots:
        pid = roots.pop()
        if pid in visited:
            continue
        visited.add(pid)
        for children in Path(f'/proc/{pid}/task').glob('*/children'):
            roots.extend(text(children).split())
        for descriptor in Path(f'/proc/{pid}/fd').glob('*'):
            try:
                device = os.readlink(descriptor)
            except OSError:
                continue
            if re.fullmatch('/dev/nvidia[0-9]+', device):
                found.add('NVIDIA')
            if device.startswith('/dev/dri/renderD'):
                vendor = text(Path('/sys/class/drm') / Path(device).name / 'device/vendor')
                if vendor in ('0x1002', '0x10de'):
                    found.add('AMD' if vendor == '0x1002' else 'NVIDIA')
    return ' + '.join(sorted(found))


def monitors():
    return json.loads(output('hyprctl', '-j', 'monitors', 'all') or '[]')


def link():
    links = []
    for line in output('nmcli', '-t', '-f', 'DEVICE,TYPE,STATE', 'device', 'status').splitlines():
        parts = line.split(':')
        if len(parts) != 3 or parts[1] not in ('wifi', 'ethernet', 'gsm', 'bt') or parts[2] != 'connected':
            continue
        device = parts[0]
        stats = Path('/sys/class/net') / device / 'statistics'
        count = sum(int(text(stats / name) or 0) for name in ('rx_bytes', 'tx_bytes'))
        info = output('nmcli', '-g', 'GENERAL.CONNECTION,GENERAL.METERED', 'device', 'show', device).splitlines()
        if len(info) != 2:
            return 0, False, False
        hotspot = info[0] == "Khaled's S24 Ultra" or info[1].startswith('yes') or parts[1] == 'gsm'
        links.append((count, hotspot, info[1].startswith('no')))
    if not links:
        return 0, False, False
    return sum(count for count, limited, _ in links if limited), any(item[1] for item in links), all(item[2] for item in links)


def status(full):
    catalog, downloads, roots = games()
    units = output('systemctl', '--user', 'list-units', '--plain', '--no-legend', '--state=active,activating',
                   'kw-backup.service', 'kw-record.service', 'kw-caffeine.service')
    backup = HOME / '.local/state/kw-notify/last-backup'
    pause = 'Metered network' if Path('/run/kw-metered-stopped').exists() else 'Waiting for a trusted network' if text('/run/kw-torrent-guard-pending') else ''
    services = output('systemctl', 'list-units', '--plain', '--no-legend', '--state=active', *(unit + '.service' for unit in MEDIA))
    running = [unit for unit in MEDIA if unit + '.service' in services]
    if 'qbittorrent-nox' in running and not pause:
        try:
            torrents = json.loads(output('curl', '--noproxy', '*', '-fsS', '--max-time', '1', 'http://127.0.0.1:8080/api/v2/torrents/info?filter=downloading') or '[]')
        except ValueError:
            torrents = []
        busy = [item for item in torrents if isinstance(item, dict) and item.get('dlspeed', 0) > 0]
        if busy:
            progress = round(sum(item.get('progress', 0) for item in busy) * 100 / len(busy))
            downloads.append(f'{len(busy)} downloading · {progress}% avg · {sum(item["dlspeed"] for item in busy) / 1048576:.1f} MiB/s')
    result = dict(games=catalog, downloads=downloads, pause=pause, media=running,
                  last=time.strftime('%b %d, %H:%M', time.localtime(backup.stat().st_mtime)) if backup.exists() else '',
                  backup='kw-backup.service' in units, recording='kw-record.service' in units,
                  caffeine=int(text(RUN / 'kw-caffeine-end') or 0) if 'kw-caffeine.service' in units else 0,
                  private=(RUN / 'kw-clipboard-private').exists(), auto=not (STATE / 'game-manual').exists(),
                  pointer=not (RUN / 'kw-pointer-off').exists(), takeover=(RUN / 'kw-pad-takeover').exists())
    if not full:
        return result
    battery = Path('/sys/class/power_supply/BAT1')
    current, voltage = text(battery / 'current_now'), text(battery / 'voltage_now')
    charge, design = text(battery / 'charge_full'), text(battery / 'charge_full_design')
    temps = {text(path / 'name'): text(path / 'temp1_input') for path in Path('/sys/class/hwmon').glob('hwmon*')
             if text(path / 'name') in ('k10temp', 'amdgpu', 'BAT1')}
    temperatures = {name: round(int(value) / 1000) for name, value in temps.items() if value.isdigit()}
    memory = dict(re.findall(r'^(MemTotal|MemAvailable):\s+(\d+)', text('/proc/meminfo'), re.M))
    gpu = next((text(path) for path in Path('/sys/bus/pci/drivers/nvidia').glob('*/power/runtime_status')), '')
    displays = [dict(name=item['name'], mode=f"{item['width']}×{item['height']} · {round(item['refreshRate'])} Hz",
                     modes=item.get('availableModes', []), hdr=item.get('colorManagementPreset', ''),
                     enabled=not item.get('disabled')) for item in monitors()]
    count, hotspot, unmetered = link()
    keyboards = json.loads(output('hyprctl', '-j', 'devices') or '{}').get('keyboards', [])
    strong = text('/sys/class/power_supply/ACAD/online') == '1' and subprocess.run([HOME / '.local/bin/kw-usbc-power', 'low']).returncode == 1
    result.update(watts=f'{abs(int(current) * int(voltage)) / 1e12:.1f} W' if current and voltage else '',
                  health=round(100 * int(charge) / int(design)) if charge and int(design or 0) else 0,
                  temps=temperatures, ram=round((int(memory['MemTotal']) - int(memory['MemAvailable'])) / 1048576, 1),
                  gpu=gpu, renderer=renderers(roots), displays=displays, strong=strong, count=count, hotspot=hotspot,
                  safeBackup=unmetered and not hotspot and not Path('/run/kw-metered-stopped').exists(),
                  layout=next((key['active_keymap'] for key in keyboards if key.get('main')), ''),
                  backlight=text('/sys/class/leds/asus::kbd_backlight/brightness'),
                  effects=output('hyprctl', 'repl', 'hl.get_config("animations.enabled")') == 'false')
    return result


def action(args):
    match args:
        case ['game', app, tier, fps, hud] if app.isdigit() and tier in TIERS and fps in LIMITS and hud in ('0', '1'):
            atomic(STATE / 'games' / app, f'{tier} {fps} {hud}')
        case ['private' | 'manual' as name, 'on' | 'off' as value]:
            path = RUN / 'kw-clipboard-private' if name == 'private' else STATE / 'game-manual'
            if value == 'on':
                atomic(path, '1')
            else:
                path.unlink(missing_ok=True)
        case ['caffeine', '0']:
            run('systemctl', '--user', 'stop', 'kw-caffeine.service')
        case ['caffeine', '15' | '30' | '60' | '120' as minutes]:
            run('systemd-run', '--user', '--quiet', '--collect', '--unit=kw-caffeine', 'systemd-inhibit', '--what=idle',
                '--who=KW', '--why=Stay awake', 'sleep', minutes + 'm')
            atomic(RUN / 'kw-caffeine-end', str(int(time.time()) + int(minutes) * 60))
        case ['backup'] if link()[1:] == (False, True) and not Path('/run/kw-metered-stopped').exists():
            run('systemctl', '--user', 'start', '--no-block', 'kw-backup.service')
        case ['record', 'start']:
            run('systemd-run', '--user', '--quiet', '--collect', '--unit=kw-record', '--property=KillMode=mixed',
                '--property=TimeoutStopSec=10', str(Path(__file__).with_name('record.py')))
        case ['record', 'stop']:
            run('systemctl', '--user', 'stop', '--no-block', 'kw-record.service')
        case ['shot', 'region' | 'window' | 'output' as mode]:
            time.sleep(.3)
            folder = HOME / 'stuff/screenshots'
            folder.mkdir(parents=True, exist_ok=True)
            os.execlp('hyprshot', 'hyprshot', '-m', mode, '-o', str(folder))
        case ['mode', name, mode] if re.fullmatch(r'[\w-]+', name):
            display = next(item for item in monitors() if item['name'] == name and not item.get('disabled'))
            if mode in ('hdr', 'srgb') and not name.startswith('eDP'):
                field = f'cm = "{mode}"'
            elif mode in display['availableModes'] and re.fullmatch(r'\d+x\d+@[\d.]+Hz', mode):
                field = f'mode = "{mode[:-2]}"'
            else:
                raise ValueError('Unavailable mode')
            run('hyprctl', 'eval', f'hl.monitor({{output = "{name}", {field}}})')
        case ['display', 'extend' | 'mirror' | 'external' | 'laptop' as arrangement]:
            run(HYPR / 'display-mode.sh', arrangement)
        case ['limit', '60' | '80' | '100' as limit]:
            run('asusctl', 'battery', 'limit', limit)
        case ['limit', 'once']:
            run('asusctl', 'battery', 'oneshot')
        case ['led', 'off' | 'low' | 'med' | 'high' as level]:
            run('asusctl', 'leds', 'set', level)
        case ['preset', 'Music' | 'Movie' | 'Game' | 'Calls' as name]:
            run('easyeffects', '-l', 'Nothing' if name == 'Calls' else f'Dolby-{name}-Balanced')
        case ['effects', 'on' | 'off' as value]:
            run(HYPR / 'gamemode.sh', value)
        case _:
            raise ValueError('Unavailable action')


if __name__ == '__main__':
    os.environ['LC_ALL'] = 'C'
    if sys.argv[1:] in (['status'], ['background']):
        print(json.dumps(status(sys.argv[1] == 'status')))
    else:
        action(sys.argv[1:])
