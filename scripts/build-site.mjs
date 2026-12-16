// Builds the static official site into docs/. Copy lives in site-content.mjs.
// Usage: SITE_URL=https://example.com node scripts/build-site.mjs
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {content, repo, store, release} from './site-content.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = path.join(root, 'docs');
const base = (process.env.SITE_URL || 'https://clipbara.app').replace(/\/$/, '');
if (!base.startsWith('https://')) throw new Error('SITE_URL must use HTTPS');

const escape = v => String(v).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const plain = v => String(v).replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
const icons = {
  search: '<circle cx="10.5" cy="10.5" r="7"/><path d="m16 16 5 5"/>',
  history: '<path d="M3 11a9 9 0 1 1 2 7M3 5v6h6M12 7v5l3 2"/>',
  pin: '<path d="M15 3 21 9l-2.5.6-4.8 5 .3 4L5.5 10l4 .3 5-4.8L15 3ZM10 14l-7 7"/>',
  preview: '<rect x="2" y="4" width="20" height="16" rx="4"/><path d="M7 10V8h3m4 8h3v-2"/>',
  download: '<path d="M12 3v12m-5-5 5 5 5-5M4 15v3q0 2 2 2h12q2 0 2-2v-3"/>',
  store: '<rect x="2.2" y="2.2" width="19.6" height="19.6" rx="5"/><path d="m10.5 6.5 6.6 11.2M13.5 6.5 7 17.7m-1.4-3.5h12.8"/>',
  close: '<path d="m6 6 12 12M6 18 18 6"/>',
  mac: '<rect x="2" y="3" width="20" height="14" rx="3"/><path d="M12 17v4m-4 0h8"/>',
  lock: '<rect x="4" y="10" width="16" height="12" rx="3"/><path d="M7 10V7a5 5 0 0 1 10 0v3m-5 5v2"/>',
  code: '<path d="m7 7-5 5 5 5M17 7l5 5-5 5m-3-14-4 18"/>',
  queue: '<path d="m2 7 10-5 10 5-10 5L2 7Zm0 5 10 5 10-5M2 17l10 5 10-5"/>',
  pointer: '<path d="M8 8l13 5-5.5 2.5L13 21 8 8ZM4 4l1 1m4-3v2M2 9h2"/>',
  reset: '<path d="M3 11a9 9 0 1 1 2 7M3 5v6h6"/>',
  github: '<path stroke="none" fill="currentColor" d="M12 .8A11.5 11.5 0 0 0 8.36 23.2c.57.1.79-.25.79-.55v-2.17c-3.2.7-3.88-1.35-3.88-1.35-.52-1.33-1.28-1.68-1.28-1.68-1.04-.71.08-.7.08-.7 1.16.09 1.77 1.19 1.77 1.19 1.03 1.76 2.7 1.25 3.35.95.1-.75.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.69 0-1.26.45-2.29 1.18-3.1-.11-.3-.5-1.47.12-3.06 0 0 .97-.31 3.17 1.18a11.05 11.05 0 0 1 5.77 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.23 2.76.12 3.06a4.48 4.48 0 0 1 1.19 3.1c0 4.42-2.7 5.39-5.26 5.68.42.36.78 1.06.78 2.14v3.17c0 .31.21.66.8.55A11.5 11.5 0 0 0 12 .8Z"/>',

  copy: '<rect x="8" y="8" width="13" height="13" rx="2"/><path d="M16 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h3"/>',
  left: '<path d="m14 6-6 6 6 6"/>',
  right: '<path d="m10 6 6 6-6 6"/>'
};
const svg = name => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[name]}</svg>`;

function head(lang, t, security = false) {
  const page = security ? 'security' : '';
  const canonical = `${base}/${lang === 'ko' ? 'ko/' : ''}${page}`;
  const title = security ? `${t.securityTitle} | Clipbara` : t.title;
  const prefix = lang === 'ko' ? '../' : './';
  const schema = {'@context': 'https://schema.org', '@type': 'SoftwareApplication', name: 'Clipbara', url: `${base}/`, applicationCategory: 'UtilitiesApplication', operatingSystem: 'macOS 14 or later; iOS 26 or later', description: t.description, softwareHelp: `${repo}/issues`, sameAs: [repo, 'https://apps.apple.com/app/id6803537696']};
  const homeOnly = security ? '' : `<link rel="preload" href="${prefix}site-assets/panel-history${lang === 'ko' ? '-ko' : ''}.webp" as="image" fetchpriority="high"><script type="application/ld+json">${JSON.stringify(schema).replaceAll('<', '\\u003c')}</script>`;
  return `<!doctype html><html lang="${lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escape(title)}</title><meta name="description" content="${escape(t.description)}"><meta name="theme-color" content="#ffffff"><meta name="color-scheme" content="light"><link rel="canonical" href="${canonical}"><link rel="alternate" hreflang="en" href="${base}/${page}"><link rel="alternate" hreflang="ko" href="${base}/ko/${page}"><link rel="alternate" hreflang="x-default" href="${base}/${page}"><meta property="og:type" content="website"><meta property="og:site_name" content="Clipbara"><meta property="og:title" content="${escape(title)}"><meta property="og:description" content="${escape(t.description)}"><meta property="og:url" content="${canonical}"><meta property="og:image" content="${base}/site-assets/social.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="Clipbara clipboard manager on Mac and iPhone"><meta property="og:locale" content="${lang === 'ko' ? 'ko_KR' : 'en_US'}"><meta name="twitter:card" content="summary_large_image"><link rel="icon" type="image/png" href="${prefix}site-assets/favicon.png"><link rel="apple-touch-icon" href="${prefix}site-assets/apple-touch-icon.png"><link rel="stylesheet" href="${prefix}site.css"><script src="${prefix}site.js" defer></script>${homeOnly}</head>`;
}

