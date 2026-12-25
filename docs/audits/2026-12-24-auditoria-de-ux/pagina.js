{
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const GR = ['', 'Baixo', 'Médio', 'Alto', 'Crítico'];
const gv = (n) => `<span class="gv g${n}">${GR[n]}</span>`;
const cod = (s) => s.replace(/\[\[([^\]]+)\]\]/g, '<code>$1</code>');
const lim = (s) => s.replace(/\s*\[\[([^\]]+)\]\]/g, ' ($1)');
const hid = (id) => id.replace(/(\D+)(\d+)/, '$1-$2');
const link = (ids) => ids.split(' ').map((i) => `<a class="gp" href="#${hid(i)}">${hid(i)}</a>`).join(' ');
const largo = (k) => IMG[k] && IMG[k][0] > 1000;

// ---------- Todos os GAPs numa lista ----------
const TODOS = [];
T.forEach((t) => t.gaps.forEach((g, i) => TODOS.push({ id: `${t.id}-${i + 1}`, tela: t.nome, area: t.g, g })));
TRA.forEach((g, i) => TODOS.push({ id: `TRA-${i + 1}`, tela: 'Todas as telas', area: 'Todas', g }));

// ---------- Fotos e mocks ----------
const pinos = (l, y0, [w, h]) => l.map(([n, x, y]) => `<span class="pino" style="left:${(x / w * 100).toFixed(2)}%;top:${((y - y0) / h * 100).toFixed(2)}%">${n}</span>`).join('');
const moldura = (dentro, w, h, larg, cls, rot) => `<div class="quadro ${cls}" style="width:${larg}px;height:${Math.round(h * larg / w)}px">${dentro}<button type="button" aria-label="Ampliar: ${rot}"></button></div>`;
const LARG = 262, LARGO = Math.min(560, Math.max(300, document.documentElement.clientWidth - 40));
const fotoHoje = (t, [k, leg, pin, y0 = 0, , fim], larg) => {
  const [w, h] = IMG[k], L = larg || (largo(k) ? LARGO : LARG), rot = `${t.nome}. ${leg}`;
  return `<figure class="foto" data-t="${rot}"><figcaption>${leg}</figcaption>${moldura(`<img src="img/${k}.webp" width="${w}" height="${h}" alt="${rot}" loading="lazy">${fim ? `<span class="fim" style="top:${(fim / h * 100).toFixed(2)}%"><b>fim da tela</b></span>` : ''}${pinos(pin, y0, [w, h])}`, w, h, L, largo(k) ? 'lg' : '', rot)}</figure>`;
};
const fotoMock = (t, [k, leg], larg) => {
  const html = M[k](), c = html.match(/class="ap ([^"]*)"/)[1], w = c.includes('largo') ? 1280 : c.includes('i8') ? 375 : 393, h = c.includes('largo') ? 800 : c.includes('i8') ? 667 : 851;
  const L = larg || (w > 1000 ? LARGO : LARG), rot = `${t.nome}. ${leg}`;
  return `<figure class="foto pr" data-t="${rot}"><figcaption>${leg}</figcaption>${moldura(`<div role="img" aria-label="Mock. ${rot}" style="--z:${(L / w).toFixed(4)}">${html}</div>`, w, h, L, w > 1000 ? 'lg' : '', rot)}</figure>`;
};

// ---------- Capa ----------
const PAL = T[0];
$('#capa-fotos').innerHTML = fotoHoje(PAL, [PAL.hoje[0][0], 'Palco hoje', PAL.hoje[0][2]], 236) + fotoMock(PAL, ['palco', 'Palco proposto'], 236);

