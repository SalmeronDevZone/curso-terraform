// Plantillas HTML del curso. Funciones puras: datos → string.
import { esc } from './lib.mjs';

const ICON = {
  menu: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h10"/></svg>',
  search: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6.5"/><path d="m20 20-4.2-4.2"/></svg>',
  terminal: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="4.5" width="18" height="15" rx="2.5"/><path d="m7.5 9.5 3 2.5-3 2.5M12.5 15h4"/></svg>',
  theme: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 0 0 16z" class="fill"/></svg>',
  close: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 6 12 12M18 6 6 18"/></svg>',
  external: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M14 5h5v5M19 5l-8 8M17 14v4a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1h4"/></svg>',
  arrowL: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M19 12H5m6-6-6 6 6 6"/></svg>',
  arrowR: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14m-6-6 6 6-6 6"/></svg>',
};

const stageOf = (site, id) => site.course.stages.find((s) => s.id === id);
const totalMinutes = (mods) => mods.reduce((a, m) => a + (Number(m.duration) || 0), 0);
const fmtDuration = (min) => (min >= 60 ? `${Math.floor(min / 60)} h${min % 60 ? ` ${min % 60} min` : ''}` : `${min} min`);

// ---------------------------------------------------------------- layout
function layout(site, { title, description, body, bodyClass = '' }) {
  const fullTitle = title ? `${title} · ${site.course.title}` : site.course.title;
  return `<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(fullTitle)}</title>
<meta name="description" content="${esc(description || site.course.description)}">
<meta name="color-scheme" content="light dark">
<link rel="icon" href="/assets/img/favicon.svg" type="image/svg+xml">
<link rel="preload" href="/assets/fonts/archivo-latin-800-normal.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="/assets/fonts/source-serif-4-latin-400-normal.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/assets/css/site.css">
<script>(function(){try{var q=new URLSearchParams(location.search).get('theme');var s=localStorage.getItem('tfcurso:theme');try{s=JSON.parse(s)}catch(e){}var t=q||s;if(t!=='dark'&&t!=='light')t=matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light';document.documentElement.dataset.theme=t;}catch(e){document.documentElement.dataset.theme='light';}})();</script>
</head>
<body class="${bodyClass}">
<a class="skip" href="#main">Saltar al contenido</a>
${topbar(site)}
${body}
${searchDialog()}
${terminalDrawer()}
<div class="toast" role="status" aria-live="polite" hidden></div>
<script src="/assets/js/app.js" defer></script>
</body>
</html>`;
}

function topbar(site) {
  return `<header class="topbar">
  <button class="icon-btn topbar__menu" type="button" data-sidebar-toggle aria-controls="sidebar" aria-expanded="false" aria-label="Mostrar módulos">${ICON.menu}</button>
  <a class="brand" href="/" aria-label="Inicio del curso">
    <span class="brand__mark" aria-hidden="true">tf</span>
    <span class="brand__name">cero <span class="brand__arrow">→</span> héroe</span>
  </a>
  <button class="search-trigger" type="button" data-search-open>${ICON.search}<span>Buscar en el curso</span><kbd>Ctrl K</kbd></button>
  <nav class="topbar__nav" aria-label="Secciones">
    <a href="/#temario">Temario</a>
    <a href="/anexos/chuleta/">Chuleta</a>
    <a href="/anexos/glosario/">Glosario</a>
  </nav>
  <button class="term-toggle" type="button" data-terminal-toggle aria-controls="terminal" aria-expanded="false">${ICON.terminal}<span>Terminal</span></button>
  <button class="icon-btn" type="button" data-theme-toggle aria-label="Cambiar entre tema claro y oscuro">${ICON.theme}</button>
</header>`;
}

function searchDialog() {
  return `<dialog class="search" id="search" aria-label="Buscar en el curso">
  <div class="search__box">
    ${ICON.search}
    <input class="search__input" type="search" placeholder="Busca un concepto: for_each, backend, moved…" autocomplete="off" spellcheck="false" aria-label="Texto a buscar">
    <kbd>Esc</kbd>
  </div>
  <ul class="search__results" role="listbox" aria-label="Resultados"></ul>
  <p class="search__hint">Usa ↑ ↓ para moverte y Enter para abrir.</p>
</dialog>`;
}

