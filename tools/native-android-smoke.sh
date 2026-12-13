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
    adb shell dumpsys window > "$native_evidence/failure-windows.txt" 2>&1 || true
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
# Keep emulator startup diagnostics before launch() clears the log buffers.
adb logcat -d -v threadtime > "$native_evidence/boot-system-logcat.txt"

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
    system_text = adb('logcat', '-d', '-v', 'threadtime')
    root.joinpath('latest-system-logcat.txt').write_text(system_text+'\n')
    if re.search(r'\bANR in [A-Za-z0-9._]+', system_text):
        raise AssertionError('ANR during the game session; see latest-system-logcat.txt')
    return text

def wait_ui(expected, after_revision=0):
    deadline = time.monotonic()+45
    while time.monotonic() < deadline:
        text = app_log()
        for line in reversed(text.splitlines()):
            if 'UPRAVDOM_UI=' not in line:
                continue
            try:
                ready = json.loads(line.split('UPRAVDOM_UI=', 1)[1])
            except json.JSONDecodeError:
                continue
            if ready.get('screen') != expected or ready.get('revision', 0) <= after_revision:
                continue
            snapshot_path = Path(ready['snapshot_path'])
            assert snapshot_path.is_absolute() and '..' not in snapshot_path.parts
            assert package in snapshot_path.parts and snapshot_path.name == 'native-ui-snapshot.json'
            ui = json.loads(adb('exec-out', 'run-as', package, 'cat', str(snapshot_path)))
            # A later rebuild may have published its atomic file between our
            # logcat read and this read. Wait for that file's own ready marker.
            if ui.get('revision') != ready['revision'] or ui.get('screen') != ready['screen']:
                continue
            if (ui.get('screen') == expected and isinstance(ui.get('buttons'), list)
                    and ui.get('revision', 0) > after_revision):
                assert f'UPRAVDOM_SCREEN={expected}' in text, f'Missing screen marker for {expected}'
                snapshots.append(ui)
                observed_screens.append(expected)
                root.joinpath('ui-snapshots.json').write_text(json.dumps(snapshots, ensure_ascii=False, indent=2)+'\n')
                print(f'NATIVE ANDROID UI: observed {expected}, {len(ui["buttons"])} actual button bounds', flush=True)
                return ui
        time.sleep(1)
    raise AssertionError(f'No complete UPRAVDOM_UI snapshot for {expected} within 45 seconds')

def canonical_component(value):
    # Android dumps the same Activity as package/.Class or package/package.Class.
    assert re.fullmatch(r'[A-Za-z0-9._]+/[A-Za-z0-9._]+', value), f'Invalid component: {value!r}'
    owner, activity = value.split('/', 1)
    return owner+'/'+(owner+activity if activity.startswith('.') else activity)

def require_foreground(activities, expected_component=component):
    # API 35 omits focus details from `dumpsys window windows`. Activity's display
    # state contains both the resumed activity and the actual focused window.
    # mFocusedApp alone still points at our app behind an ANR/system dialog.
    focus_lines = [line.strip() for line in activities.splitlines() if 'mCurrentFocus=' in line]
    focused = re.findall(r'^\s*mCurrentFocus=Window\{[^\s{}]+\s+u\d+\s+([^\s{}]+)\}',
                         activities, flags=re.MULTILINE)
    resumed = re.findall(r'^\s*(?:topResumedActivity=|ResumedActivity:\s*)ActivityRecord\{[^\s{}]+\s+u\d+\s+([^\s{}]+)',
                         activities, flags=re.MULTILINE)
    expected_component = canonical_component(expected_component)
    focused = [canonical_component(value) for value in focused]
    resumed = [canonical_component(value) for value in resumed]
    assert focused == [expected_component], f'Expected {expected_component} to own input focus: {focus_lines}'
    assert resumed and set(resumed) == {expected_component}, f'Expected {expected_component} resumed, got {resumed}'

