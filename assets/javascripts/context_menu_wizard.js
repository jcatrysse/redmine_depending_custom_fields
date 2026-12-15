(function(){
  const CLOSE_DELAY = 300; // ms the pointer may stray from the item before the panel closes
  let current = null; // {menu, container, outside, onSubmit, form}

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
      // The panel only makes sense next to an open menu. Whatever hides or
      // removes the menu (core hides it on any click that reaches document),
      // the panel goes with it, so it is never left on screen alone.
      if(current && (!menu || !menu.isConnected || menu.style.display === 'none')){
        closeWizard();
      }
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
      if(window.DependingCustomFields &&
         typeof window.DependingCustomFields.requestSetup === 'function'){
        window.DependingCustomFields.requestSetup(container);
      }
      positionContainer(container, menu, item);
      container.style.display = 'block';

      const form = container.querySelector('form');
      // Leaving the item for another menu element closes the panel after a
      // short delay, so a diagonal move across the next item on the way to the
      // panel does not close it. Entering the panel or coming back over the
      // item cancels the timer. A core submenu (li.folder that is not one of
      // ours) is the exception: its ul opens exactly where the panel sits and
      // the panel (z-index 10000) would hide it, so that closes at once.
      let hoverTimer = null;
      const cancelClose = () => { clearTimeout(hoverTimer); hoverTimer = null; };
      const onMenuHover = e => {
        if(item.contains(e.target)){ cancelClose(); return; }
        const folder = e.target.closest ? e.target.closest('li.folder') : null;
        if(folder && !folder.classList.contains('cf-parent')){ closeWizard(); return; }
        if(hoverTimer === null){
          hoverTimer = setTimeout(() => { hoverTimer = null; closeWizard(); }, CLOSE_DELAY);
        }
      };
      menu.addEventListener('mouseover', onMenuHover);
      container.addEventListener('mouseenter', cancelClose);

      const outside = e => {
        if(!container.contains(e.target)){
          closeWizard();
        }
      };
      document.addEventListener('mousedown', outside);

      const stopProp = e => e.stopPropagation();
      ['mousedown','mouseup','click','contextmenu']
        .forEach(ev=>container.addEventListener(ev, stopProp));

      // stopProp keeps clicks inside the panel away from core's document click
      // handler, which hides the menu. A press that starts in the panel and is
      // released outside it (selecting text, a slipped select) is dispatched by
      // the browser as a click on the common ancestor (body): it never passes
      // the panel, so catch it on the way down, in the capture phase of
      // document, before core's bubbling handler sees it.
      let pressedInPanel = false;
      const trackPress = e => { pressedInPanel = container.contains(e.target); };
      const swallowClick = e => {
        const fromPanel = pressedInPanel;
        pressedInPanel = false;
        if(fromPanel && !container.contains(e.target)) e.stopPropagation();
      };
      // the click follows mouseup in the same task; when none comes (a drag
      // onto another window) do not keep the flag for a later, unrelated click
      const resetPress = () => setTimeout(() => { pressedInPanel = false; }, 0);
      document.addEventListener('mousedown', trackPress, true);
      document.addEventListener('mouseup', resetPress, true);
      document.addEventListener('click', swallowClick, true);

      const onSubmit = e => {
        e.preventDefault();
        submitForm(form).then(() => closeWizard());
      };
      if(form) form.addEventListener('submit', onSubmit);

      current = { container, outside, onSubmit, form, stopProp, menu, onMenuHover, item, trackPress, swallowClick, resetPress, cancelClose };
    }

    function positionContainer(container, menu, item){
      const menuRect = menu.getBoundingClientRect();
      const itemRect = item ? item.getBoundingClientRect() : menuRect;
      container.style.position = 'absolute';
      container.style.top = (itemRect.top + window.scrollY) + 'px';
      container.style.left = (menuRect.right + window.scrollX + 2) + 'px';
    }

    function closeWizard(){
      if(!current) return;
      const { container, outside, onSubmit, form, stopProp, menu, onMenuHover, trackPress, swallowClick, resetPress, cancelClose } = current;
      cancelClose();
      container.removeEventListener('mouseenter', cancelClose);
      container.style.display = 'none';
      container.innerHTML = '';
      document.removeEventListener('mousedown', outside);
      document.removeEventListener('mousedown', trackPress, true);
      document.removeEventListener('mouseup', resetPress, true);
      document.removeEventListener('click', swallowClick, true);
      if(form) form.removeEventListener('submit', onSubmit);
      ['mousedown','mouseup','click','contextmenu']
        .forEach(ev=>container.removeEventListener(ev, stopProp));
      if(menu) menu.removeEventListener('mouseover', onMenuHover);
      current = null;
    }

    function submitForm(form){
      if(!form) return Promise.resolve();
      const params = new URLSearchParams(new FormData(form));
      const url = (window.ContextMenuWizardConfig.basePath || '') + '/depending_custom_fields/save';
      return fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: params.toString()
      }).then(res => {
        if(res.ok){
          window.location.reload();
        } else {
          res.json().then(data => {
            const msgs = (data && data.errors) ? data.errors.join('\n') : res.statusText;
            alert(msgs);
          });
          throw new Error('save failed');
        }
      });
    }
  });
})();
