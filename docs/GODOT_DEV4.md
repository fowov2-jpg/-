# Native Dev 4 — Visual polish
Base: verified Dev 3 e57ef17faec567ba8261301958d2b235a29a27c7. The existing 20-region catalog, house coordinates, authored tiles, road graph, fleet, portraits, save schema and first-shift simulation are unchanged.
- Native cartographic palette attenuates the original busy photographic textures as zoom decreases. Full-detail zoom restores much of the original color. No substituted city or fake parking geometry.
- Actual vehicle sprites become collision-aware 56×44 dispatch symbols at overview zoom; a leader preserves the true anchor. At close zoom, sprites are rendered at their world position with shadows and heading. Smooth curves are presentation-only and preserve route endpoints and engine travel duration.
- Remaining travel/return path and repair progress are driven by real simulation state. The interface removes redundant frames and uses consistent colors, icons and typography.
- Compact clock/budget header, floating playback/zoom controls, single crew dock, collapsible incident overlay; original 3-button menu and preparation tabs.
- Tests: first-shift parity, save/replay, road-graph geometry, rounded-route continuity, separated markers, actual map-symbol selection, screenshots at 3 screen sizes; target map share >=77% in collapsed mode.
- Still limited to first shift and six active staff. A full new city, complete campaign, inspection stage, employee work sprites, all portraits, specialized equipment animation, and v9 save import are not part of this increment.
