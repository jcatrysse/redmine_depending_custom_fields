# Wizard panel and context menu: before and after

Scenario `test/e2e/wizard_menu.mjs`, Redmine 7.0-stable, synthetic data only
(`test/e2e/seed.rb`: Hardware (Parent) / Model, Region (Parent) / Site).

* Before (code of 24898cd): `before/wizard-menu*.png`, `before/wizard-menu.md`
  (lists the three failed checks).
* After (this branch): `wizard-menu*.png`, `wizard-menu.md` (no problems).

| screenshot | shows |
|---|---|
| `wizard-menu-opened.png` | Right-click on an issue, "Hardware (Parent)" clicked: menu and panel side by side. Same before and after. |
| `wizard-menu-in-use.png` | Parent and child chosen in the panel: the menu is still open. Same before and after. |
| `wizard-menu-drag-out.png` | A press that starts in the panel and is released outside it. **Before: only the panel is left, the menu and the row selection are gone. After: menu, panel and selection stay.** |
| `wizard-menu-multi.png` | The same with the multiple-select pair Region/Site. Before: panel alone. After: both open. |
| `wizard-menu-closed.png` | A click outside both: both closed together. |
| `wizard-menu-saved.png` | After Save the page reloads: both gone, the values are stored on the issue. |

Redmine 5.1 behaves the same as 7.0, before and after (same script, port 3051).

## Hover delay (build R)

* `wizard-menu-diagonal.png`: pointer crossed the next item on its way into the panel, panel stays open. Before (`before/wizard-menu-hover-delay.md`): panel closed, checks 7a and 7b failed.
* `wizard-menu-rest-on-item.png`: resting on another item longer than 300 ms closes the panel only.
* `wizard-menu-core-submenu.png`: hovering the core Status item closes the panel at once and its submenu is usable.