// ---------- Telas ----------
const linhaGap = (id, g, i) => `<li id="${id}"><span class="no">${i + 1}</span><div><b class="q">${g[1]}</b><span class="ev">${cod(g[2])}</span></div><div class="co2">${cod(g[3])}</div><div class="mt">${gv(g[0])}<span>Fase ${g[4]}, porte ${g[5]}</span>${g[6] ? '<a href="#decisoes">sua resposta</a>' : ''}</div></li>`;
const funcoes = (t) => {
  const l = t.fn.split('\n').map((x) => x.split(' | ')), c = { fica: 0, muda: 0, sai: 0, entra: 0 };
  l.forEach((x) => c[x[2]]++);
  const res = [[c.fica, 'fica', 'ficam'], [c.muda, 'muda', 'mudam'], [c.sai, 'sai', 'saem'], [c.entra, 'entra', 'entram']].filter((x) => x[0]).map(([n, a, b]) => `${n} ${n > 1 ? b : a}`).join(', ');
  return `<details class="fn"><summary>Função por função <span>${res}</span></summary><table class="tab stack"><thead><tr><th>Função</th><th>Onde está hoje</th><th>Destino</th><th>O que fazer e por quê</th></tr></thead><tbody>${l.map(([f, o, d, q]) => `<tr><td>${f}</td><td data-l="Hoje">${o}</td><td data-l="Destino"><span class="dz ${d}">${d}</span></td><td data-l="O que fazer">${q}</td></tr>`).join('')}</tbody></table></details>`;
};
// Hoje e proposta lado a lado; `ordem` só quando o par natural é outro.
const galeria = (t) => {
  const f = { h: t.hoje.map((x) => fotoHoje(t, x)), p: t.prop.map((x) => fotoMock(t, x)) };
  const n = Math.max(f.h.length, f.p.length), o = t.ordem ? t.ordem.split(' ') : [...Array(n)].flatMap((_, i) => [`h${i}`, `p${i}`]);
  return o.map((k) => f[k[0]][+k[1]] || '').join('');
};
const GRUPOS = [...new Set(T.map((t) => t.g))];
$('#idx').innerHTML = GRUPOS.map((g) => `<div><h3>${g}</h3><ul>${T.filter((t) => t.g === g).map((t) => {
  const c = t.gaps.filter((x) => x[0] === 4).length;
  return `<li><a href="#${t.id}">${t.nome}<span>${c ? `<b>${c > 1 ? c + ' críticos' : 'crítico'}</b> ` : ''}${t.gaps.length}</span></a></li>`;
}).join('')}</ul></div>`).join('');
$('#lista-telas').innerHTML = GRUPOS.map((g) => `<h2 class="grupo">${g}</h2>${T.filter((t) => t.g === g).map((t) => `<article class="tela" id="${t.id}">
<div class="tela-c"><h3 class="t">${t.nome}</h3><a href="#idx">Voltar ao índice</a></div><p class="ver">${t.veredito}</p>
<div class="galeria" tabindex="0" role="group" aria-label="Imagens de ${t.nome}">${galeria(t)}</div>
${t.nota ? `<p class="nota">${t.nota}</p>` : ''}
<div class="duas"><div><h4>Como a pessoa pensa</h4><p>${t.pensa}</p></div><div><h4>O que já funciona</h4><p>${t.bom}</p></div></div>
<ol class="gaps">${t.gaps.map((x, i) => linhaGap(`${t.id}-${i + 1}`, x, i)).join('')}</ol>${funcoes(t)}</article>`).join('')}`).join('');
$('#tra').innerHTML = TRA.map((x, i) => linhaGap(`TRA-${i + 1}`, x, i)).join('');
$('#pinos').addEventListener('change', (e) => document.body.classList.toggle('sem-pinos', !e.target.checked));

// ---------- Plano ----------
const PORID = new Map(TODOS.map((x) => [x.id, x]));
const conta = (f) => { const c = [0, 0, 0, 0, 0]; f.e.forEach((e) => e[1].split(' ').forEach((i) => c[PORID.get(hid(i)).g[0]]++)); return c; };
$('#resumo-fases').innerHTML = `<thead><tr><th>Fase</th><th>Quando</th><th class="num">Entregas</th><th class="num">Críticos</th><th class="num">Altos</th><th class="num">Médios</th><th class="num">Baixos</th></tr></thead><tbody>${FASES.map((f) => { const c = conta(f); return `<tr><td><a href="#fase-${f.n}">${f.n}. ${f.nome}</a></td><td>${f.quando}</td><td class="num" data-l="entregas">${f.e.length}</td>${[4, 3, 2, 1].map((n) => `<td class="num${c[n] ? '' : ' z'}" data-l="${GR[n].toLowerCase()}${c[n] === 1 ? '' : 's'}">${c[n] || '·'}</td>`).join('')}</tr>`; }).join('')}</tbody>`;
$('#fases').innerHTML = FASES.map((f) => {
  const c = conta(f), n = c.reduce((a, b) => a + b, 0);
  return `<div class="fase" id="fase-${f.n}"><div class="fase-c"><div><h3 class="t">Fase ${f.n}. ${f.nome}</h3><p class="n">${f.alvo}</p></div><p class="ct">${f.e.length} entregas, ${n} pontos</p></div>
<table class="tab stack"><thead><tr><th style="width:19%">Entrega</th><th style="width:15%">Fecha</th><th style="width:19%">Onde mexe</th><th>Porte</th><th>Pronto quando</th><th style="width:15%">Depende de</th></tr></thead><tbody>${f.e.map(([a, g, o, p, q, d], i) => `<tr><td><span class="ide">F${f.n}.${i + 1}</span> ${a}</td><td data-l="Fecha">${link(g)}</td><td data-l="Onde mexe">${o}</td><td data-l="Porte">${p}</td><td data-l="Pronto quando">${q}</td><td data-l="Depende de">${d}</td></tr>`).join('')}</tbody></table></div>`;
}).join('');

