// Issue list > right-click > "Hardware (Parent)": the parent/child wizard panel
// (#cf-wizard-container) opens next to the context menu. The menu has to stay
// open while the panel is in use, and menu and panel have to close together.
//
// The defect: core's `$(document).click(contextMenuClick)` hides #context-menu
// on every click that reaches document. The panel stops its own clicks, but a
// press that starts inside the panel and is released outside it (selecting
// text, a slipped select) makes the browser dispatch the click on the common
// ancestor (body), which the panel does not stop: the menu vanished and the
// panel stayed on screen alone.
//
// Every check records a problem instead of aborting, so a run against the old
// code still produces its screenshots. Synthetic data only (test/e2e/seed.rb).
import { e2e } from '../../.codex/e2e/lib.mjs';

const P = 'e2e-project';
const MENU = '#context-menu';
const PANEL = '#cf-wizard-container';
const t = await e2e(process.env.RMP_E2E_NAME || 'wizard-menu');
await t.login('admin');
const page = t.page;

async function state() {
  return {
    menu: await page.locator(MENU).isVisible(),
    panel: await page.locator(PANEL).isVisible(),
  };
}
async function expectState(step, { menu, panel }) {
  const s = await state();
  console.log(`  ${step}: menu ${s.menu ? 'open' : 'closed'}, panel ${s.panel ? 'open' : 'closed'}`);
  if (s.menu !== menu || s.panel !== panel) {
    t.problems.push(`${step}: expected menu ${menu ? 'open' : 'closed'} and panel ${panel ? 'open' : 'closed'}, ` +
                    `got menu ${s.menu ? 'open' : 'closed'} and panel ${s.panel ? 'open' : 'closed'}`);
  }
}
// Right-click the first issue and open the wizard of the n-th parent item.
async function openWizard(n = 0) {
  await t.go(`/projects/${P}/issues?set_filter=1&status_id=*&sort=id`);
  await page.locator('tr.issue').first().click({ button: 'right' });
  await page.waitForSelector(`${MENU} li.cf-parent`);
  await page.locator(`${MENU} li.cf-parent > a`).nth(n).click();
  await page.waitForSelector(`${PANEL} select`, { state: 'visible' });
}
async function box(sel) {
  return (await page.locator(sel).first().boundingBox()) || { x: 0, y: 0, width: 0, height: 0 };
}
async function release() { await page.mouse.up().catch(() => {}); }

// 1. Opening the wizard: menu and panel side by side.
await openWizard(0);
const label = (await page.locator(`${MENU} li.cf-parent > a`).first().innerText()).trim();
if (label !== 'Hardware (Parent)') t.problems.push(`first wizard item is "${label}", expected "Hardware (Parent)"`);
await expectState('panel opened', { menu: true, panel: true });
await t.shot('opened', 'Right-click on an issue, "Hardware (Parent)" clicked: the context menu and the wizard panel side by side', { full: false });

// 2. Working in the panel with the mouse and the keyboard (single selects).
const parent = page.locator(`${PANEL} select`).nth(0);
const child = page.locator(`${PANEL} select`).nth(1);
await parent.click();
await parent.selectOption({ label: 'Laptop' });
await child.click();
await child.selectOption({ label: 'L-100' });
await child.focus();
await page.keyboard.press('ArrowDown');
await page.keyboard.press('ArrowUp');
await page.keyboard.press('Tab');
await page.keyboard.press('Escape');
await page.waitForTimeout(400);
await expectState('after using both selects', { menu: true, panel: true });
await t.shot('in-use', 'Parent "Laptop" and child "L-100" chosen in the panel: the menu is still open', { full: false });

// 3. A press that starts in the panel and ends outside it (selecting the
//    label text, a slipped select). The browser dispatches the click on body.
await openWizard(0);
let pb = await box(PANEL);
await page.mouse.move(pb.x + 8, pb.y + 8);
await page.mouse.down();
await page.mouse.move(pb.x + pb.width + 120, pb.y + 8, { steps: 6 });
await release();
await expectState('press in panel, release outside', { menu: true, panel: true });
await t.shot('drag-out', 'A press that starts in the panel and is released outside it: before the fix only the panel was left on screen', { full: false });

// 4. Whatever hides the menu, the panel must go with it (never a panel alone).
await openWizard(0);
await page.evaluate(() => window.contextMenuHide());
await page.waitForTimeout(300);
await expectState('menu hidden by core', { menu: false, panel: false });

// 5. Multiple selects: same press-and-release-outside on the Region/Site pair.
await openWizard(1);
const multi = await page.locator(`${PANEL} select[multiple]`).count();
if (multi < 1) t.problems.push('the second wizard has no multiple select');
await page.locator(`${PANEL} select`).nth(0).selectOption(['North']);
await page.locator(`${PANEL} select`).nth(1).selectOption(['N-1', 'N-2']);
await expectState('multi select used', { menu: true, panel: true });
pb = await box(PANEL);
await page.mouse.move(pb.x + 8, pb.y + 8);
await page.mouse.down();
await page.mouse.move(pb.x + pb.width + 120, pb.y + 40, { steps: 6 });
await release();
await expectState('multi: press in panel, release outside', { menu: true, panel: true });
await t.shot('multi', 'Region/Site wizard (multiple selects) after the same gesture: menu and panel still open', { full: false });

