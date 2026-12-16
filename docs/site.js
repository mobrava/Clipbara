const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
const header = document.querySelector('.site-header');
const menu = document.querySelector('.main-nav');
const menuButton = document.querySelector('.menu-toggle');
function closeMenu() { menu?.classList.remove('open'); menuButton?.setAttribute('aria-expanded', 'false'); }
menuButton?.addEventListener('click', () => { const open = menuButton.getAttribute('aria-expanded') !== 'true'; menuButton.setAttribute('aria-expanded', String(open)); menu.classList.toggle('open', open); });
header?.querySelectorAll('a').forEach(a => a.addEventListener('click', closeMenu));
document.addEventListener('keydown', e => { if (e.key === 'Escape' && menuButton?.getAttribute('aria-expanded') === 'true') { closeMenu(); menuButton.focus(); } });
window.matchMedia('(min-width: 761px)').addEventListener('change', e => { if (e.matches) closeMenu(); });
document.addEventListener('click', event => { if (!header?.contains(event.target)) closeMenu(); });
function updateHeader() { header?.classList.toggle('scrolled', window.scrollY > 8); }
window.addEventListener('scroll', updateHeader, {passive:true}); updateHeader();

// The demo uses only the static samples. Never listen for copy/paste or
// intercept system shortcuts, even when the panel has keyboard focus.
function initDemo(panel) {
  const search = panel.querySelector('input');
  const tabs = [...panel.querySelectorAll('[aria-pressed]')];
  const rows = [...panel.querySelectorAll('.clips')];
  const empty = panel.querySelector('.empty');
  const dialog = panel.querySelector('dialog');
  const title = dialog.querySelector('strong');
  const body = dialog.querySelector('.peek-body');
  const prev = panel.querySelector('[data-prev]');
  const next = panel.querySelector('[data-next]');
  let row = rows[0];
  const fold = s => s.normalize('NFC').toLowerCase().trim();
  const samples = new Map([...panel.querySelectorAll('.clip')].map(card => {
    const content = card.querySelector('template').content;
    const label = card.getAttribute('aria-label');
    const extra = content.querySelector('img') ? ' image 이미지' : '';
    return [card, {label, content, text: fold(label + ' ' + content.textContent + extra)}];
  }));
  function sync() {
    prev.disabled = row.scrollLeft < 2;
    next.disabled = row.scrollLeft + row.clientWidth >= row.scrollWidth - 2;
  }
  function filter() {
    const query = fold(search.value);
    for (const card of row.children) card.hidden = !samples.get(card).text.includes(query);
    empty.hidden = !!row.querySelector('.clip:not([hidden])');
    row.scrollLeft = 0;
    sync();
  }
  tabs.forEach((tab,i) => tab.addEventListener('click', () => {
    if (row === rows[i]) return;
    tabs.forEach((button,k) => button.setAttribute('aria-pressed', String(k === i)));
    row.hidden = true;
    row = rows[i];
    row.hidden = false;
    search.value = '';
    filter();
  }));
  search.addEventListener('input', filter);
  search.addEventListener('keydown', e => {
    if (e.key === 'Enter') row.querySelector('.clip:not([hidden])')?.focus();
  });
  empty.querySelector('button').addEventListener('click', () => {
    search.value = ''; filter(); search.focus();
  });
  function move(dir) {
    const first = row.querySelector('.clip:not([hidden])');
    if (!first) return;
    const step = first.getBoundingClientRect().width + parseFloat(getComputedStyle(row).gap);
    row.scrollBy({left: dir * step, behavior: reducedMotion.matches ? 'instant' : 'smooth'});
  }
  prev.addEventListener('click', () => move(-1));
  next.addEventListener('click', () => move(1));
  for (const strip of rows) {
    strip.addEventListener('scroll', sync, {passive:true});
    strip.addEventListener('keydown', e => {
      if (e.altKey || e.metaKey || e.ctrlKey || !['ArrowLeft', 'ArrowRight'].includes(e.key)) return;
      e.preventDefault();
      const visible = [...strip.querySelectorAll('.clip:not([hidden])')];
      const card = visible[visible.indexOf(e.target) + (e.key === 'ArrowRight' ? 1 : -1)];
      card?.focus({preventScroll:true});
      card?.scrollIntoView({block:'nearest', inline:'nearest'});
    });
    strip.addEventListener('click', e => {
      const sample = samples.get(e.target.closest('.clip'));
      if (!sample) return;
      title.textContent = sample.label;
      body.replaceChildren(sample.content.cloneNode(true));
      dialog.showModal();
    });
  }
  dialog.querySelector('button').addEventListener('click', () => dialog.close());
  dialog.addEventListener('click', e => { if (e.target === dialog) dialog.close(); });
  new ResizeObserver(sync).observe(panel);
  sync();
}

function initQueue(stage) {
  const fields = [...stage.querySelectorAll('dd')];
  const button = stage.querySelector('button');
  const counter = stage.querySelector('.queue-top span');
  const status = stage.querySelector('[role=status]');
  const note = status.textContent;
  let count = 0;
  function render() {
    const done = count === fields.length;
    fields.forEach((field, i) => {
      field.textContent = i < count ? field.dataset.value : '';
      field.classList.toggle('ready', i === count);
    });
    counter.textContent = `${count} / ${fields.length}`;
    status.textContent = done ? status.dataset.done : count ? fields[count-1].textContent + ' · ' + counter.textContent : note;
    button.children[0].hidden = done;
    button.children[1].hidden = !done;
  }
  button.addEventListener('click', () => { count = (count + 1) % (fields.length + 1); render(); });
  render();
}
const demo = document.querySelector('.demo');
if (demo) initDemo(demo);
const stage = document.querySelector('.queue-window');
if (stage) initQueue(stage);

const copyButton = document.querySelector('[data-copy-brew]');
copyButton?.addEventListener('click', async () => {
  const output = document.querySelector('.copy-feedback');
  try { await navigator.clipboard.writeText('brew install --cask mobrava/tap/clipbara'); output.textContent = copyButton.dataset.success; }
  catch { output.textContent = copyButton.dataset.failure; }
  setTimeout(() => { output.textContent = ''; }, 5000);
});