function header(lang, t, security = false) {
  const a = lang === 'ko' ? '../site-assets/' : './site-assets/';
  const home = security ? './' : '';
  const other = `${lang === 'ko' ? '../' : './ko/'}${security ? 'security.html' : ''}`;
  return `<body class="${security ? 'official' : 'home'}"><a class="skip-link" href="#main">${t.skip}</a><header class="site-header"><div class="header-inner wrap"><a href="./" class="brand" aria-label="Clipbara ${lang === 'ko' ? '홈' : 'home'}"><img src="${a}icon.webp" width="36" height="36" alt="">Clipbara</a><nav class="main-nav" id="main-nav" aria-label="${lang === 'ko' ? '주 메뉴' : 'Main navigation'}"><a href="${home}#features">${t.features}</a><a href="${home}#iphone">iPhone</a><a href="${home}#privacy">${t.privacy}</a><a href="${home}#faq">${t.help}</a><a class="mobile-only" href="${repo}">GitHub Star</a><a class="mobile-only" href="${other}" lang="${lang === 'ko' ? 'en' : 'ko'}">${lang === 'ko' ? 'English' : '한국어'}</a></nav><div class="nav-end"><a class="source" href="${repo}" aria-label="Star on GitHub">${svg('github')}<span><span class="long">GitHub </span>Star</span></a><a class="language" href="${other}" lang="${lang === 'ko' ? 'en' : 'ko'}">${lang === 'ko' ? 'EN' : '한국어'}</a><a href="${home}#download" class="button small">${t.get}</a><button class="menu-toggle" aria-label="${t.menu}" aria-expanded="false" aria-controls="main-nav"><span></span><span></span></button></div></div></header>`;
}

