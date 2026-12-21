// ---------------------------------------------------------------------------
//  Generador estático del curso de Terraform
//  content/*.md  →  dist/ (HTML + CSS + JS + índice de búsqueda)
// ---------------------------------------------------------------------------
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import crypto from 'node:crypto';
import matter from 'gray-matter';
import MarkdownIt from 'markdown-it';
import anchor from 'markdown-it-anchor';
import container from 'markdown-it-container';
import { createHighlighter } from 'shiki';
import mermaid from 'mermaid';
import { renderHome, renderLesson, renderAnnex, renderNotFound } from './templates.mjs';
import { shikiTheme } from './shiki-theme.mjs';
import { slugify, esc } from './lib.mjs';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const CONTENT = path.resolve(process.env.CONTENT_DIR || path.join(ROOT, '..', 'content'));
const DIST = path.join(ROOT, 'dist');

// ---------------------------------------------------------------- utilidades
const hash = (s) => crypto.createHash('sha1').update(s).digest('hex').slice(0, 10);

async function copyDir(src, dst) {
  await fs.mkdir(dst, { recursive: true });
  for (const e of await fs.readdir(src, { withFileTypes: true })) {
    const s = path.join(src, e.name), d = path.join(dst, e.name);
    e.isDirectory() ? await copyDir(s, d) : await fs.copyFile(s, d);
  }
}

// ---------------------------------------------------------------- resaltado
const LANGS = ['hcl', 'terraform', 'bash', 'shellscript', 'json', 'yaml', 'dockerfile', 'powershell', 'diff', 'ini', 'markdown', 'python', 'go'];
const LANG_ALIAS = { tf: 'terraform', tfvars: 'terraform', sh: 'bash', shell: 'bash', yml: 'yaml', ps: 'powershell', ps1: 'powershell' };
const LANG_LABEL = {
  terraform: 'HCL', hcl: 'HCL', bash: 'Bash', json: 'JSON', yaml: 'YAML', dockerfile: 'Dockerfile',
  powershell: 'PowerShell', diff: 'Diff', ini: 'INI', markdown: 'Markdown', python: 'Python', go: 'Go',
  rego: 'Rego', console: 'Terminal', plan: 'terraform plan', tree: 'Estructura', text: 'Texto',
};

const highlighter = await createHighlighter({ themes: [shikiTheme], langs: LANGS });

function parseInfo(info) {
  const m = info.match(/^(\S*)\s*(.*)$/);
  const lang = (m?.[1] || 'text').toLowerCase();
  const attrs = {};
  (m?.[2] || '').replace(/(\w+)="([^"]*)"/g, (_, k, v) => { attrs[k] = v; return ''; });
  return { lang: LANG_ALIAS[lang] || lang, attrs };
}