function terminalDrawer() {
  return `<aside class="terminal" id="terminal" aria-label="Terminal del laboratorio" hidden>
  <div class="terminal__bar">
    <span class="terminal__status" aria-hidden="true"></span>
    <span class="terminal__title">lab <span>·</span> bash</span>
    <a class="icon-btn" href="/terminal/" target="_blank" rel="noopener" aria-label="Abrir la terminal en una pestaña nueva" title="Abrir en una pestaña nueva">${ICON.external}</a>
    <button class="icon-btn" type="button" data-terminal-close aria-label="Cerrar la terminal" title="Cerrar (Ctrl+\`)">${ICON.close}</button>
  </div>
  <div class="terminal__resize" data-terminal-resize aria-hidden="true"></div>
  <iframe class="terminal__frame" title="Terminal del laboratorio" data-src="/terminal/"></iframe>
</aside>`;
}

// ---------------------------------------------------------------- navegación
function sidebar(site, currentSlug) {
  const stages = site.course.stages.map((st, si) => {
    const mods = site.modules.filter((m) => m.stage === st.id);
    return `<div class="nav__stage">
      <p class="nav__stage-title"><span class="nav__comment"># ${si + 1}</span> ${esc(st.title)}</p>
      <ol class="nav__list">${mods.map((m) => `
        <li><a class="nav__item${m.slug === currentSlug ? ' is-current' : ''}" href="${m.url}" data-slug="${m.slug}"${m.slug === currentSlug ? ' aria-current="page"' : ''}>
          <span class="sym" aria-hidden="true"></span><span class="nav__num">${m.num}</span><span class="nav__title">${esc(m.short || m.title)}</span>
        </a></li>`).join('')}
      </ol>
    </div>`;
  }).join('');
  const annexes = `<div class="nav__stage">
      <p class="nav__stage-title"><span class="nav__comment">#</span> Anexos</p>
      <ul class="nav__list nav__list--annex">${site.annexes.map((a) => `
        <li><a class="nav__item${a.slug === currentSlug ? ' is-current' : ''}" href="${a.url}"${a.slug === currentSlug ? ' aria-current="page"' : ''}><span class="nav__title">${esc(a.title)}</span></a></li>`).join('')}
      </ul>
    </div>`;
  return `<aside class="sidebar" id="sidebar" aria-label="Módulos del curso">
    <div class="sidebar__state" data-state-mini>
      <p class="sidebar__file">terraform.tfstate</p>
      <div class="cells" aria-hidden="true">${site.modules.map((m) => `<span data-slug="${m.slug}"></span>`).join('')}</div>
      <p class="sidebar__count"><span data-applied-count>0</span> de ${site.modules.length} módulos completados</p>
    </div>
    <nav class="nav">${stages}${annexes}</nav>
  </aside>`;
}