function footer(lang, t, security = false) {
  const a = lang === 'ko' ? '../site-assets/' : './site-assets/';
  const up = lang === 'ko' ? '../' : './';
  const page = security ? 'security.html' : '';
  return `<footer class="site-footer"><div class="wrap"><div class="footer-top"><div class="footer-brand"><a class="brand" href="./"><img src="${a}icon.webp" width="36" height="36" alt="">Clipbara</a><p>${t.footerBlurb}</p></div><div class="footer-groups"><div class="footer-links"><h3>${t.product}</h3><a href="./#features">${t.features}</a><a href="./#download">${t.download}</a><a href="${repo}/releases">${t.updates}</a></div><div class="footer-links"><h3>${t.resources}</h3><a href="./#faq">${t.help}</a><a href="${repo}">${t.source}</a><a href="./security.html">${t.safety}</a><a href="${up}privacy.html">${t.privacy}</a></div></div></div><div class="footer-bottom"><span>${t.copyright}</span><nav class="locale-links" aria-label="${t.languageLabel}"><a href="${up}${page}" lang="en" ${lang === 'en' ? 'aria-current="page"' : ''}>English</a><a href="${lang === 'ko' ? './' : './ko/'}${page}" lang="ko" ${lang === 'ko' ? 'aria-current="page"' : ''}>한국어</a></nav></div></div></footer></body></html>`;
}

