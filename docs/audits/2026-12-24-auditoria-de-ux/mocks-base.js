// Peças dos mocks. Cada tela proposta é uma função que devolve HTML.
const ic = (n, c = '') => `<i class="ic ${c}" aria-hidden="true">${n}</i>`;
const ib = (n, r = '', a = '') => `<span class="ib" ${a} ${r ? `title="${r}"` : ''}>${ic(n)}</span>`;
const st = `<div class="st"><span>19:24</span>${ic('signal_cellular_alt')}${ic('wifi')}${ic('battery_5_bar')}</div>`;
const ap = (h, c = '') => `<div class="ap ${c}">${c.includes('largo') ? '' : st}${h}</div>`;
const bar = (t, { v = 'menu', s = '', a = '', p = '' } = {}) =>
  `<div class="bar">${ib(v)}<div class="tt" ${p}><b>${t}</b>${s ? `<small>${s}</small>` : ''}</div>${a}</div>`;
const co = (h, c = '') => `<div class="co ${c}">${h}</div>`;
const pe = (h) => `<div class="pe">${h}</div>`;
const btn = (t, { k = '', i = '', p = '' } = {}) => `<span class="btn ${k}" ${p}>${i ? ic(i) : ''}${t}</span>`;
const chip = (t, { on = 0, i = '', p = '' } = {}) => `<span class="chip ${on ? 'on' : ''}" ${p}>${i ? ic(i) : ''}${t}</span>`;
const fx = (h, c = '') => `<div class="fx ${c}">${h}</div>`;
const card = (h, c = '', p = '') => `<div class="card ${c}" ${p}>${h}</div>`;
const row = (t, s = '', { l = '', r = '', c = '', p = '' } = {}) =>
  `<div class="row ${c}" ${p}>${l}<div class="te"><b>${t}</b>${s ? `<small>${s}</small>` : ''}</div>${r}</div>`;
const sec = (t, a = '', p = '') => `<div class="sec"><span ${p ? 'class="pe-l"' : ''} ${p}>${t}</span>${a ? `<a>${a}</a>` : ''}</div>`;
const av = (n, on = 0) => `<span class="av ${on ? 'on' : ''}">${n[0]}</span>`;
const dt = (d, m) => `<span class="dt">${d}<small>${m}</small></span>`;
const cx = (on) => `<span class="cx ${on ? 'on' : ''}">${on ? ic('check') : ''}</span>`;
const rd = (on) => `<span class="rd ${on ? 'on' : ''}"></span>`;
const sw = (on, p = '') => `<span class="sw ${on ? 'on' : ''}" ${p}></span>`;
const tg = (t, c = '') => `<span class="tg ${c}">${t}</span>`;
const campo = (r, v, { i = '', f = '', p = '' } = {}) =>
  `<div class="fi" ${p}>${i ? ic(i) : ''}<div style="flex:1">${r ? `<small>${r}</small>` : ''}${v}</div>${f}</div>`;
const p = (n) => `data-p="${n}"`;

// Música de teste, inventada para esta auditoria.
const RUA = {
  'Verso 1': ['[G]Eu deixei a janela aberta [D/F#]pra ouvir o trem passar', '[Em]Cada vagão leva um pedaço [C]do que eu não soube falar', '[G]Na calçada a chuva fina [D/F#]foi lavando a minha pressa', '[Em]Quem espera na estação [C]já conhece essa con[D]versa'],
  'Refrão': ['[C]Fica mais um [D]pouco, a noite é [G]nossa [Em]', '[C]Deixa o relógio [D]errar de pro[G]pósito', '[C]Fica mais um [D]pouco, a rua é [Em]longa', 'E eu guar[Am7]dei pra você o melhor do ca[D4]minho [D]'],
  'Verso 2': ['[G]O café ficou na mesa [D/F#]e o jornal de anteontem', '[Em]Eu contei todas as luzes [C]que acendiam lá no monte', '[G]Se a saudade tem horário [D/F#]ela chega sem atraso', '[Em]Senta aqui do meu lado [C]e me conta o teu re[D]trato'],
  'Ponte': ['[Am7]E se amanhã não tiver [Bm7]trem', '[C]A gente vai a pé, tudo [D]bem', '[Am7]O que é nosso não tem hora de che[D4]gar [D]'],
  'Final': ['[C]Fica mais um [D]pouco, a noite é [G]nossa'],
};
const EM_LA = { G: 'A', 'D/F#': 'E/G#', Em: 'F#m', C: 'D', D: 'E', Am7: 'Bm7', D4: 'E4', Bm7: 'C#m7' };
// Uma palavra é um bloco que não quebra; dentro dela, cada sílaba leva o seu acorde.
const linha = (l, tom = {}, agora = -1) => {
  // Acorde sem letra (o último da linha) gruda na palavra anterior.
  const palavras = l.split(/ (?![^[]*\])/).reduce((r, w) => {
    if (/^(\[[^\]]*\])+$/.test(w) && r.length) r[r.length - 1] += w; else r.push(w);
    return r;
  }, []);
  const partes = [];
  palavras.forEach((w, i) => w.replace(/(?:\[([^\]]*)\])?([^[]*)/g, (m, a, t) => { if (m) partes.push({ i, a: a && (tom[a] || a), t }); return m; }));
  let k = -1;
  // O acorde só empurra a letra quando encostaria no acorde seguinte.
  partes.forEach((x, j) => {
    if (!x.a) return;
    x.k = ++k;
    let n = 0, y = j;
    do { n += (partes[y].t.length || 1) + (partes[y + 1] && partes[y + 1].i !== partes[y].i ? 1 : 0); y++; } while (partes[y] && !partes[y].a);
    x.solto = !!x.t && (!partes[y] || n * 0.5 >= x.a.length * 0.56 + 0.3);
  });
  return '<p>' + palavras.map((_, i) => `<span class="w">${partes.filter((x) => x.i === i).map((x) =>
    `<span class="s${x.a && x.k === agora ? ' ag' : ''}">${x.a ? `<em${x.solto ? ' class="z"' : ''}>${x.a}</em>` : ''}<span>${x.t || ' '}</span></span>`).join('')}</span>`).join(' ') + '</p>';
};
const cifra = (secoes, { tom = {}, l = 20, c = '', ag = null } = {}) =>
  `<div class="cif ${c}" style="--l:${l}px">${secoes.map((s) => `<h6>${s}</h6>${RUA[s].map((x, i) => linha(x, tom, ag && ag[0] === s && ag[1] === i ? ag[2] : -1)).join('')}`).join('')}</div>`;
const M = {};
