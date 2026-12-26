# Bloodcast

Use the platform’s native controls and match the [Raycast Store reference](https://manual.raycast.com/extensions). The launcher is a compact floating panel. Keep its header at 50 pt, standard rows at 40 pt and Store rows at 54 pt with the description directly below the title. Use 24 pt icons, one aligned column for install counts, and circular author portraits in a reserved trailing slot. Keep the filter quiet. The footer has no bar: 36 pt Liquid Glass capsules float 8 pt from the panel edges, the page on the left and the actions on the right, and rows fade out as they scroll beneath them. Labels are 13 pt medium with the main action in full ink and “Actions” at 55%, keycaps are 18 pt outlines, and there is no divider. On the home page the left capsule is a round menu button.

Animate the launcher and its menus in and out, and give navigation a short directional transition. Keep typing and keyboard selection immediate. Show hover on actionable items without moving keyboard selection. Use native Liquid Glass for the macOS dropdown buttons and their menus, not just the launcher background. Respect Reduce Motion and Reduce Transparency.

<!-- 2026-12-26, BLOA-1: Static launcher and borderless filters → animated panels, row hover, and native glass menus. -->

While a search is pending and has no usable results, show noninteractive skeletons matching the final rows or grid. Store placeholders reserve the icon, two text lines, download count and author portrait. Never replace real results with skeletons or show “No results” before the search finishes.

<!-- 2026-12-26, BLOA-1: Text-only loading state → placeholders matching the final result layout. -->
<!-- 2026-12-26, BLOA-1: 28 pt vibrancy strips with a divider, clipping the last row → floating glass capsules like Raycast and Tinycast. -->

Match the current glass version of Raycast, and Tinycast where Raycast has no public reference, screen by screen. An answer is a card, never a plain row: 107 pt tall, 16 pt from the panel edges, 10 pt corners. The question sits on the left and the answer on the right in 26 pt medium, each with a 13 pt note at 55% below, and a thin arrow between them. Its heading is “Calculator”. Everything else to try goes under “Use “…” with…” and is marked “Fallback”. The home header shows a quiet “Ask AI” with a Tab keycap instead of a filter.

<!-- 2026-12-26, BLOA-1: Calculator answers as list rows → Raycast’s two-sided answer card. -->