function homepage(lang, t) {
  const a = lang === 'ko' ? '../site-assets/' : './site-assets/';
  const loc = lang === 'ko' ? '-ko' : '';
  const storeHref = escape(store);
  const img = (name, alt, w, h, extra = 'loading="lazy"') => `<img src="${a}${name}${loc}.webp" alt="${escape(plain(alt))}" width="${w}" height="${h}" ${extra} decoding="async">`;
  const rows = list => list.map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join('');

  const cta = (label, appStore = false) => `<a class="button${appStore ? ' secondary' : ''}" href="${appStore ? storeHref : release}">${svg(appStore ? 'store' : 'download')}${label}</a>`;
  const d = t.demo;
  // Both 3840x747 native panel renders use the same six complete cards.
  // Keep image and sample text together so search, preview and alt text agree.
  const cardRow = (clips, index) => {
    const panel = index ? 'panel-pinboards' : 'panel-history';
    const positions = [43,646,1248,1851,2455,3058];
    return `<div class="clips" id="board-${index}" aria-label="${d.tabs[index]}" role="group"${index ? ' hidden' : ''}>
      ${clips.map(([title, value, kind = 'text'], i) => {
        const body = kind === 'image' ? `<img src="${a}${value}.webp" alt="${escape(title)}" width="1024" height="576">`
          : kind === 'color' ? `<span class="sample-color" style="background:${value}"></span><code>${value}</code>`
          : `<${kind === 'code' ? 'pre' : 'p'}>${escape(value)}</${kind === 'code' ? 'pre' : 'p'}>`;
        return `<button class="clip" aria-label="${escape(title)}" aria-haspopup="dialog" style="--offset:${positions[i]}">
          ${img(panel, '', 3840, 747, index ? 'fetchpriority="low"' : 'fetchpriority="high"')}
          <template>${body}</template></button>`;
      }).join('\n')}
    </div>`;
  };
  const demo = `<section aria-label="${d.title}" class="demo" id="demo">
    <div class="toolbar">
      <label class="search">${svg('search')}<input type="search" placeholder="${d.search}" aria-label="${d.search}" autocomplete="off" spellcheck="false"></label>
      <div class="boards">${d.tabs.map((tab,i) => `<button aria-pressed="${i === 0}" aria-controls="board-${i}">${svg(i ? 'pin' : 'history')}${tab}</button>`).join('')}</div>
      <span class="hint">${svg('pointer')}${d.hint}</span>
      <div class="arrows"><button data-prev aria-label="${d.previous}" disabled>${svg('left')}</button><button data-next aria-label="${d.next}">${svg('right')}</button></div>
    </div>
    <div class="board-shell">${cardRow(d.history, 0)}${cardRow(d.pinned, 1)}
      <div class="empty" role="status" hidden>${d.empty} <button>${d.clear}</button></div>
    </div>
    <dialog aria-labelledby="peek-title"><div class="peek-header"><strong id="peek-title"></strong><button aria-label="${d.close}" autofocus>${svg('close')}</button></div><div class="peek-body"></div></dialog>
  </section>`;
  const hero = `<section class="hero" aria-labelledby="hero-heading">
    <img class="lake" src="${a}lake.webp" alt="" width="2400" height="1422" fetchpriority="high">
    <div class="hero-intro wrap"><h1 id="hero-heading">${t.hero.replace('</em>', '<svg viewBox="0 0 184 19" aria-hidden="true" preserveAspectRatio="none"><path fill="currentColor" d="M2 13Q74-7 177 6c9 1 9 5 1 5Q93 5 6 18C1 19-2 15 2 13Z"/></svg></em>')}</h1>
      <p class="hero-copy">${t.sub}</p>
      <div class="hero-actions"><div>${cta(t.cta)}<p>${t.note}</p></div><div>${cta(t.secondary,true)}<p>${t.storeNote}</p></div></div>
    </div>${demo}
  </section>`;

  const columns = list => list.map(([icon,title,body]) => `<div>${svg(icon)}<h3>${title}</h3><p>${body}</p></div>`).join('');
  const features = `<section class="features wrap" id="features"><h2 class="sr-only">${t.featureHeading}</h2><div class="columns">${columns(t.tips)}</div></section>`;
  const queue = `<section class="queue wrap split" aria-labelledby="queue-heading">
    <div class="split-text"><span class="label">${svg('queue')}${t.queueLabel}</span>
      <h2 id="queue-heading">${t.queueHeading}</h2><p>${t.queueText}</p></div>
    <div class="queue-stage"><div class="queue-window">
      <div class="queue-top">${svg('queue')}${t.queueLabel} <span aria-hidden="true">0 / 3</span></div>
      <dl>${t.queueFields.map(([key,val])=>`<div><dt>${key}</dt><dd data-value="${escape(val)}"></dd></div>`).join('')}</dl>
      <div class="queue-control"><span role="status" data-done="${t.queueDone}">${t.queueNote}</span>
        <button><span>${t.queueTry} <kbd>⌘ V</kbd></span><span hidden>${svg('reset')}${t.queueReset}</span></button></div>
    </div></div>
  </section>`;
  const iphone = `<section class="iphone wrap split" id="iphone" aria-labelledby="iphone-heading">
    <div class="iphone-shot">${img('iphone-keyboard', t.syncAlt, 1200, 1500)}</div>
    <div class="split-text"><span class="label">${t.syncLabel}</span><h2 id="iphone-heading">${t.syncHeading}</h2>
      <p>${t.syncText}</p>${cta(t.syncLink,true)}<p class="fine">${t.syncNote}</p></div>
  </section>`;
  const privacy = `<section class="privacy" id="privacy" aria-labelledby="privacy-heading"><div class="wrap">
    <h2 id="privacy-heading">${t.privacyHeading}</h2><div class="columns">${columns(t.facts)}</div>
    <div class="privacy-more"><a href="${lang === 'ko' ? '../' : './'}privacy.html">${t.privacyLink}</a><a href="${repo}">${svg('github')}${t.sourceLink}</a></div>
  </div></section>`;

  const brew = `<div class="brew"><code>brew install --cask mobrava/tap/clipbara</code><button class="copy-button" data-copy-brew data-success="${t.copied}" data-failure="${t.copyFail}" aria-label="${t.copy}">${svg('copy')}</button><span class="copy-feedback" role="status" aria-live="polite"></span></div>`;
  const edition = (e, i) => `<article class="edition"><h3>${e.name}</h3><p class="edition-price">${e.price}</p><p class="edition-sub">${e.sub}</p>${cta(e.button,i === 1)}<dl class="rows">${rows(e.rows)}</dl>${i === 0 ? brew : ''}</article>`;
  const download = `<section class="download" id="download" aria-labelledby="download-heading"><div class="wrap">
<h2 id="download-heading">${t.downloadHeading}</h2><p class="section-copy">${t.downloadText}</p>
<div class="editions">${t.editions.map(edition).join('')}</div>
<p class="signed">${t.signed} <a href="./security.html">${t.safetyLink}</a></p>
</div></section>`;

  const faq = `<section class="faq" id="faq" aria-labelledby="faq-heading"><div class="wrap">
<h2 id="faq-heading">${t.faqHeading}</h2>
<div class="faq-list">${t.faqs.map(([q, x]) => `<details class="faq-item"><summary>${q}</summary><p>${x}</p></details>`).join('')}</div>
</div></section>`;

  return `${head(lang, t)}${header(lang, t)}<main id="main">${hero}${features}${queue}${iphone}${privacy}${download}${faq}</main>${footer(lang, t)}`;
}

