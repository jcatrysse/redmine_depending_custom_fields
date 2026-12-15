# wizard-menu

Run 2026-12-15T14:51:42.250Z against http://127.0.0.1:3000.

| screenshot | user | URL | shows |
|---|---|---|---|
| ![](wizard-menu-opened.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Right-click on an issue, "Hardware (Parent)" clicked: the context menu and the wizard panel side by side |
| ![](wizard-menu-in-use.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Parent "Laptop" and child "L-100" chosen in the panel: the menu is still open |
| ![](wizard-menu-drag-out.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | A press that starts in the panel and is released outside it: before the fix only the panel was left on screen |
| ![](wizard-menu-multi.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Region/Site wizard (multiple selects) after the same gesture: menu and panel still open |
| ![](wizard-menu-closed.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | A click outside both: menu and panel closed together |
| ![](wizard-menu-diagonal.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | The pointer crossed the next item on its way into the panel: the panel stays open |
| ![](wizard-menu-rest-on-item.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Resting on another item longer than the delay: the panel closed, the menu stays |
| ![](wizard-menu-core-submenu.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | Hovering the core "Status" item: its submenu opens and is not covered by the panel |
| ![](wizard-menu-saved.png) | admin | `/projects/e2e-project/issues?set_filter=1&status_id=*&sort=id` | After Save the page reloads: menu and panel are gone |

## Problems

- 7a diagonal over next item into panel: expected menu open and panel open, got menu open and panel closed
- 7b back over own item: expected menu open and panel open, got menu open and panel closed
