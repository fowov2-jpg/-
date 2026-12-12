#!/usr/bin/env bash
# Actual native Godot APK and touch-navigation check, restricted to an emulator.
set -euo pipefail

native_apk=build/Upravdom-Godot-Test.apk
if [ "$#" -gt 0 ]; then native_apk=$1; fi
native_package=ru.uyut.upravdom.godotpreview
native_evidence=test-results/native-android
mkdir -p "$native_evidence"

collect_failure() {
  native_exit_code=$?
  trap - EXIT
  if [ "$native_exit_code" -ne 0 ]; then
    adb logcat -d -v threadtime > "$native_evidence/failure-logcat.txt" 2>&1 || true
    adb shell dumpsys window windows > "$native_evidence/failure-windows.txt" 2>&1 || true
    adb shell dumpsys activity activities > "$native_evidence/failure-activities.txt" 2>&1 || true
    adb exec-out screencap -p > "$native_evidence/failure.png" 2>/dev/null || true
  fi
  exit "$native_exit_code"
}
trap collect_failure EXIT

test -s "$native_apk"
sha256sum "$native_apk" > "$native_evidence/APK-SHA256.txt"
adb wait-for-device
# This script starts a new test game. Do not run that sequence on a user's phone.
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
# AOSP's first-use immersive tutorial must not intercept the game's test taps.
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell getprop ro.build.version.sdk > "$native_evidence/android-api.txt"
adb shell getprop ro.product.cpu.abi > "$native_evidence/android-abi.txt"
adb shell wm size > "$native_evidence/display-size.txt"
adb shell wm density > "$native_evidence/display-density.txt"
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb install -r "$native_apk" | tee "$native_evidence/install.txt"
grep -q '^Success' "$native_evidence/install.txt"
adb shell dumpsys package "$native_package" > "$native_evidence/package.txt"

native_component=$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$native_package" | tr -d '\r' | tail -n 1)
case "$native_component" in
  "$native_package/"*) ;;
  *) printf 'No launcher activity resolved: %s\n' "$native_component" >&2; exit 1 ;;
esac

python3 - "$native_package" "$native_component" "$native_evidence" "$native_apk" <<'PY'
import json
import math
import re
import struct
import subprocess
import sys
import time
import zipfile
from pathlib import Path

package, component, evidence, apk_path = sys.argv[1:]
root = Path(evidence)
app_pid = None
display_size = None
snapshots = []
taps = []
observed_screens = []
with zipfile.ZipFile(apk_path) as apk:
    catalog = json.loads(apk.read('assets/data/first_shift.json'))
call_title = catalog['plan'][0]['title']

def adb(*args, fail_ok=False, binary=False):
    result = subprocess.run(['adb', *args], stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, timeout=30)
    if result.returncode and not fail_ok:
        raise RuntimeError(f'adb {args!r}: {result.stderr.decode(errors="replace")} {result.stdout.decode(errors="replace")}')
    return result.stdout if binary else result.stdout.decode(errors='replace').strip()

def alive():
    current = adb('shell', 'pidof', package, fail_ok=True)
    if not current or current != app_pid:
        raise AssertionError(f'Native process stopped or restarted: expected {app_pid}, got {current!r}')

def app_log():
    alive()
    text = adb('logcat', '-d', f'--pid={app_pid}', '-v', 'threadtime')
    root.joinpath('latest-app-logcat.txt').write_text(text+'\n')
    if re.search(r'SCRIPT ERROR|Parse Error|ERROR:|FATAL EXCEPTION|Fatal signal|ANR in', text):
        raise AssertionError('Native application error observed; see latest-app-logcat.txt')
    return text

def wait_ui(expected):
    deadline = time.monotonic()+45
    while time.monotonic() < deadline:
        text = app_log()
        for line in reversed(text.splitlines()):
            if 'UPRAVDOM_UI=' not in line:
                continue
            try:
                ui = json.loads(line.split('UPRAVDOM_UI=', 1)[1])
            except json.JSONDecodeError:
                continue
            if ui.get('screen') == expected and isinstance(ui.get('buttons'), list):
                assert f'UPRAVDOM_SCREEN={expected}' in text, f'Missing screen marker for {expected}'
                snapshots.append(ui)
                observed_screens.append(expected)
                root.joinpath('ui-snapshots.json').write_text(json.dumps(snapshots, ensure_ascii=False, indent=2)+'\n')
                print(f'NATIVE ANDROID UI: observed {expected}, {len(ui["buttons"])} actual button bounds', flush=True)
                return ui
        time.sleep(1)
    raise AssertionError(f'No complete UPRAVDOM_UI snapshot for {expected} within 45 seconds')

