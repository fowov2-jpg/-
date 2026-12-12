# Native Dev6 — crew preparation and city readability

Continues the verified native Dev5 commit
`b39f1f6df7c44d48d96769d8012f93048479594c` on its own feature branch.
The legacy WebView project and its save files remain separate from the native
first-shift build.

## Design and implementation scope

Preparation brings the selected original vehicle, its two employees and its
readiness into one compact composition. The three tabs and all three crews
remain available on narrow portrait displays. Employee removal and assignment
are real preparation operations, with the simulation checking membership and
specialization before a shift or dispatch can start.

The existing six employees have exactly two people per specialty. This is
management of that starting roster, not an implemented hiring market or a claim
that the whole campaign has been ported. A person must first be released from a
crew before assignment; no silent transfer or duplicate membership is allowed.
Two matching employees per crew follows the original `reconfigureCrew` rule;
vehicle model `capacity` is cargo capacity and is not used as a seat count.

The original supplied `upravdom-staff-assets.png` sheet is used directly as
`godot/assets/staff-portraits.png`. Its first six 220×260 portraits match the six
faces in the previous 64×76 atlas. The complete original file is retained and
`AtlasTexture` selects the corresponding portrait at render time. No new faces
or repainting are introduced. Source SHA-256:
`965feb24b6f3cdbdd8623e83022fee96caeb3bc1bb03da90d735e89555467bf0`.

City work retains the authored quarters, exact house points, source road axes,
parking positions, routes and economy. Road markings and address identification
are presentation of those existing data. Repeated apartment blocks are present
in the original layout; swapping in different district artwork would move the
visible buildings away from their real entrances. This iteration does not claim
to replace the city geography.

## Compatibility and boundaries

- Native save schema remains 1. Existing complete six-person saves keep their
  memberships; an incomplete preparation roster can be saved and restored.
- The package remains `ru.uyut.upravdom.godotpreview`; version code is 10006 and
  version name is `1.0-native-dev.6`.
- This is still the native first shift: three planned incidents, three vehicles,
  six employees. Hiring, purchases, full campaign progression and legacy v4–v9
  save import are outside this iteration.
- Debug signing is ephemeral in the isolated CI runner. Private keys are never
  committed or packaged. Installation over another test APK signed with a
  different key is not an in-place upgrade; do not erase the prior app's data.

## Verification plan

The workflow runs the existing smoke, full-shift parity, inspection, motion and
parking checks together with real crew-assignment invariants. GUI tests exercise
the assignment controls and collect actual rendered scenes at 344×740, 360×800
and 412×892. The Android job installs the exact exported APK and exercises real
taps, process restart and continuation. Debug-only UI snapshots contain the
actual clipped physical button rectangles and a revision counter, so a test
cannot mistake an old layout or an offscreen scroll row for a tappable control.
Full debug layouts are written atomically to the application's private test file;
only a small ready marker goes through Android's length-limited native log.
The harness reads that file with `run-as` on the explicitly guarded emulator.
An additional rendered view covers a real river bridge; coincident bridge records
at tile seams are deduplicated for drawing without modifying source geography.

These are configured checks, not a claim of successful execution. The release
report must name the exact passing commit, APK digest, observed screenshots and
any remaining limitations. Physical Android hardware is not part of CI.
