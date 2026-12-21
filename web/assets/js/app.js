/* Curso de Terraform · interacción del sitio (sin dependencias). */
(() => {
  'use strict';
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => Array.from(el.querySelectorAll(s));
  const KEY = 'tfcurso:progress:v1';
  const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ------------------------------------------------------------ almacenamiento
  const store = {
    get(k, fallback) { try { const v = localStorage.getItem(k); return v === null ? fallback : JSON.parse(v); } catch { return fallback; } },
    set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch { /* modo privado */ } },
  };
  const progress = Object.assign({ applied: {}, visited: {}, quiz: {} }, store.get(KEY, {}));
  const save = () => store.set(KEY, progress);
  const stateOf = (slug) => (progress.applied[slug] ? 'applied' : progress.visited[slug] ? 'visited' : 'pending');

  // ------------------------------------------------------------ toast
  let toastTimer;
  function toast(msg) {
    const t = $('.toast');
    if (!t) return;
    t.textContent = msg; t.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { t.hidden = true; }, 3200);
  }

  // ------------------------------------------------------------ tema
  $('[data-theme-toggle]')?.addEventListener('click', () => {
    const next = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    store.set('tfcurso:theme', next);
  });

  // ------------------------------------------------------------ progreso
  let modules = [];
  function nextModule() {
    return modules.find((m) => !progress.applied[m.slug]);
  }
  function paintProgress() {
    $$('[data-slug]').forEach((el) => { el.dataset.state = stateOf(el.dataset.slug); });
    const total = modules.length || $$('.cells span').length / Math.max(1, $$('.cells').length);
    const applied = modules.length ? modules.filter((m) => progress.applied[m.slug]).length : Object.keys(progress.applied).length;
    $$('[data-applied-count]').forEach((el) => { el.textContent = applied; });
    $$('[data-applied-pct]').forEach((el) => { el.textContent = applied ? ` · ${Math.round((applied / total) * 100)} %` : ''; });

    if (!modules.length) return;
    const next = nextModule();
    const anyStarted = Object.keys(progress.applied).length || Object.keys(progress.visited).length;
    $$('[data-continue]').forEach((a) => {
      if (!next) { a.href = '/anexos/certificacion/'; a.firstChild.textContent = 'Prepárate para la certificación '; }
      else if (anyStarted) { a.href = next.url; a.firstChild.textContent = `Continuar con el módulo ${next.num} `; }
    });
    $$('[data-continue-link]').forEach((a) => {
      const arrow = a.querySelector('svg')?.outerHTML || '';
      if (!next) { a.href = '/anexos/certificacion/'; a.innerHTML = `Curso completado · siguiente paso ${arrow}`; }
      else if (anyStarted) { a.href = next.url; a.innerHTML = `Continuar: ${next.num} · ${next.title} ${arrow}`; }
    });

    // Resumen del plan de la portada: lo completado ya no aparece en el plan.
    const summary = $('[data-plan-summary]');
    if (summary) {
      const toAdd = modules.filter((m) => stateOf(m.slug) === 'pending').length;
      const toChange = modules.filter((m) => stateOf(m.slug) === 'visited').length;
      summary.innerHTML = toAdd + toChange === 0
        ? '<b>No changes.</b> Tu infraestructura coincide con la configuración: curso completado.'
        : `Plan: <b class="${toAdd ? '' : 'is-zero'}">${toAdd} to add</b>, ${toChange} to change, 0 to destroy.`;
    }
  }

  fetch('/course.json').then((r) => r.json()).then((d) => { modules = d.modules; paintProgress(); }).catch(() => paintProgress());
  paintProgress();

  // Visitar una lección la marca como empezada (~).
  const lesson = $('[data-module]');
  if (lesson) {
    const slug = lesson.dataset.module;
    if (!progress.applied[slug] && !progress.visited[slug]) { progress.visited[slug] = Date.now(); save(); }
  }

  // Botón "Marcar como completado".
  const apply = $('[data-apply]');
  if (apply) {
    const slug = apply.dataset.apply;
    const btn = $('[data-apply-toggle]', apply);
    const out = $('.apply__out', apply);
    const paintApply = () => {
      const done = !!progress.applied[slug];
      apply.classList.toggle('is-applied', done);
      btn.textContent = done ? 'Marcar como pendiente' : 'Marcar como completado';
    };
    paintApply();
    btn.addEventListener('click', () => {
      if (progress.applied[slug]) {
        delete progress.applied[slug];
        out.textContent = 'Destroy complete! Resources: 1 destroyed.';
      } else {
        progress.applied[slug] = Date.now();
        out.textContent = 'Apply complete! Resources: 1 added, 0 changed, 0 destroyed.';
        toast('✓ Módulo completado y guardado en tu progreso');
      }
      save(); paintApply(); paintProgress();
    });
  }

  $('[data-progress-reset]')?.addEventListener('click', () => {
    if (!confirm('¿Borrar todo tu progreso del curso? No se puede deshacer.')) return;
    progress.applied = {}; progress.visited = {}; progress.quiz = {};
    save(); location.reload();
  });

  // ------------------------------------------------------------ animación del plan
  const heroPlan = $('[data-hero-plan]');
  if (heroPlan && !reduceMotion && !sessionStorage.getItem('tfcurso:hero')) {
    sessionStorage.setItem('tfcurso:hero', '1');
    heroPlan.classList.add('js-anim');
    const typed = $('[data-typed]', heroPlan);
    const full = typed.textContent;
    typed.textContent = ''; typed.classList.add('is-typing');
    let i = 0;
    const step = () => {
      typed.textContent = full.slice(0, ++i);
      if (i < full.length) return setTimeout(step, 26 + Math.random() * 30);
      typed.classList.remove('is-typing');
      let n = 0;
      $$('.t-dim, .plan-line, .t-summary', heroPlan).forEach((el) => {
        if (getComputedStyle(el).display !== 'none') el.style.setProperty('--i', n++);
      });
      requestAnimationFrame(() => heroPlan.classList.add('is-run'));
    };
    setTimeout(step, 350);
  }

  // ------------------------------------------------------------ copiar código
  document.addEventListener('click', async (e) => {
    const btn = e.target.closest('[data-copy]');
    if (!btn) return;
    const text = btn.dataset.copy.replace(/\n$/, '');
    try { await navigator.clipboard.writeText(text); } catch {
      const ta = Object.assign(document.createElement('textarea'), { value: text });
      document.body.append(ta); ta.select(); document.execCommand('copy'); ta.remove();
    }
    btn.textContent = 'Copiado'; btn.classList.add('is-done');
    setTimeout(() => { btn.textContent = 'Copiar'; btn.classList.remove('is-done'); }, 1600);
  });

  // ------------------------------------------------------------ quiz
  $$('[data-quiz]').forEach((quiz) => {
    const slug = lesson?.dataset.module;
    const check = $('[data-quiz-check]', quiz);
    const reset = $('[data-quiz-reset]', quiz);
    const score = $('.quiz__score', quiz);
    check.addEventListener('click', () => {
      const qs = $$('.quiz__q', quiz);
      const unanswered = qs.filter((q) => !$('input:checked', q));
      if (unanswered.length) {
        score.className = 'quiz__score is-fail';
        score.textContent = `Te ${unanswered.length === 1 ? 'falta 1 pregunta' : `faltan ${unanswered.length} preguntas`} por responder.`;
        $('input', unanswered[0])?.focus();
        return;
      }
      let ok = 0;
      qs.forEach((q) => {
        const answer = Number(q.dataset.answer);
        const chosen = Number($('input:checked', q).value);
        $$('.quiz__opt', q).forEach((opt, i) => {
          opt.classList.toggle('is-correct', i === answer);
          opt.classList.toggle('is-wrong', i === chosen && i !== answer);
          $('input', opt).disabled = true;
        });
        if (chosen === answer) ok++;
        $('.quiz__why', q).hidden = false;
      });
      const pass = ok / qs.length >= 0.8;
      score.className = `quiz__score ${pass ? 'is-pass' : 'is-fail'}`;
      score.textContent = `${ok} de ${qs.length} correctas. ${pass ? 'Dominas el módulo: márcalo como completado.' : 'Repasa las explicaciones y vuelve a intentarlo.'}`;
      check.hidden = true; reset.hidden = false;
      if (slug) {
        const best = progress.quiz[slug];
        if (!best || ok > best.score) { progress.quiz[slug] = { score: ok, total: qs.length }; save(); }
      }
    });
    reset.addEventListener('click', () => {
      $$('.quiz__opt', quiz).forEach((opt) => {
        opt.classList.remove('is-correct', 'is-wrong');
        const input = $('input', opt); input.disabled = false; input.checked = false;
      });
      $$('.quiz__why', quiz).forEach((w) => { w.hidden = true; });
      score.textContent = ''; check.hidden = false; reset.hidden = true;
      $('input', quiz)?.focus();
    });
  });

  // ------------------------------------------------------------ índice (scrollspy)
  const tocLinks = $$('[data-toc]');
  if (tocLinks.length && 'IntersectionObserver' in window) {
    const byId = new Map(tocLinks.map((a) => [a.dataset.toc, a]));
    const heads = [...byId.keys()].map((id) => document.getElementById(id)).filter(Boolean);
    let current;
    const io = new IntersectionObserver((entries) => {
      entries.forEach((en) => { if (en.isIntersecting) current = en.target.id; });
      if (!current) return;
      tocLinks.forEach((a) => a.classList.toggle('is-active', a.dataset.toc === current));
    }, { rootMargin: '-80px 0px -70% 0px' });
    heads.forEach((h) => io.observe(h));
  }

  // ------------------------------------------------------------ barra lateral (móvil)
  const sideBtn = $('[data-sidebar-toggle]');
  sideBtn?.addEventListener('click', () => {
    const open = document.body.classList.toggle('sidebar-open');
    sideBtn.setAttribute('aria-expanded', String(open));
  });
  document.addEventListener('click', (e) => {
    if (!document.body.classList.contains('sidebar-open')) return;
    if (e.target.closest('.sidebar') || e.target.closest('[data-sidebar-toggle]')) return;
    document.body.classList.remove('sidebar-open');
    sideBtn?.setAttribute('aria-expanded', 'false');
  });

  // ------------------------------------------------------------ terminal integrada
  const term = $('#terminal');
  const frame = $('.terminal__frame', term);
  const toggles = $$('[data-terminal-toggle]');
  const savedW = store.get('tfcurso:term-w', null);
  if (savedW) document.documentElement.style.setProperty('--term-w', `${savedW}px`);

  function setTerminal(open, { focus = true } = {}) {
    if (open && !frame.src) frame.src = frame.dataset.src;
    term.hidden = !open;
    document.body.classList.toggle('term-open', open);
    toggles.forEach((b) => b.setAttribute('aria-expanded', String(open)));
    sessionStorage.setItem('tfcurso:term-open', open ? '1' : '');
    if (open && focus) setTimeout(() => frame.focus(), 60);
  }
  toggles.forEach((b) => b.addEventListener('click', () => setTerminal(term.hidden)));
  $$('[data-terminal-open]').forEach((b) => b.addEventListener('click', () => setTerminal(true)));
  $('[data-terminal-close]')?.addEventListener('click', () => setTerminal(false));
  if (sessionStorage.getItem('tfcurso:term-open')) setTerminal(true, { focus: false });

  const handle = $('[data-terminal-resize]');
  handle?.addEventListener('pointerdown', (e) => {
    e.preventDefault();
    document.body.classList.add('is-resizing');
    const move = (ev) => {
      const w = Math.min(Math.max(window.innerWidth - ev.clientX, 380), window.innerWidth - 420);
      document.documentElement.style.setProperty('--term-w', `${w}px`);
      store.set('tfcurso:term-w', w);
    };
    const up = () => {
      document.body.classList.remove('is-resizing');
      removeEventListener('pointermove', move); removeEventListener('pointerup', up);
    };
    addEventListener('pointermove', move); addEventListener('pointerup', up);
  });

  // ------------------------------------------------------------ búsqueda
  const dlg = $('#search');
  const input = $('.search__input', dlg);
  const results = $('.search__results', dlg);
  let index = null, sel = 0, hits = [];
  const norm = (s) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  const escHtml = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  function highlight(text, terms) {
    const n = norm(text);
    const marks = [];
    terms.forEach((t) => { let i = n.indexOf(t); while (i >= 0) { marks.push([i, i + t.length]); i = n.indexOf(t, i + t.length); } });
    marks.sort((a, b) => a[0] - b[0]);
    let out = '', pos = 0;
    for (const [s, e] of marks) { if (s < pos) continue; out += escHtml(text.slice(pos, s)) + '<mark>' + escHtml(text.slice(s, e)) + '</mark>'; pos = e; }
    return out + escHtml(text.slice(pos));
  }
  function snippet(text, terms) {
    const n = norm(text);
    let at = -1;
    for (const t of terms) { at = n.indexOf(t); if (at >= 0) break; }
    if (at < 0) return text.slice(0, 140) + (text.length > 140 ? '…' : '');
    const start = Math.max(0, at - 60);
    return (start ? '…' : '') + text.slice(start, start + 170) + (start + 170 < text.length ? '…' : '');
  }
  function runSearch() {
    const q = norm(input.value.trim());
    if (!q || !index) { results.innerHTML = ''; hits = []; return; }
    const terms = q.split(/\s+/).filter(Boolean);
    hits = index.map((e) => {
      let score = 0;
      for (const t of terms) {
        const inH = e._h.includes(t), inP = e._p.includes(t), inX = e._x.includes(t);
        if (!inH && !inP && !inX) return null;
        score += (inH ? 12 : 0) + (inP ? 4 : 0) + (inX ? Math.min(6, e._x.split(t).length - 1) : 0);
        if (e._h.startsWith(t)) score += 6;
      }
      return { e, score };
    }).filter(Boolean).sort((a, b) => b.score - a.score).slice(0, 20);
    sel = 0;
    results.innerHTML = hits.length ? hits.map(({ e }, i) => `<li role="option" aria-selected="${i === 0}"><a href="${e.u}">
        <span class="search__where">${e.n ? `módulo ${e.n} · ` : ''}${escHtml(e.p)}</span>
        <span class="search__heading">${highlight(e.h, terms)}</span>
        <span class="search__snippet">${highlight(snippet(e.x, terms), terms)}</span></a></li>`).join('')
      : `<li class="search__empty">No hay resultados para “${escHtml(input.value.trim())}”. Prueba con otro término, por ejemplo <em>state</em> o <em>módulo</em>.</li>`;
  }
  function moveSel(d) {
    const items = $$('li[role="option"]', results);
    if (!items.length) return;
    sel = (sel + d + items.length) % items.length;
    items.forEach((li, i) => li.setAttribute('aria-selected', String(i === sel)));
    items[sel].scrollIntoView({ block: 'nearest' });
  }
  async function openSearch() {
    if (!dlg.open) dlg.showModal();
    input.select();
    if (!index) {
      const data = await fetch('/search-index.json').then((r) => r.json()).catch(() => []);
      index = data.map((e) => ({ ...e, _h: norm(e.h), _p: norm(e.p), _x: norm(e.x) }));
      runSearch();
    }
  }
  $$('[data-search-open]').forEach((b) => b.addEventListener('click', openSearch));
  input.addEventListener('input', runSearch);
  input.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowDown') { e.preventDefault(); moveSel(1); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); moveSel(-1); }
    else if (e.key === 'Enter') { const a = $$('li[role="option"] a', results)[sel]; if (a) { e.preventDefault(); location.href = a.href; dlg.close(); } }
  });
  dlg.addEventListener('click', (e) => { if (e.target === dlg) dlg.close(); });
  results.addEventListener('click', (e) => { if (e.target.closest('a')) dlg.close(); });

  // ------------------------------------------------------------ atajos de teclado
  document.addEventListener('keydown', (e) => {
    const typing = /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName) || e.target.isContentEditable;
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); openSearch(); }
    else if (e.key === '/' && !typing) { e.preventDefault(); openSearch(); }
    else if (e.ctrlKey && (e.key === '`' || e.code === 'Backquote')) { e.preventDefault(); setTerminal(term.hidden); }
  });
})();