// ---------- Ganho ----------
const mx = Math.max(...TAREFAS.map((t) => t[1]));
$('#g-tarefas').innerHTML = TAREFAS.map(([n, h, p, th, tp]) => `<div class="tar"><b>${n}</b><div class="bs"><div class="br" tabindex="0" data-dica="Hoje: ${th}"><i style="width:${(h / mx * 88).toFixed(1)}%"></i><b>${h}</b></div><div class="br v" tabindex="0" data-dica="Proposta: ${tp}"><i style="width:${(p / mx * 88).toFixed(1)}%"></i><b>${p}</b></div></div><p>Hoje: ${th}. Proposta: ${tp}.</p></div>`).join('');
const sil = (w, h, [y, a], c, r) => { const e = w > 1000 ? 0.13 : 0.19, W = w * e, H = h * e; return `<div><span>${Math.round(a / h * 100)}%</span><svg width="${W.toFixed(0)}" height="${H.toFixed(0)}" viewBox="0 0 ${w} ${h}" role="img" aria-label="${r}: ${Math.round(a / h * 100)}% da altura" tabindex="0" data-dica="${r}: ${a} de ${h} px de altura"><rect class="ap0" x="4" y="4" width="${w - 8}" height="${h - 8}" rx="${w > 1000 ? 24 : 38}" stroke-width="6"/><rect class="${c}" x="16" y="${y + 6}" width="${w - 32}" height="${a - 22}" rx="16"/></svg></div>`; };
$('#g-janelas').innerHTML = JANELAS.map(([n, w, h, a, b]) => `<figure><div class="par">${sil(w, h, a, 'h', 'Hoje')}${sil(w, h, b, 'v', 'Proposta')}</div><figcaption>${n}</figcaption></figure>`).join('');
const dica = $('#dica');
const mostra = (e) => { const a = e.target.closest && e.target.closest('[data-dica]'); if (!a) { dica.style.visibility = 'hidden'; return; } dica.textContent = a.dataset.dica; const r = a.getBoundingClientRect(), d = dica.getBoundingClientRect(); dica.style.left = Math.max(8, Math.min(innerWidth - d.width - 8, r.left)) + 'px'; dica.style.top = (r.top - d.height - 6 > 0 ? r.top - d.height - 6 : r.bottom + 6) + 'px'; dica.style.visibility = 'visible'; };
document.addEventListener('pointerover', mostra); document.addEventListener('focusin', mostra); document.addEventListener('scroll', () => { dica.style.visibility = 'hidden'; }, { passive: true });

// ---------- Ensaio e decisões ----------
$('#t-ensaio').innerHTML = `<thead><tr><th style="width:23%">Passo do roteiro</th><th>O que hoje pode estragar</th><th style="width:15%">GAPs</th><th style="width:31%">O que fazer até lá</th></tr></thead><tbody>${ENSAIO.map(([a, b, c, d]) => `<tr><td>${a}</td><td data-l="Hoje">${b}</td><td data-l="GAPs">${link(c)}</td><td data-l="Até lá">${d}</td></tr>`).join('')}</tbody>`;
$('#dec').innerHTML = DECISOES.map(([q, r, v, g]) => `<li><b>${q}</b><div><q>${r}</q><span>${v} ${link(g)}</span></div></li>`).join('');

