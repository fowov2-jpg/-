# Native Dev5 — dispatch readability and a complete on-site phase

Continues native Dev4 commit `9d90d3384bc243868f2b2b1650203d9a342bd7d6`.
The original city layouts, authored district textures, house coordinates, fleet,
roster and road paths remain the source of truth. No city or vehicle replacement.

## Player-facing changes

- Preparation focuses on one crew at a time, with its complete original vehicle,
  larger employee portraits, fuel/condition and the actual service stock. All
  three crews remain accessible in the selector; long content scrolls.
- Readiness checks materials and fuel for the existing shift plan, employee
  specializations/fatigue and the actual vehicle condition. Procurement and
  maintenance still execute the original simulation operations and prices.
- The 360×800 logical baseline improves text size on common portrait phones.
- Dispatch camera fitting uses current crews and the active route, instead of
  pulling back to include every unrelated contracted house. Original geography
  and route coordinates do not change. Authored city textures use mipmaps to
  reduce distant texture shimmer; close views retain their original detail.
- The incident panel separates address, service/material requirement, eligible
  crew and ETA, deadline, and the current phase. Assignment still calls the same
  engine validation. Choosing a busy crew now keeps it selectable for inspection.
- `travel → inspection → repair → returning` is a real simulation sequence.
  Inspection takes 1–3 minutes **inside** the prior on-site work duration. Total
  completion times, damage accumulation and original first-shift economy remain
  unchanged. Materials are reserved exactly once on arrival.
- At close zoom, actual on-site crews use the existing Blender workers/props
  atlas. Worker movement is presentation tied to the simulation phase; this is
  not a new pedestrian-navigation or building-interior simulation.
- Close-up review found vehicle bodies intersecting while passing the original
  curbside parking row. Road vehicles now keep a consistent, road-appropriate
  scale in every state and use a smooth local passing line inside that street.
  The original parking centers, source routes, ETA and fuel remain unchanged;
  the displayed route and vehicle pose share the same presentation curve.
- At close zoom, crew labels avoid complete rotated bodies, selection rings,
  other labels and visible controls. Displaced labels remain linked to the
  correct vehicle and can be tapped to select it.
- Completed jobs show their actual net payment and trust change. The report
  separates contract revenue, job payments, damage, expenses and the earned bonus.
- FPS settings are applied and persisted; the 20-area list uses original catalog
  names and is honest about currently locked territories.

## Saves and installation identity

The native schema remains 1. Old native `repair` saves resume without replaying
inspection or consuming materials again. Older result records without receipt
fields continue to load. Unknown historic amounts are not invented.

The package remains `ru.uyut.upravdom.godotpreview`, version code 10005. Launcher
label is «Управдом», using the project's existing favicon. The desktop user-data
name is retained to preserve the previous `user://` location.

Debug signing material is generated only inside the isolated CI runner and is
not committed or included in source/download artifacts. The APK signature is
verified. Because previous builds used ephemeral signing keys, an in-place
update over a differently signed native APK is not possible. Do not silently
uninstall or clear the previous app; its saved progress must be retained.
Production signing credentials are not read or modified.

## Verification

The native workflow imports with pinned official Godot 4.5.1 and runs:

- smoke/parity: all three repairs, specialization, stocks, fuel, vehicle wear,
  trust, points and the original 480-minute financial outcome;
- inspection: phase timing, saving/replaying inspection, old repair/result
  compatibility, one material reservation and exact receipt fields;
- motion: road geometry presentation and non-overlapping vehicle markers;
- parking: actual outbound/return paths, full rotated vehicle bodies, clearance
  from the other original parking bays and the existing road boundaries;
- actual GUI events through the viewport: all primary navigation, wrong-crew
  rejection, two-tap dispatch and selecting a busy crew;
- real rendered screenshots for 344×740, 360×800 and 412×892, including scrolling,
  all preparation vehicles, inspection, worksite, return and financial report;
- Android export, APK signature, package/version, no INTERNET
  permission and byte-exact inclusion of required JSON resources;
- Android 35 emulator installation and navigation using observed debug control
  rectangles, screenshots and restart/continue checks of the exported APK.

The Android real-tap run exposed a control being removed while Godot was still
dispatching its touch/mouse input (`can_process: !is_inside_tree()`). Button
callbacks and the save-and-exit confirmation now use `CONNECT_DEFERRED`, so
screen and panel rebuilds happen after that dispatch completes. The Android
navigation sequence is the platform regression check; the desktop GUI sequence
also checks navigation behavior.
Related upstream report: [Godot #105603](https://github.com/godotengine/godot/issues/105603).

Each delivered build must be judged from its actual run logs and screenshots.
A listed CI step is not a claim it passed. Physical Android testing is not
performed by these automation jobs. Native rendering is Godot, not WebView.

## Remaining scope

This build remains the native first shift with three planned incidents, three
starting vehicles and six assigned employees. The original larger catalog is
present, but full campaign progression, hiring/reassignment, fleet purchases,
legacy JavaScript v4–v9 save import and interior work are not implemented in the
native slice. No fake buttons were added for these missing systems. The existing
legacy WebView game and its saves are not modified by the native UI changes.