// Salida de terraform plan/apply: colorea por el símbolo inicial de cada línea.
function renderPlanLines(code) {
  return code.replace(/\n$/, '').split('\n').map((line) => {
    const t = line.trimStart();
    let cls = 'pl-out';
    if (/^(\+|<=)/.test(t)) cls = 'pl-add';
    else if (/^-\/\+|^\+\/-/.test(t)) cls = 'pl-replace';
    else if (/^~/.test(t)) cls = 'pl-change';
    else if (/^-/.test(t)) cls = 'pl-destroy';
    else if (/^#/.test(t)) cls = 'pl-comment';
    else if (/^(Plan:|Apply complete|Destroy complete|No changes|Changes to Outputs|Outputs:)/.test(t)) cls = 'pl-summary';
    else if (/^(Error|│ Error|╷|╵|│)/.test(t)) cls = 'pl-error';
    else if (/^(Warning|│ Warning)/.test(t)) cls = 'pl-warn';
    return `<span class="line ${cls}">${esc(line) || ' '}</span>`;
  }).join('\n');
}

// Sesión de terminal: líneas con "$ " son comandos; el resto, salida.
function renderConsole(code) {
  return code.replace(/\n$/, '').split('\n').map((line) => {
    if (/^\$ /.test(line)) return `<span class="line c-cmd"><span class="c-prompt" aria-hidden="true">$ </span>${esc(line.slice(2))}</span>`;
    if (/^#/.test(line)) return `<span class="line c-comment">${esc(line)}</span>`;
    const t = line.trimStart();
    let cls = 'c-out';
    if (/^\+\s/.test(t)) cls += ' pl-add';
    else if (/^~\s/.test(t)) cls += ' pl-change';
    else if (/^-\s+(resource|data|module|"|\w+\s+=)/.test(t)) cls += ' pl-destroy';
    else if (/^(Plan:|Apply complete|Destroy complete|No changes|Success!|Terraform has been successfully)/.test(t)) cls += ' pl-summary';
    else if (/^(Error|│ Error)/.test(t)) cls += ' pl-error';
    return `<span class="line ${cls}">${esc(line) || ' '}</span>`;
  }).join('\n');
}

function codeFigure({ lang, attrs, inner, copy }) {
  const label = LANG_LABEL[lang] || lang.toUpperCase();
  const title = attrs.title ? `<span class="code__title">${esc(attrs.title)}</span>` : '';
  return `<figure class="code code--${esc(lang)}">` +
    `<figcaption class="code__bar">${title}<span class="code__lang">${esc(label)}</span>` +
    `<button class="code__copy" type="button" data-copy="${esc(copy)}" aria-label="Copiar código">Copiar</button></figcaption>` +
    `<pre class="code__pre" tabindex="0"><code>${inner}</code></pre></figure>`;
}

// ---------------------------------------------------------------- quiz
function renderQuiz(src, md) {
  const blocks = src.trim().split(/\n\s*\n/);
  const items = blocks.map((b, qi) => {
    let prompt = '', why = '', opts = [], answer = -1;
    for (const raw of b.split('\n')) {
      const line = raw.trim();
      if (line.startsWith('? ')) prompt += (prompt ? ' ' : '') + line.slice(2);
      else if (line.startsWith('+ ')) { answer = opts.length; opts.push(line.slice(2)); }
      else if (line.startsWith('- ')) opts.push(line.slice(2));
      else if (line.startsWith('> ')) why += (why ? ' ' : '') + line.slice(2);
    }
    if (answer < 0) throw new Error(`Pregunta sin respuesta correcta: ${prompt}`);
    const name = `q${qi}`;
    return `<li class="quiz__q" data-answer="${answer}">` +
      `<p class="quiz__prompt">${md.renderInline(prompt)}</p>` +
      `<div class="quiz__opts" role="radiogroup">` +
      opts.map((o, oi) => `<label class="quiz__opt"><input type="radio" name="${name}" value="${oi}"><span>${md.renderInline(o)}</span></label>`).join('') +
      `</div><p class="quiz__why" hidden>${md.renderInline(why)}</p></li>`;
  });
  return `<section class="quiz" data-quiz data-total="${items.length}" aria-labelledby="autoevaluacion">` +
    `<div class="quiz__head"><span class="eyebrow">autoevaluación · ${items.length} preguntas</span>` +
    `<h2 id="autoevaluacion" class="quiz__title">Comprueba lo aprendido</h2></div>` +
    `<ol class="quiz__list">${items.join('')}</ol>` +
    `<div class="quiz__foot"><button class="btn btn--primary" type="button" data-quiz-check>Comprobar respuestas</button>` +
    `<button class="btn btn--ghost" type="button" data-quiz-reset hidden>Volver a intentarlo</button>` +
    `<output class="quiz__score" aria-live="polite"></output></div></section>`;
}

// ---------------------------------------------------------------- mermaid
mermaid.initialize({ theme: 'base', themeVariables: { fontFamily: 'Archivo, sans-serif', fontSize: '15px' } });
const mermaidCache = new Map();
async function prerenderMermaid(src) {
  const re = /```mermaid\n([\s\S]*?)```/g;
  let m;
  while ((m = re.exec(src))) {
    const code = m[1];
    const key = hash(code);
    if (mermaidCache.has(key)) continue;
    let { svg } = await mermaid.render(`mmd-${key}`, code);
    // Tamaño natural del diagrama: se reduce como mucho hasta 560 px; si no cabe, hace scroll.
    const vb = svg.match(/viewBox="[\d.\-]+ [\d.\-]+ ([\d.]+) ([\d.]+)"/);
    if (vb) {
      const w = Math.round(Number(vb[1]));
      svg = svg.replace(/(<svg[^>]*?style="[^"]*?)max-width:[\d.]+px;/, '$1');
      svg = svg.replace(/^<svg([^>]*?) style="/, `<svg$1 style="width:${w}px;max-width:100%;min-width:${Math.min(w, 560)}px;`);
    }
    mermaidCache.set(key, svg);
  }
}

// ---------------------------------------------------------------- markdown
const CALLOUTS = {
  note: 'Nota', tip: 'Consejo', warning: 'Atención', danger: 'Peligro',
  lab: 'Laboratorio', exam: 'Para la certificación', challenge: 'Reto', deep: 'En profundidad',
};

function createMarkdown(state) {
  const md = new MarkdownIt({ html: true, linkify: true, typographer: true, quotes: '“”‘’' });
  // Los cuestionarios no admiten HTML: así "<nombre>" se muestra tal cual.
  const mdQuiz = new MarkdownIt({ html: false, linkify: false, typographer: true, quotes: '“”‘’' });

  md.use(anchor, {
    level: [2, 3],
    slugify,
    permalink: anchor.permalink.linkInsideHeader({ symbol: '#', placement: 'after', ariaHidden: true, class: 'h-anchor' }),
    callback: (token, { slug, title }) => {
      state.toc.push({ level: Number(token.tag.slice(1)), slug, title });
    },
  });

  for (const [type, label] of Object.entries(CALLOUTS)) {
    md.use(container, type, {
      render(tokens, idx) {
        const t = tokens[idx];
        if (t.nesting === 1) {
          const custom = t.info.trim().slice(type.length).trim();
          const title = custom || label;
          if (type === 'deep') {
            return `<details class="callout callout--deep"><summary class="callout__label"><span class="callout__kind">${label}</span>${custom ? ` · ${md.renderInline(custom)}` : ''}</summary><div class="callout__body">\n`;
          }
          return `<aside class="callout callout--${type}"><div class="callout__label"><span class="callout__kind">${label}</span>${custom ? `<span class="callout__title">${md.renderInline(title)}</span>` : ''}</div><div class="callout__body">\n`;
        }
        return type === 'deep' ? '</div></details>\n' : '</div></aside>\n';
      },
    });
  }
  md.use(container, 'solution', {
    render: (tokens, idx) => tokens[idx].nesting === 1
      ? `<details class="solution"><summary>Ver solución</summary><div class="solution__body">\n`
      : '</div></details>\n',
  });

  md.renderer.rules.fence = (tokens, idx) => {
    const token = tokens[idx];
    const { lang, attrs } = parseInfo(token.info.trim());
    const code = token.content;
    if (lang === 'mermaid') {
      const svg = mermaidCache.get(hash(code));
      const cap = attrs.caption ? `<figcaption>${esc(attrs.caption)}</figcaption>` : '';
      return `<figure class="diagram">${svg}${cap}</figure>`;
    }
    if (lang === 'quiz') { state.hasQuiz = true; return renderQuiz(code, mdQuiz); }
    if (lang === 'plan') return codeFigure({ lang, attrs, inner: renderPlanLines(code), copy: code });
    if (lang === 'console') {
      const cmds = code.split('\n').filter((l) => l.startsWith('$ ')).map((l) => l.slice(2)).join('\n');
      return codeFigure({ lang, attrs, inner: renderConsole(code), copy: cmds || code });
    }
    if (lang === 'tree' || lang === 'text' || !LANGS.includes(lang)) {
      return codeFigure({ lang, attrs, inner: esc(code.replace(/\n$/, '')), copy: code });
    }
    const html = highlighter.codeToHtml(code.replace(/\n$/, ''), { lang, theme: shikiTheme.name });
    const inner = html.replace(/^<pre[^>]*><code>/, '').replace(/<\/code><\/pre>$/, '');
    return codeFigure({ lang, attrs, inner, copy: code });
  };

  // Tablas envueltas para que hagan scroll horizontal en móvil.
  md.renderer.rules.table_open = () => '<div class="table-wrap"><table>';
  md.renderer.rules.table_close = () => '</table></div>';

  // Enlaces externos en pestaña nueva.
  const defaultLink = md.renderer.rules.link_open || ((t, i, o, e, s) => s.renderToken(t, i, o));
  md.renderer.rules.link_open = (tokens, idx, opts, env, self) => {
    const href = tokens[idx].attrGet('href') || '';
    if (/^https?:\/\//.test(href)) { tokens[idx].attrSet('target', '_blank'); tokens[idx].attrSet('rel', 'noopener'); }
    return defaultLink(tokens, idx, opts, env, self);
  };
  return md;
}

async function renderMarkdown(src) {
  await prerenderMermaid(src);
  const state = { toc: [], hasQuiz: false };
  const md = createMarkdown(state);
  const html = md.render(src);
  if (state.hasQuiz) state.toc.push({ level: 2, slug: 'autoevaluacion', title: 'Autoevaluación' });
  return { html, toc: state.toc };
}

// ---------------------------------------------------------------- búsqueda
function sectionsForSearch(html, page) {
  const out = [];
  const parts = html.split(/(?=<h[23][^>]*id=")/);
  for (const part of parts) {
    const hm = part.match(/^<h([23])[^>]*id="([^"]+)"[^>]*>([\s\S]*?)<\/h\1>/);
    // Fuera del índice: la barra de cada bloque de código (lenguaje y «Copiar») y los botones.
    const text = part.replace(/<h[23][\s\S]*?<\/h[23]>/, '').replace(/<svg[\s\S]*?<\/svg>/g, '')
      .replace(/<figcaption class="code__bar">[\s\S]*?<\/figcaption>/g, '').replace(/<button[\s\S]*?<\/button>/g, '')
      .replace(/<[^>]+>/g, ' ').replace(/&[a-z#0-9]+;/g, ' ').replace(/\s+/g, ' ').trim();
    const heading = hm ? hm[3].replace(/<[^>]+>/g, '').replace(/#$/, '').trim() : page.title;
    out.push({ p: page.title, n: page.num ?? '', h: heading, u: page.url + (hm ? `#${hm[2]}` : ''), x: text.slice(0, 1500) });
  }
  return out;
}

// ---------------------------------------------------------------- build
async function main() {
  const t0 = Date.now();
  const course = JSON.parse(await fs.readFile(path.join(CONTENT, 'course.json'), 'utf8'));

  // Módulos
  const modDir = path.join(CONTENT, 'modulos');
  const files = (await fs.readdir(modDir)).filter((f) => /^\d\d-.+\.md$/.test(f)).sort();
  const modules = [];
  for (const f of files) {
    const raw = (await fs.readFile(path.join(modDir, f), 'utf8')).replace(/\r\n/g, '\n');
    const { data, content } = matter(raw);
    const slug = f.replace(/\.md$/, '');
    const num = slug.slice(0, 2);
    modules.push({ ...data, slug, num, url: `/modulos/${slug}/`, address: `module.m${slug.replace(/-/g, '_')}`, content });
  }
  const stageIds = course.stages.map((s) => s.id);
  for (const m of modules) {
    if (!stageIds.includes(m.stage)) throw new Error(`${m.slug}: etapa desconocida "${m.stage}"`);
    for (const o of m.objectives || []) {
      if (typeof o !== 'string') {
        throw new Error(`${m.slug}: un objetivo no es texto (si contiene ": ", ponlo entre comillas): ${JSON.stringify(o)}`);
      }
    }
  }

  // Anexos
  const annexDir = path.join(CONTENT, 'anexos');
  const annexes = [];
  for (const a of course.annexes) {
    const raw = (await fs.readFile(path.join(annexDir, `${a}.md`), 'utf8')).replace(/\r\n/g, '\n');
    const { data, content } = matter(raw);
    annexes.push({ ...data, slug: a, url: `/anexos/${a}/`, content });
  }

  const site = { course, modules, annexes };
  await fs.rm(DIST, { recursive: true, force: true });
  await fs.mkdir(DIST, { recursive: true });
  const search = [];

  for (let i = 0; i < modules.length; i++) {
    const m = modules[i];
    const { html, toc } = await renderMarkdown(m.content);
    m.html = html; m.toc = toc;
    const page = renderLesson(site, m, modules[i - 1], modules[i + 1]);
    await fs.mkdir(path.join(DIST, 'modulos', m.slug), { recursive: true });
    await fs.writeFile(path.join(DIST, 'modulos', m.slug, 'index.html'), page);
    search.push(...sectionsForSearch(html, { title: m.title, num: m.num, url: m.url }));
  }
  for (const a of annexes) {
    const { html, toc } = await renderMarkdown(a.content);
    a.html = html; a.toc = toc;
    await fs.mkdir(path.join(DIST, 'anexos', a.slug), { recursive: true });
    await fs.writeFile(path.join(DIST, 'anexos', a.slug, 'index.html'), renderAnnex(site, a));
    search.push(...sectionsForSearch(html, { title: a.title, url: a.url }));
  }

  await fs.writeFile(path.join(DIST, 'index.html'), renderHome(site));
  await fs.writeFile(path.join(DIST, '404.html'), renderNotFound(site));
  await fs.writeFile(path.join(DIST, 'search-index.json'), JSON.stringify(search));
  await fs.writeFile(path.join(DIST, 'course.json'), JSON.stringify({
    modules: modules.map(({ slug, num, title, stage, url, address, duration }) => ({ slug, num, title, stage, url, address, duration })),
  }));

  // Recursos estáticos
  await copyDir(path.join(ROOT, 'assets'), path.join(DIST, 'assets'));
  const fontDir = path.join(DIST, 'assets', 'fonts');
  await fs.mkdir(fontDir, { recursive: true });
  const fonts = [
    ['archivo', ['500-normal', '700-normal', '800-normal']],
    ['source-serif-4', ['400-normal', '400-italic', '600-normal', '700-normal']],
    ['jetbrains-mono', ['400-normal', '500-normal', '700-normal']],
  ];
  for (const [fam, variants] of fonts) {
    for (const v of variants) {
      const file = `${fam}-latin-${v}.woff2`;
      await fs.copyFile(path.join(ROOT, 'node_modules', '@fontsource', fam, 'files', file), path.join(fontDir, file));
    }
  }

  console.log(`✓ ${modules.length} módulos, ${annexes.length} anexos, ${search.length} secciones indexadas, ${mermaidCache.size} diagramas — ${Date.now() - t0} ms`);
}

main().catch((err) => { console.error(err); process.exit(1); });