// 6. A click outside both closes both.
await page.mouse.click(700, 40);
await page.waitForTimeout(300);
await expectState('click outside both', { menu: false, panel: false });
await t.shot('closed', 'A click outside both: menu and panel closed together', { full: false });

// 7. Hovering another menu item. The panel closes after a short delay, not
//    at once, so a diagonal move across the next item toward the panel works.
const center = async sel => { const b = await box(sel); return { x: b.x + b.width / 2, y: b.y + b.height / 2 }; };
const items = `${MENU} li.cf-parent`;
async function glide(to, steps = 4) { await page.mouse.move(to.x, to.y, { steps }); }

// 7a. Diagonal path: over the next item, then into the panel, well inside the delay.
await openWizard(0);
const first = page.locator(items).nth(0);
const second = page.locator(items).nth(1);
const fb = await first.boundingBox();
const sb = await second.boundingBox();
const panelNow = await box(PANEL);
await page.mouse.move(fb.x + fb.width / 2, fb.y + fb.height / 2);
await glide({ x: sb.x + sb.width / 2, y: sb.y + sb.height / 2 });
await glide({ x: panelNow.x + 30, y: panelNow.y + 30 }, 6);
await page.waitForTimeout(600);
await expectState('7a diagonal over next item into panel', { menu: true, panel: true });
await t.shot('diagonal', 'The pointer crossed the next item on its way into the panel: the panel stays open', { full: false });

// 7b. Back over the own item within the delay keeps the panel.
await openWizard(0);
await page.mouse.move(fb.x + fb.width / 2, fb.y + fb.height / 2);
await glide({ x: sb.x + sb.width / 2, y: sb.y + sb.height / 2 });
await glide({ x: fb.x + fb.width / 2, y: fb.y + fb.height / 2 });
await page.waitForTimeout(600);
await expectState('7b back over own item', { menu: true, panel: true });

// 7c. Resting on another item longer than the delay closes the panel only.
await openWizard(0);
await page.mouse.move(fb.x + fb.width / 2, fb.y + fb.height / 2);
await glide({ x: sb.x + sb.width / 2, y: sb.y + sb.height / 2 });
await page.waitForTimeout(700);
await expectState('7c rest on next item', { menu: true, panel: false });
await t.shot('rest-on-item', 'Resting on another item longer than the delay: the panel closed, the menu stays', { full: false });

// 7d. Resting on a plain item (Edit) closes it too.
await openWizard(0);
await page.locator(`${MENU} li:not(.cf-parent) > a`).first().hover();
await page.waitForTimeout(700);
await expectState('7d rest on Edit', { menu: true, panel: false });

// 7e. A core submenu stays usable: it is not hidden by a lingering panel.
await openWizard(0);
const folderLink = page.locator(`${MENU} li.folder:not(.cf-parent) > a.submenu`).first();
const folderName = (await folderLink.innerText()).trim();
await folderLink.hover();
await page.waitForTimeout(80);
const sub = page.locator(`${MENU} li.folder:not(.cf-parent):hover > ul`).first();
const subVisible = await sub.isVisible();
const sbox = await sub.boundingBox();
let covered = true;
if (sbox) {
  covered = await page.evaluate(({ x, y }) => {
    const el = document.elementFromPoint(x, y);
    return !!(el && el.closest('#cf-wizard-container'));
  }, { x: sbox.x + sbox.width / 2, y: sbox.y + Math.min(15, sbox.height / 2) });
}
console.log(`  7e core submenu "${folderName}": visible ${subVisible}, covered by panel ${covered}`);
if (!subVisible) t.problems.push(`7e core submenu "${folderName}" not visible`);
if (covered) t.problems.push(`7e core submenu "${folderName}" is covered by the panel`);
await expectState('7e after hovering core submenu', { menu: true, panel: false });
await t.shot('core-submenu', `Hovering the core "${folderName}" item: its submenu opens and is not covered by the panel`, { full: false });

// 8. Save closes both (the page reloads) and the values are stored.
await openWizard(0);
await page.locator(`${PANEL} select`).nth(0).selectOption({ label: 'Phone' });
await page.locator(`${PANEL} select`).nth(1).selectOption({ label: 'P-20' });
const issueId = (await page.locator('tr.issue').first().getAttribute('id')).replace('issue-', '');
await Promise.all([
  page.waitForNavigation({ waitUntil: 'load' }).catch(() => {}),
  page.locator(`${PANEL} button[type=submit]`).click(),
]);
await t.settle();
t.check('save');
await expectState('after save', { menu: false, panel: false });
await t.shot('saved', 'After Save the page reloads: menu and panel are gone', { full: false });
await t.go(`/issues/${issueId}`);
const text = await page.locator('div.issue.details').innerText();
for (const v of ['Phone', 'P-20']) {
  if (!text.includes(v)) t.problems.push(`saved value "${v}" not shown on issue #${issueId}`);
}

await t.done();
