// Context-menu wizard: opens the wizard of a li.cf-parent entry in
// #cf-wizard-container (created on the first open), initialises it with the
// runtime at once and posts the form to its own action, same origin only. Any
// save error is shown localized in the wizard, which stays open. A field that
// still holds the value it opened with is not posted. Texts come from
// <meta name="dcf-i18n">. the menu holds the entry only; a click shows a
// loading text at once and fetches the body from the entry's data-wizard-url
// (same origin only, GET, no-store), parses it inertly (DOMParser), imports its
// one form.cf-wizard-form without scripts or event handler attributes, and
// initialises it. A failed load shows one generic message. Each open fetches
// again; a closed or replaced wizard drops a late answer. Escape and the Cancel
// button close it and give the focus back to the entry. The body keeps the JSON
// mapping scripts its fields name (data-dcf-map-ref, the script's
// data-dcf-map-id); every other script is removed. The entry prefetches its
// body when the pointer rests on it or its link has the focus for
// PREFETCH_DELAY ms (nothing on a pass-over): one request per entry li, held
// only in that entry's state and checked against the entry's URL when used. A
// click while it runs waits for it, a click after it opens with it; the body is
// used once (a later open fetches again). A failed prefetch shows nothing and
// the click asks again. A rebuilt menu (the li removed) or core hiding it (a
// click outside an a.submenu, core contextMenuClick) drops it. A body that
// finished more than PREFETCH_MAX_AGE ms ago is not used (the click fetches
// again). A new prefetch aborts a running one of an entry that neither the
// pointer nor the focus holds and no open wizard waits for.
(function () {
  'use strict';
  var FALLBACK = {
    saveFailed: 'The change could not be saved.',
    wizardLoading: 'Loading...',
    wizardLoadFailed: 'The wizard could not be loaded. Click the entry again to try again.'
  };
  var ENTRY_SEL = 'li.cf-parent';
  var FORM_SEL = 'form.cf-wizard-form';
  var STOPPED = ['mousedown', 'mouseup', 'click', 'contextmenu'];
  var JSON_TYPE = 'application/json';
  var NONE = '__none__';
  var PREFETCH_DELAY = 150;
  var PREFETCH_MAX_AGE = 30000;
  var CLOSE_DELAY = 300; // ms the pointer may stray from the entry before the wizard closes
  // li.cf-parent => {url, status: 'timer'|'loading'|'done'|'failed'|'used',
  //  timer, abort, promise, hover, focus, at (Date.now() when done)};
  //  dropped with the li or the menu.
  var prefetches = new Map();
  // {container, item, menu, outside, onKey, onMenuHover, hoverTimer,
  //  cancelClose, trackPress, swallowClick, resetPress, watch, stopProp,
  //  form, opened (select => its values once initialised), onSubmit, onCancel,
  //  cancel, abort}
  var current = null;

  // The text of key in the meta tag (a flat object of own strings), else the
  // English fallback (en.yml).
  function text(key) {
    var meta = document.querySelector('meta[name="dcf-i18n"]');
    var data = null;
    try {
      data = meta ? JSON.parse(meta.getAttribute('content') || '') : null;
    } catch (e) {
      data = null;
    }
    var own = data && typeof data === 'object' && !Array.isArray(data) &&
      Object.prototype.hasOwnProperty.call(data, key);
    return own && typeof data[key] === 'string' ? data[key] : FALLBACK[key];
  }

  function saveFailedText() {
    return text('saveFailed');
  }

  function ensureContainer() {
    let c = document.getElementById('cf-wizard-container');
    if (!c) {
      c = document.createElement('div');
      c.id = 'cf-wizard-container';
      c.className = 'context-menu cf-wizard';
      c.style.display = 'none';
      document.body.appendChild(c);
    }
    return c;
  }

  function setupMenu(menu) {
    if (!menu || menu.dataset.dcfInit) return;
    adjustWidth(menu);
    menu.addEventListener('click', e => {
      const a = e.target.closest('li.cf-parent > a.submenu');
      if (!a) return;
      const li = a.closest(ENTRY_SEL);
      if (!li) return;
      e.preventDefault(); e.stopPropagation();
      openWizard(menu, li);
    });
    // Mouseover/mouseout and focusin/focusout bubble (mouseenter and focus do
    // not); only crossings of the entry's own border count.
    menu.addEventListener('mouseover', e => pointerAt(menu, e, 'hover', true));
    menu.addEventListener('mouseout', e => pointerAt(menu, e, 'hover', false));
    menu.addEventListener('focusin', e => pointerAt(menu, e, 'focus', true));
    menu.addEventListener('focusout', e => pointerAt(menu, e, 'focus', false));
    menu.dataset.dcfInit = '1';
  }

  // ---- Prefetch ------------------------------------------------------------

  function entryOf(target) {
    return target && typeof target.closest === 'function' ? target.closest(ENTRY_SEL) : null;
  }

  // The pointer (hover) or the focus (focus) enters or leaves an entry:
  // entering starts the delay once per entry, leaving with neither left
  // cancels a delay that has not fired. A request that runs goes on.
  function pointerAt(menu, e, kind, on) {
    const item = entryOf(e.target);
    if (!item || !menu.contains(item)) return;
    const other = e.relatedTarget;
    if (other && typeof other.nodeType === 'number' && item.contains(other)) return;
    let p = prefetches.get(item);
    if (on) {
      if (kind === 'focus' && !e.target.closest('a.submenu')) return;
      if (!p) {
        p = { url: null, status: 'timer', timer: null, abort: null, promise: null, hover: false, focus: false, at: 0 };
        p.timer = window.setTimeout(() => startPrefetch(menu, item, p), PREFETCH_DELAY);
        prefetches.set(item, p);
      }
      p[kind] = true;
      return;
    }
    if (!p) return;
    p[kind] = false;
    if (p.status === 'timer' && !p.hover && !p.focus) dropPrefetch(item);
  }

  function hidden(menu) {
    return !menu.isConnected || menu.style.display === 'none';
  }

  function startPrefetch(menu, item, p) {
    p.timer = null;
    if (prefetches.get(item) !== p || p.status !== 'timer') return;
    const url = item.isConnected && !hidden(menu) ? wizardUrl(item) : null;
    if (!url) {
      dropPrefetch(item);
      return;
    }
    abortLeft(item);
    const controller = typeof window.AbortController === 'function' ? new window.AbortController() : null;
    p.url = url;
    p.status = 'loading';
    p.abort = controller;
    p.promise = loadForm(url, controller);
    p.promise.then(() => {
      if (p.status !== 'loading') return;
      p.status = 'done';
      p.at = Date.now();
    }, () => {
      p.status = 'failed';
      p.promise = null;
    });
  }

  // At most one running prefetch for entries the user has left: a running
  // prefetch of another entry that neither the pointer nor the focus holds
  // and that no open wizard waits for is aborted; its entry prefetches no
  // more in this menu (a click fetches with its own request).
  function abortLeft(item) {
    prefetches.forEach((q, other) => {
      if (other === item || q.status !== 'loading' || q.hover || q.focus) return;
      if (current && current.item === other) return;
      if (q.abort) q.abort.abort();
      q.status = 'used';
      q.promise = null;
    });
  }

  // Clears the timer and aborts the request of an entry's prefetch.
  function dropPrefetch(item) {
    const p = prefetches.get(item);
    if (!p) return;
    prefetches.delete(item);
    if (p.timer !== null) window.clearTimeout(p.timer);
    if (p.abort && p.status === 'loading') p.abort.abort();
    p.status = 'used';
    p.promise = null;
  }

  function dropAll(keep) {
    Array.from(prefetches.keys()).forEach(item => {
      if (!keep || !keep(item)) dropPrefetch(item);
    });
  }

  // The prefetched form promise for an open of +item+ at +url+, or null.
  // Every open ends the entry's prefetching (no later prefetch); a body of
  // another URL, or one that finished more than PREFETCH_MAX_AGE ms ago, is
  // dropped.
  function adoptPrefetch(item, url) {
    const p = prefetches.get(item);
    if (!p) {
      prefetches.set(item, { url: url, status: 'used', timer: null, abort: null, promise: null, hover: false, focus: false, at: 0 });
      return null;
    }
    if (p.timer !== null) {
      window.clearTimeout(p.timer);
      p.timer = null;
    }
    const fresh = p.status === 'loading' || (p.status === 'done' && Math.abs(Date.now() - p.at) <= PREFETCH_MAX_AGE);
    if (fresh && p.url === url && p.promise) return p.promise;
    if (p.status === 'loading' && p.abort) p.abort.abort();
    p.status = 'used';
    p.promise = null;
    return null;
  }

  // A shown body is used once: a later open fetches again (fresh token).
  function consumed(item) {
    const p = prefetches.get(item);
    if (!p) return;
    p.status = 'used';
    p.promise = null;
  }

  function adjustWidth(menu) {
    menu.classList.add('cf-has-wizard');
    menu.style.width = 'auto';
    menu.style.maxWidth = 'none';
  }

  // A status or alert line of the container (text only, no markup).
  function message(container, role, className, value) {
    const p = document.createElement('p');
    p.className = className;
    p.setAttribute('role', role);
    p.textContent = value;
    container.textContent = '';
    container.appendChild(p);
  }

  function openWizard(menu, item) {
    closeWizard(false);
    const container = ensureContainer();
    message(container, 'status', 'cf-wizard-loading', text('wizardLoading'));
    container.setAttribute('aria-busy', 'true');
    positionContainer(container, menu, item);
    container.style.display = 'block';

    const state = { container, item, menu, form: null, opened: new Map(), onSubmit: null, onCancel: null, cancel: null, abort: null };
    // Leaving the entry for another menu element closes the wizard after a
    // short delay, so a diagonal move across the next entry on the way to it
    // does not. Entering the wizard or coming back over the entry cancels the
    // timer. A core submenu (li.folder that is not one of ours) closes it at
    // once: its ul opens exactly where the wizard sits, which would hide it.
    state.hoverTimer = null;
    state.cancelClose = () => {
      window.clearTimeout(state.hoverTimer);
      state.hoverTimer = null;
    };
    state.onMenuHover = e => {
      if (item.contains(e.target)) {
        state.cancelClose();
        return;
      }
      const folder = e.target.closest('li.folder');
      if (folder && !folder.matches(ENTRY_SEL)) {
        closeWizard(false);
        return;
      }
      if (state.hoverTimer === null) state.hoverTimer = window.setTimeout(() => closeWizard(false), CLOSE_DELAY);
    };
    menu.addEventListener('mouseover', state.onMenuHover);
    container.addEventListener('mouseenter', state.cancelClose);
    // A press that starts in the wizard and is released outside it (selecting
    // text, a slipped select) is dispatched as a click on body, past the
    // wizard: core would hide the menu. Caught in the capture phase. The click
    // follows mouseup in the same task; when none comes, the flag is dropped.
    let pressed = false;
    state.trackPress = e => { pressed = container.contains(e.target); };
    state.swallowClick = e => {
      const inside = pressed;
      pressed = false;
      if (inside && !container.contains(e.target)) e.stopPropagation();
    };
    state.resetPress = () => window.setTimeout(() => { pressed = false; }, 0);
    document.addEventListener('mousedown', state.trackPress, true);
    document.addEventListener('mouseup', state.resetPress, true);
    document.addEventListener('click', state.swallowClick, true);
    // Whatever hides the menu, the wizard goes with it.
    state.watch = null;
    if (typeof window.MutationObserver === 'function') {
      state.watch = new window.MutationObserver(closeWithMenu);
      state.watch.observe(menu, { attributes: true, attributeFilter: ['style'] });
    }
    state.outside = e => {
      if (!container.contains(e.target)) closeWizard(false);
    };
    document.addEventListener('mousedown', state.outside);
    state.onKey = e => {
      if (e.key !== 'Escape' && e.key !== 'Esc') return;
      e.preventDefault();
      closeWizard(true);
    };
    document.addEventListener('keydown', state.onKey);
    state.stopProp = e => e.stopPropagation();
    STOPPED.forEach(ev => container.addEventListener(ev, state.stopProp));
    current = state;

    const url = wizardUrl(item);
    if (!url) {
      failed(state);
      return;
    }
    // Its own request, which a close aborts.
    const own = () => {
      const controller = typeof window.AbortController === 'function' ? new window.AbortController() : null;
      state.abort = controller;
      return loadForm(url, controller);
    };
    // The entry's prefetch (shared, never aborted by a close); when it fails
    // the click asks again with its own request.
    const prefetched = adoptPrefetch(item, url);
    const request = prefetched ? prefetched.catch(() => {
      if (current !== state || !item.isConnected) return null;
      return own();
    }) : own();
    request.then(form => {
      if (current !== state || form === null) return;
      if (!item.isConnected) {
        closeWizard(false);
        return;
      }
      show(state, form);
      consumed(item);
    }).catch(() => {
      if (current === state) failed(state);
    });
  }

  // The GET of a wizard body, parsed: resolves to the one form of the body
  // (parseForm), rejects on any failure (rejection, abort, a status that is not
  // ok, a followed redirect, another type, no single form).
  function loadForm(url, controller) {
    const init = {
      method: 'GET',
      credentials: 'same-origin',
      cache: 'no-store',
      headers: { 'X-Requested-With': 'XMLHttpRequest', 'Accept': 'text/html' }
    };
    if (controller) init.signal = controller.signal;
    let request;
    try {
      request = Promise.resolve(window.fetch(url, init));
    } catch (e) {
      request = Promise.reject(e);
    }
    return request.then(res => {
      if (!res || !res.ok || res.redirected || !isHtml(res)) throw new Error('load');
      return res.text();
    }).then(body => {
      const form = parseForm(body);
      if (!form) throw new Error('load');
      return form;
    });
  }

  function isHtml(res) {
    const headers = res.headers;
    const type = headers && typeof headers.get === 'function' ? headers.get('Content-Type') : null;
    return typeof type === 'string' && /^\s*text\/html\s*(;|$)/i.test(type);
  }

  // The one form.cf-wizard-form of body, parsed in an inert document, with
  // every script and event handler attribute removed; null when the body holds
  // no form or more than one. a <script type="application/json"> whose
  // data-dcf-map-id a field of the form names in data-dcf-map-ref stays (a data
  // block, never run); every other script goes.
  function parseForm(body) {
    if (typeof body !== 'string' || typeof window.DOMParser !== 'function') return null;
    const doc = new window.DOMParser().parseFromString(body, 'text/html');
    const forms = doc.querySelectorAll('form');
    if (forms.length !== 1 || !forms[0].matches(FORM_SEL)) return null;
    const form = forms[0];
    const refs = Array.prototype.map.call(form.querySelectorAll('[data-dcf-map-ref]'), el => el.getAttribute('data-dcf-map-ref'));
    Array.prototype.forEach.call(form.querySelectorAll('script'), s => {
      const type = String(s.getAttribute('type') || '').trim().toLowerCase();
      const key = s.getAttribute('data-dcf-map-id');
      if (type !== JSON_TYPE || !key || refs.indexOf(key) === -1) s.remove();
    });
    [form].concat(Array.prototype.slice.call(form.querySelectorAll('*'))).forEach(el => {
      Array.prototype.slice.call(el.attributes).forEach(attr => {
        if (/^on/i.test(attr.name)) el.removeAttribute(attr.name);
      });
    });
    return form;
  }

  function closeWithMenu() {
    if (current && hidden(current.menu)) closeWizard(false);
  }

  function show(state, parsed) {
    const container = state.container;
    container.textContent = '';
    container.removeAttribute('aria-busy');
    const form = document.importNode(parsed, true);
    container.appendChild(form);
    // The container is connected: the runtime filters the form at once (its
    // observer pass that follows is a no-op).
    const api = window.DependingCustomFields;
    if (api && typeof api.init === 'function') api.init(container);
    positionContainer(container, state.menu, state.item);
    container.style.display = 'block';
    keepInSight(container);

    state.form = form;
    Array.prototype.forEach.call(form.querySelectorAll('select'), s => state.opened.set(s, chosen(s)));
    selectNone(state);
    state.onSubmit = e => {
      e.preventDefault();
      clearSaveError(form);
      submitForm(state).then(error => {
        if (error !== null) saveError(state, error);
        else if (current === state) closeWizard(false);
      }, () => saveError(state, saveFailedText()));
    };
    form.addEventListener('submit', state.onSubmit);
    state.cancel = form.querySelector('button.cf-wizard-cancel');
    state.onCancel = e => {
      e.preventDefault();
      closeWizard(true);
    };
    if (state.cancel) state.cancel.addEventListener('click', state.onCancel);
    const first = form.querySelector('select, input:not([type="hidden"]), button');
    if (first && typeof first.focus === 'function') first.focus();
  }

  function failed(state) {
    state.container.removeAttribute('aria-busy');
    message(state.container, 'alert', 'cf-wizard-error', text('wizardLoadFailed'));
  }

  function positionContainer(container, menu, item) {
    const menuRect = menu.getBoundingClientRect();
    const itemRect = item ? item.getBoundingClientRect() : menuRect;
    container.style.position = 'absolute';
    container.style.top = (itemRect.top + window.scrollY) + 'px';
    container.style.left = (menuRect.right + window.scrollX + 2) + 'px';
  }

  // Moves a wizard that ends below or beside the window back into it, so its
  // buttons are in sight.
  function keepInSight(container) {
    const rect = container.getBoundingClientRect();
    const up = Math.min(rect.bottom - window.innerHeight, rect.top);
    const back = Math.min(rect.right - document.documentElement.clientWidth, rect.left);
    if (up > 0) container.style.top = (rect.top + window.scrollY - up) + 'px';
    if (back > 0) container.style.left = (rect.left + window.scrollX - back) + 'px';
  }

  // Closes the wizard, drops a pending load and removes every listener;
  // refocus gives the focus back to the entry (Escape, Cancel).
  function closeWizard(refocus) {
    if (!current) return;
    const state = current;
    current = null;
    const container = state.container;
    if (state.abort) state.abort.abort();
    container.style.display = 'none';
    container.removeAttribute('aria-busy');
    container.textContent = '';
    document.removeEventListener('mousedown', state.outside);
    document.removeEventListener('keydown', state.onKey);
    document.removeEventListener('mousedown', state.trackPress, true);
    document.removeEventListener('mouseup', state.resetPress, true);
    document.removeEventListener('click', state.swallowClick, true);
    if (state.watch) state.watch.disconnect();
    state.cancelClose();
    container.removeEventListener('mouseenter', state.cancelClose);
    if (state.form) state.form.removeEventListener('submit', state.onSubmit);
    if (state.cancel) state.cancel.removeEventListener('click', state.onCancel);
    STOPPED.forEach(ev => container.removeEventListener(ev, state.stopProp));
    if (state.menu) state.menu.removeEventListener('mouseover', state.onMenuHover);
    if (refocus) {
      const link = state.item.querySelector('a.submenu');
      if (link && link.isConnected && typeof link.focus === 'function') link.focus();
    }
  }

  // An attribute URL resolved against the page URL, or null when it is missing
  // or blank or names another origin. The attribute, never a property: a
  // control named action or a <base> element cannot redirect it.
  function sameOrigin(raw) {
    if (raw === null || !raw.trim()) return null;
    let url = null;
    try {
      url = new URL(raw, window.location.href);
    } catch (e) {
      return null;
    }
    const origin = window.location.origin;
    if (!origin || origin === 'null' || url.origin !== origin) return null;
    return url;
  }

  // The wizard URL of the entry with parent_id and ids[] of its selection.
  function wizardUrl(item) {
    const url = sameOrigin(item.getAttribute('data-wizard-url'));
    if (!url) return null;
    const query = new URLSearchParams();
    query.append('parent_id', item.getAttribute('data-parent-id') || '');
    (item.getAttribute('data-issue-ids') || '').split(',').filter(id => id !== '')
      .forEach(id => query.append('ids[]', id));
    url.search = query.toString();
    url.hash = '';
    return url.href;
  }

  // The form's action attribute resolved against the page URL, or null when it
  // is missing or blank or names another origin. The attribute, never the
  // action property: a control named action or a <base> element cannot redirect
  // it.
  function actionUrl(form) {
    const url = sameOrigin(form ? form.getAttribute('action') : null);
    return url ? url.href : null;
  }

  function chosen(select) {
    return Array.prototype.filter.call(select.options, o => o.selected).map(o => o.value).join('\n');
  }

  // Nothing selected in a multiple field means no change. One that opened with
  // values and that the user empties (input is a user event only) gets
  // '(none)' selected, which clears it, and loses that with the next value.
  function selectNone(state) {
    const ours = new Set();
    state.form.addEventListener('input', e => {
      const select = e.target;
      if (!select.multiple || !state.opened.get(select)) return;
      const none = Array.prototype.filter.call(select.options, o => o.value === NONE)[0];
      if (!none) return;
      const values = chosen(select);
      if (!values) {
        none.selected = true;
        ours.add(select);
      } else if (ours.has(select) && values !== NONE) {
        none.selected = false;
        ours.delete(select);
      }
    });
  }

  // The posted fields. A field that opened with a value and still has it is left
  // out, unless its parent changed: a save never writes back a value that
  // someone else changed meanwhile, or drops one that the list does not show.
  function payload(state) {
    const data = new FormData(state.form);
    const wrapper = select => select.closest('[data-dcf-wizard-field]');
    const changed = new Set();
    state.opened.forEach((values, select) => {
      if (chosen(select) !== values) changed.add(wrapper(select).getAttribute('data-dcf-wizard-field'));
    });
    state.opened.forEach((values, select) => {
      const field = wrapper(select);
      if (values && !changed.has(field.getAttribute('data-dcf-wizard-field')) &&
          !changed.has(field.getAttribute('data-dcf-wizard-parent'))) data.delete(select.name);
    });
    return new URLSearchParams(data).toString();
  }

  // Resolves null after a successful save (the page reloads), else the text
  // of the error: the JSON errors of the server, else the localized text with
  // the status. A followed redirect (an expired session) is no success.
  function submitForm(state) {
    const url = actionUrl(state.form);
    if (!url) return Promise.resolve(saveFailedText());
    return window.fetch(url, {
      method: 'POST',
      credentials: 'same-origin',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'X-Requested-With': 'XMLHttpRequest' },
      body: payload(state)
    }).then(res => {
      if (res.ok && !res.redirected) {
        window.location.reload();
        return null;
      }
      return res.ok ? saveFailedText() : failure(res);
    }, saveFailedText);
  }

  function failure(res) {
    const withStatus = () => saveFailedText() + ' (' + res.status + ')';
    const parse = typeof res.json === 'function' ? Promise.resolve().then(() => res.json()) : Promise.reject(new Error('no body'));
    return parse.then(data => {
      const errors = data && Array.isArray(data.errors) ? data.errors.filter(m => typeof m === 'string') : [];
      return errors.length ? errors.join('\n') : withStatus();
    }, withStatus);
  }

  // The error of a save in the wizard, above its buttons, in core's error
  // style. A wizard closed while it saved has no place left for it: an alert.
  function saveError(state, error) {
    if (current !== state) {
      window.alert(error);
      return;
    }
    clearSaveError(state.form);
    const box = document.createElement('div');
    box.className = 'flash error cf-wizard-save-error';
    box.setAttribute('role', 'alert');
    box.textContent = error;
    state.form.insertBefore(box, state.form.querySelector('.cf-actions'));
    keepInSight(state.container);
  }

  function clearSaveError(form) {
    const box = form.querySelector('.cf-wizard-save-error');
    if (box) box.remove();
  }

  // Core replaces the content of #context-menu: the added nodes are its
  // children, so an added node that is or holds a wizard entry binds the menu.
  // A removed entry (core empties the menu before each show) drops its
  // prefetch.
  function onMutations(records) {
    if (prefetches.size) dropAll(item => item.isConnected);
    closeWithMenu();
    records.forEach(record => {
      Array.prototype.forEach.call(record.addedNodes, node => {
        if (node.nodeType !== 1) return;
        if (!node.matches(ENTRY_SEL) && !node.querySelector(ENTRY_SEL)) return;
        setupMenu(node.closest('#context-menu') || document.getElementById('context-menu'));
      });
    });
  }

  // Core hides the menu on a document click that is not on an a.submenu
  // (contextMenuClick); the entry's own click stops before here.
  function onDocumentClick(e) {
    if (!prefetches.size) return;
    const target = e.target;
    if (target && typeof target.closest === 'function' && target.closest('a.submenu')) return;
    dropAll(null);
  }

  function start() {
    const menu = document.getElementById('context-menu');
    if (menu && menu.querySelector(ENTRY_SEL)) setupMenu(menu);
    document.addEventListener('click', onDocumentClick);
    if (typeof window.MutationObserver === 'function') {
      new window.MutationObserver(onMutations).observe(document.body || document.documentElement,
        { childList: true, subtree: true });
    }
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
