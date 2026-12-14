#!/usr/bin/env bash
# Bar clock as {"time","date"} JSON, printed on the minute instead of polled.
# Sleeps are capped at 10 s: sleep runs on the monotonic clock, which stops in
# suspend, so after a resume the clock catches up within 10 s.
set -u

last=""
while :; do
  printf -v now '{"time":"%(%I:%M)T","date":"%(%a %-d %b)T"}' -1 -1
  if [ "$now" != "$last" ]; then
    printf '%s\n' "$now"
    last=$now
  fi
  t=${EPOCHREALTIME/[.,]/}
  left=$(( 60000000 - t % 60000000 ))
  [ "$left" -gt 10000000 ] && left=10000000
  sleep "$(( left / 1000000 )).$(printf '%06d' $(( left % 1000000 )))"
done