function tocBlock(toc) {
  const items = toc.filter((t) => t.level <= 3);
  if (!items.length) return '<aside class="toc"></aside>';
  return `<aside class="toc" aria-label="En esta página">
    <p class="toc__title">En esta página</p>
    <ol class="toc__list">${items.map((t) => `<li class="toc__l${t.level}"><a href="#${t.slug}" data-toc="${t.slug}">${esc(t.title.replace(/\s*#$/, ''))}</a></li>`).join('')}</ol>
  </aside>`;
}

// ---------------------------------------------------------------- lección
export function renderLesson(site, m, prev, next) {
  const stage = stageOf(site, m.stage);
  const stageIdx = site.course.stages.indexOf(stage) + 1;
  const objectives = (m.objectives || []).map((o) => `<li>${esc(o)}</li>`).join('');
  const meta = [
    `<div><dt>Duración</dt><dd>${fmtDuration(Number(m.duration) || 0)}</dd></div>`,
    m.lab ? `<div><dt>Laboratorio</dt><dd><code>labs/${esc(m.lab)}</code></dd></div>` : `<div><dt>Laboratorio</dt><dd>Sin laboratorio</dd></div>`,
    `<div><dt>Etapa</dt><dd>${stageIdx}. ${esc(stage.title)}</dd></div>`,
  ].join('');

  const pager = `<nav class="pager" aria-label="Módulos anterior y siguiente">
    ${prev ? `<a class="pager__link pager__link--prev" href="${prev.url}"><span class="pager__dir">${ICON.arrowL} Anterior</span><span class="pager__title">${prev.num} · ${esc(prev.title)}</span></a>` : '<span></span>'}
    ${next ? `<a class="pager__link pager__link--next" href="${next.url}"><span class="pager__dir">Siguiente ${ICON.arrowR}</span><span class="pager__title">${next.num} · ${esc(next.title)}</span></a>` : `<a class="pager__link pager__link--next" href="/anexos/certificacion/"><span class="pager__dir">Y ahora ${ICON.arrowR}</span><span class="pager__title">Prepara la certificación</span></a>`}
  </nav>`;

  const apply = `<section class="apply" data-apply="${m.slug}" aria-labelledby="apply-title">
    <p class="apply__cmd"><span class="c-prompt">$</span> terraform apply -target=${esc(m.address)}</p>
    <h2 class="apply__title" id="apply-title">¿Has terminado el módulo ${m.num}?</h2>
    <p class="apply__text">Márcalo como completado para registrar tu progreso. Se guarda en este navegador y puedes deshacerlo cuando quieras.</p>
    <div class="apply__actions">
      <button class="btn btn--primary" type="button" data-apply-toggle>Marcar como completado</button>
      <output class="apply__out" aria-live="polite"></output>
    </div>
  </section>`;

  const body = `<div class="shell">
  ${sidebar(site, m.slug)}
  <main class="page" id="main" tabindex="-1">
    <article class="lesson" data-module="${m.slug}" style="--mod:'${m.num}'">
      <header class="lesson__head">
        <p class="eyebrow"><span class="eyebrow__strong">módulo ${m.num}</span><span class="eyebrow__sep">/</span>${esc(stage.title.toLowerCase())}<span class="eyebrow__sep">/</span><code>${esc(m.address)}</code></p>
        <h1 class="lesson__title">${esc(m.title)}</h1>
        ${m.summary ? `<p class="lesson__summary">${esc(m.summary)}</p>` : ''}
        <dl class="lesson__meta">${meta}</dl>
        ${objectives ? `<div class="objectives"><p class="objectives__title">Al terminar este módulo sabrás</p><ul>${objectives}</ul></div>` : ''}
      </header>
      <div class="prose">${m.html}</div>
      ${apply}
      ${pager}
    </article>
  </main>
  ${tocBlock(m.toc)}
</div>`;
  return layout(site, { title: `${m.num} · ${m.title}`, description: m.summary, body, bodyClass: 'is-lesson' });
}

// ---------------------------------------------------------------- anexo
export function renderAnnex(site, a) {
  const body = `<div class="shell">
  ${sidebar(site, a.slug)}
  <main class="page" id="main" tabindex="-1">
    <article class="lesson lesson--annex">
      <header class="lesson__head">
        <p class="eyebrow"><span class="eyebrow__strong">anexo</span><span class="eyebrow__sep">/</span>referencia</p>
        <h1 class="lesson__title">${esc(a.title)}</h1>
        ${a.summary ? `<p class="lesson__summary">${esc(a.summary)}</p>` : ''}
      </header>
      <div class="prose">${a.html}</div>
    </article>
  </main>
  ${tocBlock(a.toc)}
</div>`;
  return layout(site, { title: a.title, description: a.summary, body, bodyClass: 'is-lesson is-annex' });
}

// ---------------------------------------------------------------- portada
function heroPlan(site) {
  const width = Math.max(...site.modules.map((m) => m.address.length)) + 2;
  const lines = site.modules.map((m) => {
    const pad = ' '.repeat(Math.max(1, width - m.address.length));
    return `<a class="plan-line" href="${m.url}" data-slug="${m.slug}"><span class="pl-sym">+</span> <span class="pl-addr">${esc(m.address)}</span>${pad}<span class="pl-cmt"># ${esc(m.short || m.title)}</span></a>`;
  }).join(''); // cada .plan-line es display:block: un salto de línea extra duplicaría el interlineado
  return `<div class="term term--hero" aria-label="El temario del curso, presentado como la salida de terraform plan">
    <div class="term__bar"><span class="term__dots" aria-hidden="true"><i></i><i></i><i></i></span><span class="term__title">~/curso-terraform</span></div>
    <pre class="term__body" data-hero-plan><span class="t-line t-cmd"><span class="c-prompt">$</span> <span data-typed>terraform plan -out=heroe.tfplan</span></span><span class="t-line t-dim">Terraform will perform the following actions:</span><span class="t-lines">${lines}</span><span class="t-line t-summary" data-plan-summary>Plan: <b>${site.modules.length} to add</b>, 0 to change, 0 to destroy.</span></pre>
  </div>`;
}

function syllabus(site) {
  return site.course.stages.map((st, si) => {
    const mods = site.modules.filter((m) => m.stage === st.id);
    return `<section class="stage" aria-labelledby="etapa-${st.id}">
      <header class="stage__head">
        <p class="stage__eyebrow">etapa ${si + 1} de ${site.course.stages.length} · ${fmtDuration(totalMinutes(mods))}</p>
        <h3 class="stage__title" id="etapa-${st.id}">${esc(st.title)}</h3>
        <p class="stage__summary">${esc(st.summary)}</p>
      </header>
      <ol class="rail">${mods.map((m) => `
        <li class="rail__item" data-slug="${m.slug}">
          <a class="rail__link" href="${m.url}">
            <span class="sym" aria-hidden="true"></span>
            <span class="rail__num">${m.num}</span>
            <span class="rail__text"><span class="rail__title">${esc(m.title)}</span><span class="rail__summary">${esc(m.summary || '')}</span></span>
            <span class="rail__meta">${fmtDuration(Number(m.duration) || 0)}${m.lab ? '<span class="tag">lab</span>' : ''}</span>
          </a>
        </li>`).join('')}
      </ol>
    </section>`;
  }).join('');
}

function envDiagram() {
  return `<svg class="env-diagram" viewBox="0 0 960 420" role="img" aria-labelledby="env-d-title env-d-desc">
  <title id="env-d-title">Arquitectura del laboratorio</title>
  <desc id="env-d-desc">Tu navegador abre la web del curso en localhost:8080. La web sirve la teoría y reenvía /terminal al contenedor lab, que tiene Terraform. El lab habla con Moto, un AWS simulado, y con el Docker de tu equipo a través de su socket. La carpeta ./labs de tu equipo está montada dentro del lab.</desc>
  <defs><marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 10 5 0 10z" class="dg-head"/></marker></defs>
  <rect x="262" y="16" width="684" height="290" rx="18" class="dg-frame"/>
  <text x="286" y="44" class="dg-frame-label">docker compose · curso-terraform</text>

  <g><rect x="16" y="66" width="200" height="88" rx="12" class="dg-box dg-box--you"/><text x="36" y="102" class="dg-title">Tu navegador</text><text x="36" y="128" class="dg-sub">localhost:8080</text></g>
  <g><rect x="16" y="226" width="200" height="88" rx="12" class="dg-box dg-box--you"/><text x="36" y="262" class="dg-title">Tu editor</text><text x="36" y="288" class="dg-sub">carpeta ./labs</text></g>

  <g><rect x="290" y="66" width="190" height="88" rx="12" class="dg-box"/><text x="310" y="102" class="dg-title">web</text><text x="310" y="128" class="dg-sub">nginx · teoría</text></g>
  <g><rect x="530" y="66" width="190" height="88" rx="12" class="dg-box dg-box--accent"/><text x="550" y="102" class="dg-title">lab</text><text x="550" y="128" class="dg-sub">terraform · terminal</text></g>
  <g><rect x="760" y="66" width="166" height="88" rx="12" class="dg-box"/><text x="780" y="102" class="dg-title">moto</text><text x="780" y="128" class="dg-sub">AWS simulado</text></g>
  <g><rect x="530" y="214" width="150" height="70" rx="12" class="dg-box dg-box--soft"/><text x="548" y="244" class="dg-title dg-title--sm">/workspace/labs</text><text x="548" y="266" class="dg-sub">volumen</text></g>
  <g><rect x="530" y="340" width="396" height="66" rx="12" class="dg-box dg-box--host"/><text x="550" y="369" class="dg-title dg-title--sm">Docker de tu equipo</text><text x="550" y="391" class="dg-sub">contenedores que crean tus labs</text></g>

  <path d="M216 110H286" class="dg-arrow" marker-end="url(#arr)"/>
  <path d="M480 110H526" class="dg-arrow" marker-end="url(#arr)"/><text x="482" y="98" class="dg-label">/terminal</text>
  <path d="M720 110H756" class="dg-arrow" marker-end="url(#arr)"/><text x="722" y="98" class="dg-label">API</text>
  <path d="M600 154V210" class="dg-arrow" marker-end="url(#arr)"/>
  <path d="M216 270H526" class="dg-arrow dg-arrow--dash" marker-end="url(#arr)" marker-start="url(#arr)"/><text x="300" y="258" class="dg-label">misma carpeta</text>
  <path d="M700 154V336" class="dg-arrow" marker-end="url(#arr)"/><text x="710" y="250" class="dg-label">docker.sock</text>
</svg>`;
}

export function renderHome(site) {
  const { course, modules } = site;
  const first = modules[0];
  const labs = modules.filter((m) => m.lab).length;
  const body = `<main class="home" id="main" tabindex="-1">
  <section class="hero">
    <div class="hero__copy">
      <p class="eyebrow">curso práctico · terraform ${esc(course.terraformVersion)} · en español</p>
      <h1 class="hero__title">De tu primer <span class="hero__code">init</span> a infraestructura de producción.</h1>
      <p class="hero__lead">${esc(course.lead)}</p>
      <div class="hero__cta">
        <a class="btn btn--primary btn--lg" href="${first.url}" data-continue>Empezar el curso ${ICON.arrowR}</a>
        <button class="btn btn--ghost btn--lg" type="button" data-terminal-open>${ICON.terminal} Abrir la terminal</button>
      </div>
      <ul class="hero__facts"><li>${modules.length} módulos</li><li>${labs} laboratorios</li><li>${fmtDuration(totalMinutes(modules))}</li><li>0 € de nube</li></ul>
    </div>
    ${heroPlan(site)}
  </section>

  <section class="state-strip" aria-label="Tu progreso">
    <div class="state-strip__inner">
      <p class="state-strip__file">terraform.tfstate</p>
      <div class="cells cells--lg" aria-hidden="true">${modules.map((m) => `<span data-slug="${m.slug}" title="${m.num} · ${esc(m.title)}"></span>`).join('')}</div>
      <p class="state-strip__text"><strong data-applied-count>0</strong> de ${modules.length} módulos completados<span data-applied-pct></span></p>
      <a class="state-strip__next" href="${first.url}" data-continue-link>Empezar por el módulo 00 ${ICON.arrowR}</a>
      <button class="state-strip__reset" type="button" data-progress-reset>Borrar progreso</button>
    </div>
  </section>

  <section class="syllabus" id="temario" aria-labelledby="temario-title">
    <div class="section-head">
      <p class="eyebrow">temario</p>
      <h2 id="temario-title">Cinco etapas, un recorrido.</h2>
      <p>Cada módulo se apoya en el anterior, como los recursos de un grafo de dependencias. Empieza por el principio aunque ya hayas usado Terraform: los primeros módulos fijan el vocabulario que usa el resto del curso.</p>
    </div>
    <div class="legend" aria-label="Leyenda de estados">
      <span><span class="sym sym--pending" aria-hidden="true"></span>pendiente</span>
      <span><span class="sym sym--visited" aria-hidden="true"></span>empezado</span>
      <span><span class="sym sym--applied" aria-hidden="true"></span>completado</span>
    </div>
    ${syllabus(site)}
    <section class="stage stage--annex" aria-labelledby="etapa-anexos">
      <header class="stage__head">
        <p class="stage__eyebrow">referencia</p>
        <h3 class="stage__title" id="etapa-anexos">Anexos</h3>
        <p class="stage__summary">Para consultar mientras trabajas.</p>
      </header>
      <ul class="annex-list">${site.annexes.map((a) => `<li><a href="${a.url}"><span class="annex-list__title">${esc(a.title)}</span><span class="annex-list__summary">${esc(a.summary || '')}</span></a></li>`).join('')}</ul>
    </section>
  </section>

  <section class="env" aria-labelledby="env-title">
    <div class="section-head">
      <p class="eyebrow">el laboratorio</p>
      <h2 id="env-title">Todo corre en tu equipo.</h2>
      <p>El curso trae su propio laboratorio: un contenedor con Terraform y las herramientas del oficio, un AWS simulado con Moto y acceso al Docker de tu equipo para desplegar contenedores reales. No necesitas cuenta en la nube y nada genera costes.</p>
    </div>
    <figure class="env__figure">${envDiagram()}</figure>
    <div class="env__grid">
      <div class="env__card">
        <h3>Arranca el curso</h3>
        <figure class="code code--console"><figcaption class="code__bar"><span class="code__lang">Terminal</span><button class="code__copy" type="button" data-copy="docker compose up -d --build" aria-label="Copiar código">Copiar</button></figcaption><pre class="code__pre"><code><span class="line c-cmd"><span class="c-prompt">$ </span>docker compose up -d --build</span>
<span class="line c-out pl-add"> ✔ Container curso-terraform-moto-1  Started</span>
<span class="line c-out pl-add"> ✔ Container curso-terraform-lab-1   Started</span>
<span class="line c-out pl-add"> ✔ Container curso-terraform-web-1   Started</span></code></pre></figure>
        <p>Después abre <a href="http://localhost:8080">localhost:8080</a>. La terminal del laboratorio está siempre a mano con el botón <strong>Terminal</strong> o con <kbd>Ctrl</kbd> + <kbd>\`</kbd>.</p>
      </div>
      <div class="env__card">
        <h3>Lo que trae el laboratorio</h3>
        <ul class="tools">
          <li><code>terraform</code><span>${esc(course.terraformVersion)}, la protagonista</span></li>
          <li><code>tofu</code><span>OpenTofu, para compararlo</span></li>
          <li><code>tflint</code><span>linter de configuraciones</span></li>
          <li><code>trivy</code><span>análisis de seguridad</span></li>
          <li><code>terraform-docs</code><span>documentación de módulos</span></li>
          <li><code>aws</code> · <code>docker</code><span>para comprobar lo desplegado</span></li>
        </ul>
      </div>
    </div>
  </section>

  <section class="method" aria-labelledby="method-title">
    <div class="section-head">
      <p class="eyebrow">método</p>
      <h2 id="method-title">Así funciona cada módulo.</h2>
    </div>
    <ol class="steps">
      <li><span class="steps__cmd">read</span><h3>Teoría</h3><p>Qué es cada pieza, por qué existe y cómo se comporta, con diagramas y código comentado.</p></li>
      <li><span class="steps__cmd">init</span><h3>Laboratorio</h3><p>Ejercicios guiados que ejecutas en la terminal integrada, con retos y su solución.</p></li>
      <li><span class="steps__cmd">validate</span><h3>Autoevaluación</h3><p>Preguntas al estilo de la certificación, con la explicación de cada respuesta.</p></li>
      <li><span class="steps__cmd">apply</span><h3>Completado</h3><p>Marcas el módulo y tu progreso queda guardado en este navegador.</p></li>
    </ol>
  </section>
</main>
${footer(site)}`;
  return layout(site, { title: '', body, bodyClass: 'is-home' });
}

function footer(site) {
  return `<footer class="footer">
  <p><span class="brand__mark brand__mark--sm" aria-hidden="true">tf</span> ${esc(site.course.title)}</p>
  <p class="footer__legal">Curso independiente. Terraform es una marca de HashiCorp; OpenTofu es un proyecto de la Linux Foundation.</p>
</footer>`;
}

export function renderNotFound(site) {
  const body = `<main class="notfound" id="main" tabindex="-1">
  <div class="term">
    <div class="term__bar"><span class="term__dots" aria-hidden="true"><i></i><i></i><i></i></span><span class="term__title">404</span></div>
    <pre class="term__body"><span class="t-line pl-error">╷</span><span class="t-line pl-error">│ Error: Reference to undeclared page</span><span class="t-line pl-error">│</span><span class="t-line pl-error">│ La dirección que has abierto no existe en este curso.</span><span class="t-line pl-error">╵</span></pre>
  </div>
  <p><a class="btn btn--primary" href="/">Volver al índice del curso</a></p>
</main>`;
  return layout(site, { title: 'Página no encontrada', body, bodyClass: 'is-404' });
}
