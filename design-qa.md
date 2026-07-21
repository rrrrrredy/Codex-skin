# Design QA

Review date: 2026-07-21

## Comparison input

- Source: user-provided QQ 2007 three-column reference, 1450 × 1087.
- Windows render: `docs/screenshots/codex-2006-formal-windows.png`, 1448 × 1085.
- macOS render: `docs/screenshots/codex-2006-formal-macos.png`, 1448 × 1085.
- The source and both renders were inspected together at original resolution after the final geometry change.

## Findings

- P0: none.
- P1: none. The earlier screenshot that contained synthetic window/navigation controls is no longer product evidence. The formal renderer creates no interactive controls, and both current renders come from the native-surface invariance harness.
- P2: none after revision. Conversation density was increased with passive, realistic Codex content; macOS now reserves the leading titlebar area for native traffic lights; controls use real text rather than invented symbol icons.
- P3: the formal synthetic host cannot reproduce proprietary QQ icons or the exact live Codex DOM. This is intentional: original assets are used, system window buttons remain native, and actual Codex controls remain the only interaction layer.

## Visible contract checked

- Blue gradient title and status bars, fine blue borders, light-blue panel rhythm, compact Tahoma/CJK typography, right-side mascot/friend cards, and bottom `Song Luo` identity match the supplied direction.
- Native navigation, toolbar, messages, code, approvals, environment/model selectors, Composer, and overlays retain visible focus and clickable bounds.
- At narrow width the decorative right rail yields to the native task surface; at macOS width the title avoids the host traffic-light zone.
- No cropped image, broken padding, unintended overlap, fake window button, fake navigation control, or hidden primary action was found in the final renders.

final result: passed
