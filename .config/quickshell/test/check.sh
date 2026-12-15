#!/usr/bin/env bash
# check.sh: the shell's regression pass. Starts the hidden copy (nest.sh), drives
# it with a virtual pointer and keyboard, and reads the result back from the
# copy's IPC state, the compositor's layer list, pixels and the log.
# Run it after any change to the shell; it prints one line per check and exits
# non-zero if any failed. About a minute.
#   check.sh          run everything, then shut the copy down
#   check.sh --keep   leave the copy up afterwards (source $NEST/env.sh to poke at it)
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
NEST=${NEST:-${XDG_RUNTIME_DIR:-/tmp}/kw-shell-test}
export NEST
pass=0 fail=0
ok()   { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad()  { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
is()   { [ "$2" = "$3" ] && ok "$1" || bad "$1 (got '$2', wanted '$3')"; }  # is <name> <got> <want>

"$HERE/nest.sh" up >/dev/null || { echo "could not start the test copy (nest.sh says why above)"; exit 1; }
[ "${1:-}" = --keep ] || trap '"$HERE/nest.sh" down' EXIT
# shellcheck disable=SC1091
. "$NEST/env.sh"
have_keys=1; command -v wtype >/dev/null || have_keys=0

st()     { q state | cut -d' ' -f"${1:-1-}"; }   # st 1 = popup, st 1-2 = popup + view
popup()  { q state | sed 's/ toasts=.*//'; }
field()  { q state | tr ' ' '\n' | sed -n "s/^$1=//p"; }
layer()  { hyprctl layers | grep -c "namespace: $1,"; }
px()     { grim -g "$1,$2 1x1" -t ppm - | tail -c 3 | od -An -tu1 | awk '{print $1}'; }  # red channel at x,y
settle() { sleep "${1:-0.5}"; }
# Nothing but the tests may move the copy's pointer: if it is not where the
# last virtual move left it, real input is reaching the copy and the run stops.
at=""
click()  { vptr "$NW" "$NH" "$@"; at="$1, $2"; }
alone()  {
  [ -z "$at" ] || [ "$(hyprctl cursorpos)" = "$at" ] && return
  echo "  STOP  the copy's pointer moved by itself ($(hyprctl cursorpos), left at $at): real input is leaking in"; exit 2
}
# The pointer's own pixels at x,y: the screen with the cursor minus the screen without.
cursor() { python3 - "$1" "$2" <<'P'
import subprocess, sys
from PIL import Image, ImageChops
x, y = int(sys.argv[1]), int(sys.argv[2])
box = f"{x-8},{y-8} 48x48"
def shot(*extra):
    subprocess.run(["grim", *extra, "-g", box, "/tmp/kw-cursor.png"], check=True)
    return Image.open("/tmp/kw-cursor.png").convert("L")
d = ImageChops.difference(shot("-c"), shot()).point(lambda v: 255 if v > 24 else 0)
b = d.getbbox()
print("none" if not b else f"{b[2]-b[0]}x{b[3]-b[1]}")
P
}

echo "load"
[ "$(popup)" = closed ] && ok "the copy is up and closed" || bad "the copy did not start closed"
is "bar is mapped" "$(layer kw-bar)" 1
grep -q "ERROR" "$NEST/qs.log" && bad "errors while loading: $(grep -m1 ERROR "$NEST/qs.log" | cut -c1-120)" || ok "no load errors"

echo "hover"
click 400 500; settle 0.4
is "clock chip is black at rest" "$(px 702 15)" 0
click 702 26; settle 0.5
[ "$(px 702 15)" -gt 6 ] && ok "clock chip tints on hover" || bad "clock chip did not tint on hover"
click 400 500; settle 0.5
is "clock chip is black again after leaving" "$(px 702 15)" 0

alone
echo "cursor"
click 400 500; settle 0.3; arrow=$(cursor 400 500)
[ "$arrow" != none ] && ok "pointer is visible over the desktop ($arrow)" || bad "no pointer captured over the desktop"
for spot in "clock 702 26" "status 1355 26"; do
  set -- $spot; click "$2" "$3"; settle 0.4; got=$(cursor "$2" "$3")
  [ "$got" != none ] && [ "$got" != "$arrow" ] && ok "hand cursor on the $1 ($got)" || bad "no hand cursor on the $1 (got $got, arrow is $arrow)"
done

alone
echo "menus"
click 400 500
click 1355 26 click; settle 0.6
is "status pill opens Quick settings" "$(popup)" qs
is "menu surface is mapped" "$(layer kw-menu)" 1
click 1080 135; settle 0.4; got=$(cursor 1080 135)
[ "$got" != none ] && [ "$got" != "$arrow" ] && ok "hand cursor on a toggle ($got)" || bad "no hand cursor on a toggle (got $got)"
click 1100 372; settle 0.4; got=$(cursor 1100 372)
[ "$got" != none ] && [ "$got" != "$arrow" ] && ok "hand cursor on the volume bar ($got)" || bad "no hand cursor on the volume bar (got $got)"
click 1162 135 click; settle 0.6
is "Wi-Fi arrow opens its menu" "$(popup)" "qs wifi"
click 1352 135 click; settle 0.6
is "another toggle's arrow switches menus while dimmed" "$(popup)" "qs bt"
click 1080 135 click; settle 0.5
is "a click on a dimmed tile only folds the menu" "$(popup)" qs
click 702 26 click; settle 0.6
is "clock switches to the date menu" "$(popup)" dm
click 200 600 click; settle 0.5
is "a click outside closes" "$(popup)" closed
is "menu surface unmapped" "$(layer kw-menu)" 0
click 702 26 click; settle 0.6; click 300 26 click; settle 0.5
is "a click on the bar closes" "$(popup)" closed
click 400 500; settle 0.4
is "clock chip is black after its menu closed" "$(px 702 15)" 0

alone
echo "workspaces"
is "the visible workspace has a pill" "$(field ws)" "1:0*"
hyprctl eval 'hl.exec_cmd("zenity --info --text=check")' >/dev/null   # never a terminal
for _ in $(seq 16); do [ "$(field ws)" = "1:1*" ] && break; sleep 0.5; done
is "a window puts its icon on the pill" "$(field ws)" "1:1*"
hyprctl dispatch 'hl.dsp.focus({ workspace = 3 })' >/dev/null; settle 0.5
is "an empty workspace gets a pill while it is visible" "$(field ws)" "1:1,3:0*"
click 30 26 click; settle 0.5
is "a click on a pill switches to it, and the empty one goes" "$(field ws)" "1:1*"
hyprctl dispatch 'hl.dsp.window.close()' >/dev/null; settle 0.8
is "closing the window empties the pill" "$(field ws)" "1:0*"

alone
echo "keyboard"
if [ "$have_keys" = 1 ]; then
  q toggle qs >/dev/null; settle 0.6
  key Down; settle 0.2; key Return; settle 0.5
  is "Down then Enter presses the first control (power)" "$(popup)" "qs power"
  key Escape; settle 0.4
  is "Escape folds the open menu" "$(popup)" qs
  key Escape; settle 0.4
  is "Escape again closes" "$(popup)" closed
  q view vpn >/dev/null; settle 0.7
  wtype -d 20 123456; key Return; settle 0.4
  [ "$(popup)" = "qs vpn" ] && ok "VPN code submits and the menu stays while it connects" || bad "VPN menu closed on submit"
  settle 1.4; wtype -d 20 111111; key Return; settle 1.8
  is "an accepted VPN code folds the menu" "$(popup)" qs
  q close >/dev/null; settle 0.3
else
  echo "  skip  no wtype"
fi

alone
echo "launcher"
if [ "$have_keys" = 1 ]; then
  rm -f "$NEST/launched"
  q toggle run; settle 0.6
  is "the launcher opens" "$(st 1)" "run"
  is "with nothing typed it lists every app" "$([ "$(field run | cut -d/ -f2)" -gt 20 ] && echo many)" "many"
  wtype "zz probe"; settle 0.4
  is "typing narrows the list to the match" "$(field run)" "kw-check-probe/1"
  click 702 300; settle 0.2
  key Down; key Up; settle 0.2
  is "a pointer lying still does not move the pick" "$(st 1)" "run"
  key Return; settle 1
  is "Enter closes the launcher" "$(st 1)" "closed"
  is "and the app really started" "$([ -e "$NEST/launched" ] && echo yes || echo no)" "yes"
  q toggle run; settle 0.5
  is "it opens empty the next time" "$([ "$(field run | cut -d/ -f2)" -gt 20 ] && echo many)" "many"
  wtype "qqzzxx"; settle 0.3
  is "no match shows an empty list" "$(field run)" "-/0"
  key Escape; settle 0.4
  is "Escape closes it" "$(st 1)" "closed"
  click 400 500
else
  echo "  skip  launcher (wtype is not installed)"
fi

alone
echo "password prompt"
if [ "$have_keys" = 1 ]; then
  q toggle qs; settle 0.4
  q auth; settle 0.7
  is "a request maps the prompt" "$(layer kw-auth)" 1
  is "and closes an open menu" "$(st 1)" "closed"
  click 200 600 click; settle 0.3
  is "a click outside does not throw it away" "$(layer kw-auth)$(field auth)" "1-"
  wtype "wrong"; key Return; settle 0.5
  is "a refused password keeps it open" "$(layer kw-auth)$(field auth)" "1refused"
  wtype "right"; key Return; settle 0.6
  is "the field was emptied, so the next try goes through" "$(field auth)" "accepted"
  is "and the prompt goes" "$(layer kw-auth)" 0
  q auth; settle 0.6
  key Escape; settle 0.6
  is "Escape cancels the request" "$(layer kw-auth)$(field auth)" "0cancelled"
  click 400 500
else
  echo "  skip  password prompt (wtype is not installed)"
fi

alone
echo "notifications"
click 400 500
nsend "Check one" "a normal notification"; settle 0.6
is "a notification shows a banner" "$(field toasts)" 1
is "banner surface is mapped" "$(layer kw-toasts)" 1
is "and lands in the list" "$(field list)" 1
nsend -h string:x-dunst-stack-tag:check "Tagged" "first"; nsend -h string:x-dunst-stack-tag:check "Tagged" "second"; settle 0.6
is "a stack tag replaces its banner" "$(field toasts)" 2
is "tagged ones stay out of the list" "$(field list)" 1
click 702 80; settle 0.3; click 702 80 click; settle 0.5
is "a click on a banner clears that notification" "$(field list)" 0
click 400 500
nsend -t 1200 "Short" "gone soon"; settle 2.6
[ "$(field toasts)" -le 1 ] && ok "a timed banner expires" || bad "the timed banner is still up"
q dnd on >/dev/null; nsend "Quiet" "paused"; settle 0.5
t=$(field toasts); nsend -u critical "Critical" "shows anyway"; settle 0.5
[ "$(field toasts)" -gt "$t" ] && ok "paused: only a critical one shows a banner" || bad "paused: the critical banner did not show"
q dnd off >/dev/null
q toggle dm >/dev/null; settle 0.6
t=$(field toasts); nsend "While open" "goes to the list"; settle 0.5
[ "$(field toasts)" -le "$t" ] && ok "no banner while the date menu is open" || bad "a banner showed over the open date menu"
q close >/dev/null; settle 0.4

alone
echo "log"
if grep -qE "TypeError|ReferenceError|WARN scene|ERROR" "$NEST/qs.log"; then
  bad "the log has warnings: $(grep -m1 -E 'TypeError|ReferenceError|WARN scene|ERROR' "$NEST/qs.log" | sed 's/\x1b\[[0-9;]*m//g' | cut -c1-140)"
else ok "no QML warnings or errors"; fi

echo
echo "$pass passed, $fail failed"
[ "$fail" = 0 ]
