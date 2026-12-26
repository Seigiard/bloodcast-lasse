# Bloodcast

Use the platform’s native controls and match the [Raycast Store reference](https://manual.raycast.com/extensions). The launcher is a compact floating panel. Keep its header at 50 pt, standard rows at 40 pt and Store rows at 54 pt with the description directly below the title. Use 24 pt icons, one aligned column for install counts, and circular author portraits in a reserved trailing slot. Keep the filter quiet and the footer actions grouped with individual keycaps.

Animate the launcher and its menus in and out, and give navigation a short directional transition. Keep typing and keyboard selection immediate. Show hover on actionable items without moving keyboard selection. Use native Liquid Glass for the macOS dropdown buttons and their menus, not just the launcher background. Respect Reduce Motion and Reduce Transparency.

<!-- 2026-12-26, BLOA-1: Static launcher and borderless filters → animated panels, row hover, and native glass menus. -->

While a search is pending and has no usable results, show noninteractive skeletons matching the final rows or grid. Store placeholders reserve the icon, two text lines, download count and author portrait. Never replace real results with skeletons or show “No results” before the search finishes.

<!-- 2026-12-26, BLOA-1: Text-only loading state → placeholders matching the final result layout. -->