def prepare_emulator():
    # Recovery is allowed once, for a confirmed boot-time launcher3 ANR only,
    # before the game process is started. Never dismiss a game-session dialog.
    assert adb('shell', 'getprop', 'ro.kernel.qemu') == '1', 'Emulator required'
    assert not adb('shell', 'pidof', package, fail_ok=True), 'Game must be stopped before preflight'
    resolved = adb('shell', 'cmd', 'package', 'resolve-activity', '--brief',
                   '-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.HOME').splitlines()
    assert resolved and re.fullmatch(r'[A-Za-z0-9._]+/[A-Za-z0-9._]+', resolved[-1]), resolved
    home_component = canonical_component(resolved[-1])
    home_package = home_component.split('/', 1)[0]
    state = {'home_component': home_component, 'launcher_anr_restarts': 0, 'passed': False}
    root.joinpath('preflight.json').write_text(json.dumps(state, indent=2)+'\n')
    started_home = False
    stable = 0
    previous_pid = None
    deadline = time.monotonic()+45
    while time.monotonic() < deadline:
        activities = adb('shell', 'dumpsys', 'activity', 'activities')
        windows = adb('shell', 'dumpsys', 'window')
        root.joinpath('preflight-activities.txt').write_text(activities+'\n')
        root.joinpath('preflight-windows.txt').write_text(windows+'\n')
        confirmed_launcher_anr = re.search(
            r'^\s*mCurrentFocus=Window\{[^\s{}]+\s+u\d+\s+Application Not Responding: com\.android\.launcher3\}',
            activities, flags=re.MULTILINE)
        if confirmed_launcher_anr:
            assert home_package == 'com.android.launcher3', 'ANR is not from the resolved Home package'
            assert state['launcher_anr_restarts'] == 0, 'Launcher ANR repeated after one preflight restart'
            root.joinpath('preflight-launcher-anr-activities.txt').write_text(activities+'\n')
            root.joinpath('preflight-launcher-anr-windows.txt').write_text(windows+'\n')
            root.joinpath('preflight-launcher-anr-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')
            root.joinpath('preflight-launcher-anr.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
            print('NATIVE ANDROID PREFLIGHT: confirmed boot-time launcher3 ANR; saved evidence, restarting launcher once.', flush=True)
            adb('shell', 'am', 'force-stop', 'com.android.launcher3')
            state['launcher_anr_restarts'] = 1
            root.joinpath('preflight.json').write_text(json.dumps(state, indent=2)+'\n')
            started_home = False
            stable = 0
        elif any('Application Not Responding:' in line for line in activities.splitlines() if 'mCurrentFocus=' in line):
            raise AssertionError('Non-launcher ANR in emulator preflight; refusing recovery')
        if not started_home:
            launch_log = adb('shell', 'am', 'start', '-W', '-n', home_component)
            root.joinpath('preflight-home-launch.txt').write_text(launch_log+'\n')
            assert 'Status: ok' in launch_log, launch_log
            started_home = True
            time.sleep(1)
            continue
        try:
            require_foreground(activities, home_component)
        except AssertionError:
            stable = 0
        else:
            home_pid = adb('shell', 'pidof', home_package, fail_ok=True)
            stable = stable+1 if home_pid and home_pid == previous_pid else 1 if home_pid else 0
            previous_pid = home_pid
            if stable >= 3:
                state['passed'] = True
                state['stable_home_samples'] = stable
                root.joinpath('preflight.json').write_text(json.dumps(state, indent=2)+'\n')
                root.joinpath('preflight-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')
                root.joinpath('00-emulator-home.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
                print('NATIVE ANDROID PREFLIGHT: stable Home focus and process, no blocking overlay.', flush=True)
                return
        time.sleep(1)
    raise AssertionError('Emulator Home did not become stable within 45 seconds; see preflight evidence')

def capture(name, ui=None):
    global display_size
    # Allow rendered frames after the layout/sheet transition.
    time.sleep(2)
    text = app_log()
    root.joinpath(name+'-logcat.txt').write_text(text+'\n')
    windows = adb('shell', 'dumpsys', 'window')
    root.joinpath(name+'-windows.txt').write_text(windows+'\n')
    activities = adb('shell', 'dumpsys', 'activity', 'activities')
    root.joinpath(name+'-activities.txt').write_text(activities+'\n')
    require_foreground(activities)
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

def tap(ui, text=None, prefix=None, action=None, next_screen=None):
    assert sum(value is not None for value in (text, prefix, action)) == 1
    def matches(button):
        if button.get('disabled', False) or not button.get('visible', True):
            return False
        if action is not None:
            return button.get('action') == action
        label = ' '.join(str(button.get('text', '')).split())
        return label.casefold() == text.casefold() if text is not None else label.startswith(prefix)
    candidates = [button for button in ui['buttons'] if matches(button)]
    assert len(candidates) == 1, f'Expected one live button {text or prefix or action!r}; got {candidates}'
    button = candidates[0]
    x, y, w, h = [float(button[key]) for key in ('x', 'y', 'w', 'h')]
    assert all(math.isfinite(value) for value in (x, y, w, h)) and w > 0 and h > 0
    px, py = round(x+w/2), round(y+h/2)
    assert display_size and 0 <= px < display_size[0] and 0 <= py < display_size[1], f'Tap outside physical display: {button}'
    taps.append({'screen': ui['screen'], 'button': button, 'physical_tap': [px, py], 'expected_screen': next_screen})
    root.joinpath('taps.json').write_text(json.dumps(taps, ensure_ascii=False, indent=2)+'\n')
    print(f'NATIVE ANDROID TAP: {button["text"]!r} at observed center {px},{py}', flush=True)
    adb('shell', 'input', 'tap', str(px), str(py))
    return wait_ui(next_screen, ui['revision']) if next_screen else None

def force_stop():
    adb('shell', 'am', 'force-stop', package)
    for _ in range(5):
        if not adb('shell', 'pidof', package, fail_ok=True):
            break
        time.sleep(1)
    assert not adb('shell', 'pidof', package, fail_ok=True), 'Force-stop did not stop the native process'

def read_saved_roster(name, ui):
    # Read only this debug application's own native save on the guarded emulator.
    # This validates persisted bytes, not a test-only setter or in-memory echo.
    save_path = Path(ui['save_path'])
    assert save_path.is_absolute() and '..' not in save_path.parts
    assert package in save_path.parts and save_path.name == 'native-first-shift.json', save_path
    raw = adb('exec-out', 'run-as', package, 'cat', str(save_path))
    saved = json.loads(raw)
    assert saved['schema'] == 2 and saved['phase'] == 'prep'
    members = [member for crew in saved['crews'] for member in crew['members']]
    assert len(members) == len(set(members)), 'Saved employee belongs to two crews'
    root.joinpath(name+'-save.json').write_text(json.dumps(saved, ensure_ascii=False, indent=2)+'\n')
    return saved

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
prepare_emulator()
menu = launch('01-menu')
district = tap(menu, text='НОВАЯ ИГРА', next_screen='district')
capture('02-district', district)
prep = tap(district, text='ПЕРЕЙТИ К ПОДГОТОВКЕ', next_screen='prep')
capture('03-preparation', prep)
editor = tap(prep, action='prep_edit_crew_0', next_screen='prep')
capture('03a-crew-editor', editor)
incomplete = tap(editor, action='prep_remove_employee_0', next_screen='prep')
capture('03b-crew-incomplete', incomplete)
saved = read_saved_roster('03b-crew-incomplete', incomplete)
assert saved['crews'][0]['members'] == [1], 'Removal did not persist the incomplete first crew'
blocked = tap(incomplete, action='prep_close_editor', next_screen='prep')
capture('03bb-preparation-blocked', blocked)
assert not any(button['text'] == 'НАЧАТЬ СМЕНУ' for button in blocked['buttons']), 'Incomplete roster still exposes an enabled start button'
root.joinpath('prep-pre-restart-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')
force_stop()
prep_menu = launch('03c-prep-relaunched-menu')
restored_prep = tap(prep_menu, text='ПРОДОЛЖИТЬ', next_screen='prep')
capture('03d-restored-preparation', restored_prep)
saved = read_saved_roster('03d-restored-preparation', restored_prep)
assert saved['crews'][0]['members'] == [1], 'Continue changed the saved incomplete roster'
assert not any(button['text'] == 'НАЧАТЬ СМЕНУ' for button in restored_prep['buttons']), 'Restored incomplete crew can start the shift'
editor = tap(restored_prep, action='prep_edit_crew_0', next_screen='prep')
assigned = tap(editor, action='prep_assign_employee_0_crew_0', next_screen='prep')
capture('03e-crew-assigned', assigned)
saved = read_saved_roster('03e-crew-assigned', assigned)
assert sorted(saved['crews'][0]['members']) == [0, 1], 'Reassignment did not persist the complete crew'
if any(button.get('action') == 'prep_close_editor' for button in assigned['buttons']):
    prep = tap(assigned, action='prep_close_editor', next_screen='prep')
else:
    prep = assigned
dispatch = tap(prep, text='НАЧАТЬ СМЕНУ', next_screen='dispatch')
dispatch_image = capture('04-dispatch', dispatch)
ticket = tap(dispatch, prefix=call_title, next_screen='dispatch')
incident_image = capture('05-incident', ticket)
assert incident_image != dispatch_image, 'Incident tap did not change the rendered screen'
root.joinpath('pre-restart-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')

# begin() has saved the active shift. Force-stop discards the in-memory game.
force_stop()
menu = launch('06-relaunched-menu')
restored = tap(menu, text='ПРОДОЛЖИТЬ', next_screen='dispatch')
restored_image = capture('07-restored-dispatch', restored)
ticket = tap(restored, prefix=call_title, next_screen='dispatch')
restored_incident = capture('08-restored-incident', ticket)
assert restored_incident != restored_image, 'Restored incident card did not open'
trip = tap(ticket, action='send_crew', next_screen='dispatch')
assert not any(b['action']=='send_crew' for b in trip['buttons'])
capture('09-en-route', trip)
root.joinpath('post-restore-system-logcat.txt').write_text(adb('logcat', '-d', '-v', 'threadtime')+'\n')

result = {
    'platform': 'Android emulator',
    'api': root.joinpath('android-api.txt').read_text().strip(),
    'abi': root.joinpath('android-abi.txt').read_text().strip(),
    'package': package,
    'emulator_preflight': json.loads(root.joinpath('preflight.json').read_text()),
    'apk_sha256': root.joinpath('APK-SHA256.txt').read_text().split()[0],
    'checks': ['install exact exported APK', 'menu startup', 'stable process',
               'no app crash or GDScript error observed', 'foreground portrait PNGs',
               'real taps using live physical button bounds',
               'employee removal and reassignment through real preparation controls',
               'incomplete crew blocks shift start',
               'saved incomplete roster survives force-stop and Continue',
               'menu > district > preparation > dispatch navigation', 'incident panel tap',
               'force-stop', 'Continue restores the saved active shift', 'restored incident panel tap'],
    'observed_screens': observed_screens,
    'tap_count': len(taps),
    'passed': True,
    'limitations': ['No physical Android device was tested.',
                    'Navigation taps were tested; pinch/pan and a complete played shift were not automated.',
                    'Android restoration covers preparation and the saved start of a shift; simulation tests cover en-route/inspection/repair saves.']
}
root.joinpath('result.json').write_text(json.dumps(result, ensure_ascii=False, indent=2)+'\n')
print('NATIVE ANDROID SMOKE PASSED: actual APK, crew assignment taps, persisted preparation roster and saved-shift continuation.', flush=True)
PY
