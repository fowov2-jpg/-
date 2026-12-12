# Native Dev 3 — Dispatch Rebuild
Branch base: 217d07948ca2fab137e6ac1256d1d1a4475ce059 (Dev 2).
Research decisions: retain Godot 4.5.1 Compatibility, original v9 geography, asset atlases, route and progression contracts. 20 areas × 17 districts with 999 addresses per area; do not reinterpret addresses as mission count. Separate screens, simulation, world and HUD. No telephone dialogues.
First commit: move independent screen scenes and UI helpers out of monolithic main.gd; preserve native save schema 1 and first shift behavior. The original WebView branch remains untouched. Full campaign, remaining staff art and old-save import are not implemented by this refactor.
