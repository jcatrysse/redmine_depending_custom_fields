(function(){
  const NONE = '__none__';
  const FIELD_ID = /\[custom_field_values\]\[(\d+)\]/;
  let current = null; // {menu, container, outside, onSubmit, form, opened}

  document.addEventListener('DOMContentLoaded', () => {
    ensureContainer();

    const obs = new MutationObserver(setupMenu);
    obs.observe(document.body, { subtree:true, childList:true, attributes:true, attributeFilter:['style'] });
    setupMenu();

    function ensureContainer(){
      let c = document.getElementById('cf-wizard-container');
      if(!c){
        c = document.createElement('div');
        c.id = 'cf-wizard-container';
        c.className = 'context-menu cf-wizard';
        c.style.display = 'none';
        document.body.appendChild(c);
      }
      return c;
    }

    function setupMenu(){
      const menu = document.getElementById('context-menu');
      if(!menu){ return; }

      if(!menu.dataset.dcfInit){
        adjustWidth(menu);
        menu.addEventListener('click', e => {
          const a = e.target.closest('li.cf-parent > a.submenu');
          if(!a) return;
          const li = a.closest('li.cf-parent');
          const tId = li ? li.dataset.templateId : null;
          if(!tId) return;
          e.preventDefault(); e.stopPropagation();
          const tmpl = document.getElementById(tId);
          if(!tmpl) return;
          openWizard(menu, tmpl, li);
        });
        menu.dataset.dcfInit = '1';
      }
    }

    function adjustWidth(menu){
      menu.classList.add('cf-has-wizard');
      menu.style.width = 'auto';
      menu.style.maxWidth = 'none';
    }

    function openWizard(menu, tmpl, item){
      closeWizard();
      const container = ensureContainer();
      container.innerHTML = '';
      container.appendChild(tmpl.content.cloneNode(true));
      keepStored(container);
      if(window.DependingCustomFields &&
         typeof window.DependingCustomFields.setup === 'function'){
        window.DependingCustomFields.setup(container);
      }
      positionContainer(container, menu, item);
      container.style.display = 'block';
      keepInSight(container);

      const form = container.querySelector('form');
      const onMenuHover = e => {
        if(!item.contains(e.target)) closeWizard();
      };
      menu.addEventListener('mouseover', onMenuHover);

      const outside = e => {
        if(!container.contains(e.target)){
          closeWizard();
        }
      };
      document.addEventListener('mousedown', outside);

      const stopProp = e => e.stopPropagation();
      ['mousedown','mouseup','click','contextmenu']
        .forEach(ev=>container.addEventListener(ev, stopProp));

      const state = { container, outside, form, stopProp, menu, onMenuHover, item, opened: new Map() };
      container.querySelectorAll('select').forEach(s => state.opened.set(s, chosen(s).join('\n')));
      state.onSubmit = e => {
        e.preventDefault();
        clearSaveError(form);
        submitForm(state).then(error => {
          if(error !== null) saveError(state, error);
          else if(current === state) closeWizard();
        }, () => saveError(state, saveFailedText()));
      };
      if(form){
        selectNone(state);
        form.addEventListener('submit', state.onSubmit);
      }

      current = state;
    }

    function positionContainer(container, menu, item){
      const menuRect = menu.getBoundingClientRect();
      const itemRect = item ? item.getBoundingClientRect() : menuRect;
      container.style.position = 'absolute';
      container.style.top = (itemRect.top + window.scrollY) + 'px';
      container.style.left = (menuRect.right + window.scrollX + 2) + 'px';
    }

    // Moves a wizard that ends below or beside the window back into it, so its
    // button is in sight.
    function keepInSight(container){
      const rect = container.getBoundingClientRect();
      const up = Math.min(rect.bottom - window.innerHeight, rect.top);
      const back = Math.min(rect.right - document.documentElement.clientWidth, rect.left);
      if(up > 0) container.style.top = (rect.top + window.scrollY - up) + 'px';
      if(back > 0) container.style.left = (rect.left + window.scrollX - back) + 'px';
    }

    function closeWizard(){
      if(!current) return;
      const { container, outside, onSubmit, form, stopProp, menu, onMenuHover } = current;
      container.style.display = 'none';
      container.innerHTML = '';
      document.removeEventListener('mousedown', outside);
      if(form) form.removeEventListener('submit', onSubmit);
      ['mousedown','mouseup','click','contextmenu']
        .forEach(ev=>container.removeEventListener(ev, stopProp));
      if(menu) menu.removeEventListener('mouseover', onMenuHover);
      current = null;
    }

    function chosen(select){
      return Array.from(select.options).filter(o => o.selected).map(o => o.value);
    }

    function fieldId(select){
      return (FIELD_ID.exec(select.name) || [])[1];
    }

    function parentId(select){
      const data = window.DependingCustomFieldData || {};
      const info = (data.mapping || data)[fieldId(select)];
      return info ? String(info.parent_id) : null;
    }

    // The value of the issue under the value of its parent field, for the
    // runtime: it fills in the per-parent default of a field without one.
    function keepStored(container){
      const selects = Array.from(container.querySelectorAll('select'));
      const concrete = select => chosen(select).filter(v => v !== '' && v !== NONE);
      selects.forEach(select => {
        const parent = selects.find(s => fieldId(s) === parentId(select));
        const key = parent ? concrete(parent).sort().join('||') : '';
        if(key) select.dataset.valueMap = JSON.stringify({ combos: { [key]: concrete(select) } });
      });
    }

    // Nothing selected in a multiple field means no change. One that opened with
    // values and that the user empties (input is a user event only) gets
    // '(none)' selected, which clears it, and loses that with the next value.
    function selectNone(state){
      const ours = new Set();
      state.form.addEventListener('input', e => {
        const select = e.target;
        if(!select.multiple || !state.opened.get(select)) return;
        const none = Array.from(select.options).find(o => o.value === NONE);
        if(!none) return;
        const values = chosen(select);
        if(!values.length){
          none.selected = true;
          ours.add(select);
        } else if(ours.has(select) && values.some(v => v !== NONE)){
          none.selected = false;
          ours.delete(select);
        }
      });
    }

    // The posted fields. A field that opened with a value and still has it, like
    // the field it depends on, is left out: a save never writes back a value that
    // someone else changed meanwhile, or drops one that the list does not show.
    function payload(state){
      const data = new FormData(state.form);
      const changed = new Set();
      state.opened.forEach((values, select) => {
        if(chosen(select).join('\n') !== values) changed.add(fieldId(select));
      });
      state.opened.forEach((values, select) => {
        if(!values || changed.has(fieldId(select)) || changed.has(parentId(select))) return;
        data.delete(select.name);
        data.delete(select.name.replace(/\[\]$/, ''));
      });
      return new URLSearchParams(data).toString();
    }

    function saveFailedText(){
      return window.ContextMenuWizardConfig.saveFailed;
    }

    // Resolves null after a successful save (the page reloads), else the text
    // of the error: the JSON errors of the server, else the localized text.
    function submitForm(state){
      const url = (window.ContextMenuWizardConfig.basePath || '') + '/depending_custom_fields/save';
      return fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: payload(state)
      }).then(res => {
        if(res.ok){
          window.location.reload();
          return null;
        }
        return res.json().then(data => (data && data.errors) ? data.errors.join('\n') : saveFailedText());
      });
    }

    // The error of a save in the wizard, above its button, in core's error
    // style. A wizard closed while it saved has no place left for it: an alert.
    function saveError(state, error){
      if(current !== state){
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

    function clearSaveError(form){
      const box = form.querySelector('.cf-wizard-save-error');
      if(box) box.remove();
    }
  });
})();
