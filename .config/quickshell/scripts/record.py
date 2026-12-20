#!/usr/bin/env python3
import os
import signal
import subprocess
import time
from pathlib import Path

import dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
service = 'org.freedesktop.portal.Desktop'
portal = dbus.Interface(bus.get_object(service, '/org/freedesktop/portal/desktop'), 'org.freedesktop.portal.ScreenCast')


def request(method, *args, **options):
    loop = GLib.MainLoop()
    result = {}

    def response(code, values):
        result['code'] = code
        result.update(values)
        loop.quit()

    token = 'kw' + str(time.monotonic_ns())
    sender = bus.get_unique_name()[1:].replace('.', '_')
    path = f'/org/freedesktop/portal/desktop/request/{sender}/{token}'
    match = bus.add_signal_receiver(response, 'Response', 'org.freedesktop.portal.Request', service, path)
    method(*args, dbus.Dictionary(dict(options, handle_token=token), signature='sv'))
    loop.run()
    match.remove()
    if result.pop('code'):
        raise SystemExit(0)
    return result


def main():
    lock = Path(os.environ['XDG_RUNTIME_DIR']) / 'kw-locked'
    if lock.exists():
        return
    session = request(portal.CreateSession, session_handle_token='kw' + str(os.getpid())).get('session_handle')
    if not session:
        return
    handle = dbus.ObjectPath(session)
    request(portal.SelectSources, handle, types=dbus.UInt32(3), multiple=False, cursor_mode=dbus.UInt32(2))
    streams = request(portal.Start, handle, '').get('streams')
    if not streams or lock.exists():
        return
    descriptor = portal.OpenPipeWireRemote(handle, dbus.Dictionary(signature='sv')).take()
    folder = Path.home() / 'stuff/screenshots'
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / time.strftime('Recording-%Y%m%d-%H%M%S.webm')
    command = ['gst-launch-1.0', '-q', '-e', 'pipewiresrc', f'fd={descriptor}', f'path={streams[0][0]}',
               '!', 'queue', '!', 'videoconvert', '!', 'videorate', '!', 'video/x-raw,framerate=30/1',
               '!', 'vp8enc', 'deadline=1', 'cpu-used=8', 'threads=6', 'target-bitrate=8000000',
               '!', 'webmmux', '!', 'filesink', f'location={target}']
    with subprocess.Popen(command, pass_fds=(descriptor,)) as encoder:
        signal.signal(signal.SIGTERM, lambda *_: encoder.send_signal(signal.SIGINT))
        while encoder.poll() is None:
            if lock.exists():
                encoder.send_signal(signal.SIGINT)
                break
            time.sleep(.25)
        if encoder.wait(timeout=10) != 0:
            raise RuntimeError('Recording failed')
    subprocess.run(['notify-send', '-a', 'KW Capture', 'Recording saved', target.name])


if __name__ == '__main__':
    try:
        main()
    except Exception:
        subprocess.run(['notify-send', '-a', 'KW Capture', 'Could not record', 'Check the screen sharing portal and GStreamer.'])
        raise