def capture(name, ui=None):
    global display_size
    # Allow rendered frames after the layout/sheet transition.
    time.sleep(2)
    text = app_log()
    root.joinpath(name+'-logcat.txt').write_text(text+'\n')
    windows = adb('shell', 'dumpsys', 'window', 'windows')
    root.joinpath(name+'-windows.txt').write_text(windows+'\n')
    focus = '\n'.join(line for line in windows.splitlines()
                      if 'mCurrentFocus' in line or 'mFocusedApp' in line)
    assert package in focus, f'Native app is not in the foreground: {focus}'
    data = adb('exec-out', 'screencap', '-p', binary=True)
    assert data[:8] == b'\x89PNG\r\n\x1a\n', 'Screenshot is not a PNG'
    width, height = struct.unpack('>II', data[16:24])
    assert width >= 240 and height > width, f'Unexpected portrait display {width}x{height}'
    assert len(data) > 4000, 'Screenshot is unexpectedly empty'
    display_size = (width, height)
    root.joinpath(name+'.png').write_bytes(data)
    if ui is not None:
        root.joinpath(name+'-ui.json').write_text(json.dumps(ui, ensure_ascii=False, indent=2)+'\n')
    print(f'NATIVE ANDROID SCREENSHOT: {name}, {width}x{height}, {len(data)} bytes', flush=True)
    return data

def tap(ui, text=None, prefix=None, next_screen=None):
    assert (text is None) != (prefix is None)
    def matches(button):
        if button.get('disabled', False) or not button.get('visible', True):
            return False
        label = ' '.join(str(button.get('text', '')).split())
        return label.casefold() == text.casefold() if text is not None else label.startswith(prefix)
    candidates = [button for button in ui['buttons'] if matches(button)]
    assert len(candidates) == 1, f'Expected one live button {text or prefix!r}; got {candidates}'
    button = candidates[0]
    x, y, w, h = [float(button[key]) for key in ('x', 'y', 'w', 'h')]
    assert all(math.isfinite(value) for value in (x, y, w, h)) and w > 0 and h > 0
    px, py = round(x+w/2), round(y+h/2)
    assert display_size and 0 <= px < display_size[0] and 0 <= py < display_size[1], f'Tap outside physical display: {button}'
    if next_screen:
        adb('logcat', '-c')
    taps.append({'screen': ui['screen'], 'button': button, 'physical_tap': [px, py], 'expected_screen': next_screen})
    root.joinpath('taps.json').write_text(json.dumps(taps, ensure_ascii=False, indent=2)+'\n')
    print(f'NATIVE ANDROID TAP: {button["text"]!r} at observed center {px},{py}', flush=True)
    adb('shell', 'input', 'tap', str(px), str(py))
    return wait_ui(next_screen) if next_screen else None

def launch(name):
    global app_pid
    adb('logcat', '-c')
    launch_log = adb('shell', 'am', 'start', '-W', '-n', component)
    root.joinpath(name+'-launch.txt').write_text(launch_log+'\n')
    assert 'Status: ok' in launch_log, launch_log
    app_pid = adb('shell', 'pidof', package, fail_ok=True)
    assert app_pid, 'Native process did not start'
    ui = wait_ui('menu')
    capture(name, ui)
    return ui

adb('shell', 'am', 'force-stop', package)
menu = launch('01-menu')
district = tap(menu, text='Новая игра', next_screen='district')
capture('02-district', district)
prep = tap(district, text='Подготовить смену', next_screen='prep')
capture('03-preparation', prep)
dispatch = tap(prep, text='Начать смену', next_screen='dispatch')
dispatch_image = capture('04-dispatch', dispatch)
tap(dispatch, prefix=call_title)
incident_image = capture('05-incident')
assert incident_image != dispatch_image, 'Incident tap did not change the rendered screen'
root.joinpath('pre-restart-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')

# begin() has saved the active shift. Force-stop discards the in-memory game.
adb('shell', 'am', 'force-stop', package)
for _ in range(5):
    if not adb('shell', 'pidof', package, fail_ok=True):
        break
    time.sleep(1)
assert not adb('shell', 'pidof', package, fail_ok=True), 'Force-stop did not stop the native process'
menu = launch('06-relaunched-menu')
restored = tap(menu, text='Продолжить', next_screen='dispatch')
restored_image = capture('07-restored-dispatch', restored)
tap(restored, prefix=call_title)
restored_incident = capture('08-restored-incident')
assert restored_incident != restored_image, 'Restored incident card did not open'
root.joinpath('post-restore-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')

result = {
    'platform': 'Android emulator',
    'api': root.joinpath('android-api.txt').read_text().strip(),
    'abi': root.joinpath('android-abi.txt').read_text().strip(),
    'package': package,
    'apk_sha256': root.joinpath('APK-SHA256.txt').read_text().split()[0],
    'checks': ['install exact exported APK', 'menu startup', 'stable process',
               'no app crash or GDScript error observed', 'foreground portrait PNGs',
               'real taps using live physical button bounds',
               'menu > district > preparation > dispatch navigation', 'incident panel tap',
               'force-stop', 'Continue restores the saved active shift', 'restored incident panel tap'],
    'observed_screens': observed_screens,
    'tap_count': len(taps),
    'passed': True,
    'limitations': ['No physical Android device was tested.',
                    'Navigation taps were tested; pinch/pan and a complete played shift were not automated.',
                    'Android restoration covers the saved start of a shift; simulation tests cover en-route/inspection/repair saves.']
}
root.joinpath('result.json').write_text(json.dumps(result, ensure_ascii=False, indent=2)+'\n')
print('NATIVE ANDROID SMOKE PASSED: actual APK, five screens, real navigation taps, force-stop and saved-shift continuation.', flush=True)
PY