// ---------- Demonstração: acorde solto × acorde preso ----------
const partir = (l) => { let t = '', m, r = /\[([^\]]*)\]|([^[]+)/g; const a = []; while ((m = r.exec(l))) { if (m[1] !== undefined) a.push([t.length, EM_LA[m[1]] || m[1]]); else t += m[2]; } return { t, a }; };
const VERSO = RUA['Verso 1'].concat(RUA['Refrão'].slice(0, 2)).map(partir);
$('#d-h').innerHTML = `<div class="hj">${VERSO.map(({ t, a }) => {
  let s = '', n = 0; a.forEach(([p, c]) => { const e = Math.max(p, n ? n + 1 : 0); s += ' '.repeat(e - n) + `<i>${c}</i>`; n = e + c.length; });
  let v = '', u = 0; a.forEach(([p]) => { v += t.slice(u, p) + '<b></b>'; u = p; }); v += t.slice(u);
  return `<div class="a">${s}</div><div class="v">${v}</div>`;
}).join('')}<span class="sonda" aria-hidden="true">x</span></div>`;
$('#d-p').innerHTML = `<div>${cifra(['Verso 1', 'Refrão'], { tom: EM_LA }).replace(/<h6>.*?<\/h6>/g, '')}</div>`;
$$('#d-p .cif p').slice(6).forEach((x) => x.remove());
const medir = () => {
  const L = +$('#d-l').value, t = +$('#d-t').value;
  $('#d-lo').textContent = L + ' px'; $('#d-to').textContent = t + ' px';
  $$('.tela-demo').forEach((x) => { x.style.width = L + 'px'; x.style.zoom = Math.min(1, x.parentNode.clientWidth / L); });
  $('#d-h .hj').style.fontSize = t + 'px'; $('#d-p .cif').style.setProperty('--l', t + 'px');
  const alt = $('#d-h .sonda').getBoundingClientRect().height; let fora = 0, tot = 0;
  $$('#d-h .hj .a').forEach((a) => {
    const v = a.nextElementSibling, marcas = $$('b', v), ac = $$('i', a), ta = a.getBoundingClientRect().top, tv = v.getBoundingClientRect().top;
    ac.forEach((x, i) => {
      const r = x.getClientRects()[0], s = document.createRange(); s.setStartAfter(marcas[i]);
      const nx = marcas[i].nextSibling; let q;
      if (nx && nx.nodeType === 3 && nx.data.length) { s.setStart(nx, 0); s.setEnd(nx, 1); q = s.getClientRects()[0]; } else q = marcas[i].getBoundingClientRect();
      const la = Math.round((r.top - ta) / alt), lv = Math.round((q.top - tv) / alt);
      const erro = la !== lv || Math.abs(r.left - q.left) > alt * 0.47; tot++; if (erro) fora++; x.classList.toggle('fora', erro);
    });
  });
  $('#d-ch').textContent = fora ? `${fora} de ${tot} acordes fora do lugar` : `${tot} acordes no lugar`;
  const ps = $$('#d-p .s em'); let foraP = 0;
  ps.forEach((e) => { const a = e.getBoundingClientRect(), s = e.nextElementSibling.getBoundingClientRect(); if (Math.abs(a.left - s.left) > 1 || a.top > s.top) foraP++; });
  $('#d-cp').textContent = foraP ? `${foraP} de ${ps.length} acordes fora do lugar` : `${ps.length} acordes no lugar`;
};
$('#d-l').addEventListener('input', medir); $('#d-t').addEventListener('input', medir); addEventListener('resize', medir);
medir(); if (document.fonts && document.fonts.ready) document.fonts.ready.then(medir);