for (const [lang, t] of Object.entries(content)) {
  const dir = lang === 'ko' ? path.join(out, 'ko') : out;
  await fs.mkdir(dir, {recursive: true});
  await fs.writeFile(path.join(dir, 'index.html'), homepage(lang, t));
  await fs.writeFile(path.join(dir, 'security.html'), `${head(lang, t, true)}${header(lang, t, true)}<main id="main" class="safety wrap"><h1>${t.securityTitle}</h1><p class="lead">${t.securityLead}</p>${t.securitySections.map(([h, p]) => `<section><h2>${h}</h2>${p}</section>`).join('')}</main>${footer(lang, t, true)}`);
}

const privacyFile = path.join(out, 'privacy.html');
let privacyHtml = await fs.readFile(privacyFile, 'utf8');
const privacyCanonical = `<link rel="canonical" href="${base}/privacy">`;
privacyHtml = privacyHtml.includes('rel="canonical"') ? privacyHtml.replace(/<link rel="canonical"[^>]*>/, privacyCanonical) : privacyHtml.replace('</title>', '</title>\n' + privacyCanonical);
await fs.writeFile(privacyFile, privacyHtml);
await fs.writeFile(path.join(out, '.nojekyll'), '');
await fs.writeFile(path.join(out, 'robots.txt'), `User-agent: *\nAllow: /\nSitemap: ${base}/sitemap.xml\n`);
const alternates = page => `<xhtml:link rel="alternate" hreflang="en" href="${base}/${page}"/><xhtml:link rel="alternate" hreflang="ko" href="${base}/ko/${page}"/><xhtml:link rel="alternate" hreflang="x-default" href="${base}/${page}"/>`;
const urls = ['', 'ko/', 'security', 'ko/security', 'privacy'].map(p => `<url><loc>${base}/${p}</loc>${p.includes('privacy') ? '' : alternates(p.includes('security') ? 'security' : '')}</url>`).join('');
await fs.writeFile(path.join(out, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">${urls}</urlset>\n`);

// A real 404 keeps Cloudflare Pages from treating this static site as an SPA.
await fs.writeFile(path.join(out, '404.html'), `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>Page not found | Clipbara</title><style>body{margin:0;font:18px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;color:#1d1d21;background:#fff}main{max-width:620px;margin:14vh auto;padding:32px}a{color:#2463eb;text-decoration:none}h1{font-size:48px;letter-spacing:-.04em;line-height:1.12}p{color:#666}a:focus-visible{outline:3px solid #2463eb;outline-offset:5px}</style></head><body><main><a href="${base}/">Clipbara</a><h1>Page not found</h1><p>This page may have moved, or the address may be incorrect.</p><p lang="ko">페이지를 찾을 수 없어요. 주소를 확인하거나 홈페이지로 돌아가 주세요.</p><a href="${base}/">Go to the homepage</a> · <a href="${base}/ko/" lang="ko">한국어 홈페이지</a></main></body></html>`);
console.log(`Built English/Korean homepage + download-safety pages. Canonical: ${base}/`);
