# wizard-menu

Run 2026-12-15T13:28:41.331Z against http://127.0.0.1:3000.

| screenshot | user | URL | shows |
|---|---|---|---|
| ![](wizard-menu-opened.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Right-click on an issue, "Hardware (Parent)" clicked: the context menu and the wizard panel side by side |
| ![](wizard-menu-in-use.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Parent "Laptop" and child "L-100" chosen in the panel: the menu is still open |
| ![](wizard-menu-drag-out.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | A press that starts in the panel and is released outside it: before the fix only the panel was left on screen |
| ![](wizard-menu-multi.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Region/Site wizard (multiple selects) after the same gesture: menu and panel still open |
| ![](wizard-menu-closed.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | A click outside both: menu and panel closed together |
| ![](wizard-menu-saved.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | After Save the page reloads: menu and panel are gone |

## Problems

- press in panel, release outside: expected menu open and panel open, got menu closed and panel open
- menu hidden by core: expected menu closed and panel closed, got menu closed and panel open
- multi: press in panel, release outside: expected menu open and panel open, got menu closed and panel open