// ---------- Lista completa ----------
$('#f-f').insertAdjacentHTML('beforeend', FASES.map((f) => `<option value="${f.n}">${f.n}. ${f.nome}</option>`).join(''));
$('#f-a').insertAdjacentHTML('beforeend', [...GRUPOS, 'Todas'].map((g) => `<option value="${g}">${g === 'Todas' ? 'Todas as telas' : g}</option>`).join(''));
const semAcento = (s) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const filtrar = () => { const [g, f, a, q] = ['#f-g', '#f-f', '#f-a', '#f-q'].map((s) => $(s).value); const w = semAcento(q.trim()); return TODOS.filter((x) => (!g || x.g[0] == g) && (f === '' || x.g[4] == f) && (!a || x.area === a) && (!w || semAcento(x.tela + ' ' + x.g.slice(1, 4).join(' ')).includes(w))); };
const lista = () => {
  const r = filtrar();
  $('#t-lista').innerHTML = `<thead><tr><th>GAP</th><th>Tela</th><th>Problema</th><th>Correção</th><th>Gravidade</th><th>Fase</th><th>Porte</th></tr></thead><tbody>${r.map((x) => `<tr><td><a class="gp" href="#${x.id}">${x.id}</a></td><td data-l="Tela">${x.tela}</td><td data-l="Problema">${x.g[1]}</td><td data-l="Correção">${lim(x.g[3])}</td><td data-l="Gravidade">${gv(x.g[0])}</td><td data-l="Fase">${x.g[4]}</td><td data-l="Porte">${x.g[5]}</td></tr>`).join('')}</tbody>`;
  $('#f-n').textContent = `${r.length} de ${TODOS.length}`;
};
$('#fil').addEventListener('input', lista); $('#fil').addEventListener('submit', (e) => e.preventDefault()); lista();
$('#copiar').addEventListener('click', async (e) => {
  const r = filtrar(), b = e.currentTarget, md = '# GAPs de UX do Kentron\n' + FASES.map((f) => { const l = r.filter((x) => x.g[4] === f.n); return l.length ? `\n## Fase ${f.n}. ${f.nome}\n\n| GAP | Tela | Gravidade | Porte | Problema | Evidência | Correção |\n|---|---|---|---|---|---|---|\n${l.map((x) => `| ${x.id} | ${x.tela} | ${GR[x.g[0]]} | ${x.g[5]} | ${x.g[1]} | ${lim(x.g[2])} | ${lim(x.g[3])} |`).join('\n')}\n` : ''; }).join('');
  try { await navigator.clipboard.writeText(md); b.textContent = 'Copiado'; } catch { b.textContent = 'O navegador não deixou copiar'; }
  setTimeout(() => { b.textContent = 'Copiar em Markdown'; }, 2500);
});

// ---------- Lupa ----------
const lupa = $('#lupa'); let grupo = [], pos = 0;
const abrir = () => {
  const f = grupo[pos], q = $('.quadro', f).cloneNode(true), w0 = $('.quadro', f), img = $('img', q), z = $('[role=img]', q);
  const nat = img ? +img.getAttribute('width') : $('.ap', q).classList.contains('largo') ? 1280 : $('.ap', q).classList.contains('i8') ? 375 : 393;
  const prop = parseFloat(w0.style.height) / parseFloat(w0.style.width), L = Math.min(nat, Math.max(innerWidth - 32, nat > 1000 ? 860 : 0));
  q.style.width = L + 'px'; q.style.height = Math.round(L * prop) + 'px'; if (z) z.style.setProperty('--z', (L / nat).toFixed(4)); if (img) img.loading = 'eager';
  $('#lupa-c').replaceChildren(q); $('#lupa-t').textContent = f.dataset.t; lupa.scrollTop = 0;
  $('#l-a').disabled = pos === 0; $('#l-p').disabled = pos === grupo.length - 1;
};
document.addEventListener('click', (e) => { const b = e.target.closest('.quadro button'); if (!b || lupa.contains(b)) return; const f = b.closest('.foto'); grupo = $$('.foto', f.parentNode); pos = grupo.indexOf(f); abrir(); lupa.showModal(); });
const ir = (n) => { if (grupo[pos + n]) { pos += n; abrir(); } };
$('#l-a').addEventListener('click', () => ir(-1)); $('#l-p').addEventListener('click', () => ir(1)); $('#l-f').addEventListener('click', () => lupa.close());
lupa.addEventListener('keydown', (e) => { if (e.key === 'ArrowLeft') ir(-1); if (e.key === 'ArrowRight') ir(1); });
// O índice é montado aqui; se a página abriu já com um endereço, vá até ele.
if (location.hash.length > 1) { const a = document.getElementById(location.hash.slice(1)); if (a) a.scrollIntoView(); }
}
