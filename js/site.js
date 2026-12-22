{
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  /* ---------- content ---------- */
  const W = 'assets/works/', S = 'assets/studio/';
  // Paintings: Violetta's selection, 18 Dec 2026. Cut out along the paper edge: each colour JPEG has a
  // matching -mask.png (alpha only) applied with CSS mask-image, so no mount, wall or frame shows.
  // Titles, materials and sizes from Tian's table "A 30' Catena series0624.xlsx" (row thumbnails matched to
  // the photos; A = left image in the table, B = right). Ordered as in the table.
  const paintings = [
    ['cut-ty14.jpg', "A 30' Catena, N.6, A", 'India vashili paper, self-handmade mineral water colours, pencil · 34 × 47 cm'],
    ['cut-ty13.jpg', "A 30' Catena, N.6, B", 'India vashili paper, self-handmade mineral water colours, pencil · 34 × 47 cm'],
    ['cut-ty8.jpg', "A 30' Catena, N.9, A", 'Khadi paper from India, self-handmade mineral water colours · 44 × 33 cm · Private collection'],
    ['cut-ty7.jpg', "A 30' Catena, N.9, B", 'Khadi paper from India, self-handmade mineral water colours · 44 × 33 cm · Private collection'],
  ];
  // Ceramics: three still views of the glazed dish, cut out of Violetta's videos (IMG_1780, 1782), 19 Dec 2026
  const ceramics = [
    ['cut-dish2-top.jpg', '3, Between Being and Becoming', 'Glazed ceramic, 2026 · from above'],
    ['cut-dish2-34.jpg', '3, Between Being and Becoming', 'Glazed ceramic, 2026 · three-quarter view'],
    ['cut-balls.jpg', '3, Between Being and Becoming', 'The three clay balls the glazed ceramic stands on, which let it move'],  // IMG_7167, balls only, 22 Dec 2026
  ];
  // A 30' Catena, N.14 (terracotta) from Tian's table and "A 30' Catena,N.14.jpg", turned to lie landscape as Violetta sent it
  const tiles = [['cut-catena14.jpg', "A 30' Catena, N.14", 'Terracotta · 40 tiles, each 10.3 × 10.3 cm']];
  const process = [
    ['tile-painting.jpg', 'Painting glazed tiles'],
    ['drawing-garden.jpg', 'Drawing from life, Dumfries House'],
    // tile-workshop.jpg moved to About, under Selected exhibitions (Violetta, 22 Dec)
    ['icon-painting.jpg', 'Icon painting study'],
    ['installation.jpg', 'Exhibition view'],
  ];
  const cv = [
    ['2023', "Prince's Foundation Invitational Exhibition", 'Saatchi Gallery, London'],
    ['2022', "Prince's Foundation Exhibition", 'Garrison Chapel, London'],
    ['2018', "Etats d'objets – Exposition de Tian Yuan", 'Mountain Art, Beijing'],
    ['2015', 'China-France 50th Anniversary Special Exhibition', 'Fondation Taylor, Paris'],
    ['2014', 'Daily Memories', 'Beijing'],
    ['2013', 'Solo Exhibition, Para', 'Mountain Art Foundation, 798 Art District, Beijing'],
    ['2006', 'Autumn Salon Exhibition', 'Grand Palais, Paris'],
  ];

  const maskOf = f => /^cut-/.test(f) ? f.replace(/\.jpg$/, '-mask.png') : '';
  const fig = ([f, t, m], dir) =>
    `<figure data-src="${dir + esc(f)}"${maskOf(f) ? ` data-mask="${dir + esc(maskOf(f))}"` : ''} data-cap="${esc(t)}${m ? ' · ' + esc(m) : ''}"><img loading="lazy" src="${dir + esc(f)}" alt="${esc(t)}"${maskOf(f) ? ` class="cut" style="-webkit-mask-image:url('${dir + esc(maskOf(f))}');mask-image:url('${dir + esc(maskOf(f))}')"` : ''}><figcaption><b>${esc(t)}</b>${m ? '<br>' + esc(m) : ''}</figcaption></figure>`;
  if ($('#tilesStrip')) $('#tilesStrip').innerHTML = tiles.map(w => fig(w, W)).join('');
  if ($('#ceramicsStrip')) $('#ceramicsStrip').innerHTML = ceramics.map(w => fig(w, W)).join('');
  if ($('#paintingsStrip')) $('#paintingsStrip').innerHTML = paintings.map(w => fig(w, W)).join('');
  $('#process').innerHTML = process.map(([f, c]) => fig([f, c], S)).join('');
  $('#cv').innerHTML = cv.map(([y, t, p]) => `<li><span>${y}</span><div>${esc(t)}<em>${esc(p)}</em></div></li>`).join('');

  /* ---------- lightbox ---------- */
  const lb = $('#lightbox');
  document.addEventListener('click', e => {
    const f = e.target.closest('.strip figure, .process figure');
    if (!f) return;
    const big = $('img', lb); big.src = f.dataset.src;
    big.classList.toggle('cut', !!f.dataset.mask); const mk = f.dataset.mask ? `url('${f.dataset.mask}')` : 'none'; big.style.webkitMaskImage = mk; big.style.maskImage = mk;
    $('p', lb).textContent = f.dataset.cap; lb.hidden = false;
  });
  lb.addEventListener('click', () => { lb.hidden = true; });
  addEventListener('keydown', e => { if (e.key === 'Escape') lb.hidden = true; });

  /* ---------- handmade paper texture: a seamless tile woven from soft-edged patches
     of the plain paper margin of one of Tian's Catena works ---------- */
  const strip = new Image();
  strip.onload = () => {
    const N = 900, c = document.createElement('canvas'); c.width = c.height = N;
    const x = c.getContext('2d');
    x.fillStyle = '#c4ad91'; x.fillRect(0, 0, N, N);
    const R = 90, patch = document.createElement('canvas'); patch.width = patch.height = R * 2;
    const px = patch.getContext('2d');
    for (let i = 0; i < 520; i++) {
      const sx = Math.random() * (strip.width - R * 2), sy = Math.random() * (strip.height - R * 2);
      px.globalCompositeOperation = 'source-over'; px.clearRect(0, 0, R * 2, R * 2);
      px.drawImage(strip, sx, sy, R * 2, R * 2, 0, 0, R * 2, R * 2);
      const gm = px.createRadialGradient(R, R, R * .2, R, R, R);
      gm.addColorStop(0, 'rgba(0,0,0,1)'); gm.addColorStop(1, 'rgba(0,0,0,0)');
      px.globalCompositeOperation = 'destination-in'; px.fillStyle = gm; px.fillRect(0, 0, R * 2, R * 2);
      const dx = Math.random() * N - R, dy = Math.random() * N - R;
      for (const ox of [-N, 0, N]) for (const oy of [-N, 0, N]) x.drawImage(patch, dx + ox, dy + oy);
    }
    c.toBlob(b => document.documentElement.style.setProperty('--paper-img', `url(${URL.createObjectURL(b)})`), 'image/jpeg', .86);
  };
  strip.src = 'assets/paper/strip.jpg';

  /* ---------- pages that turn like a book ---------- */
  const pages = Object.fromEntries($$('.page').map(p => [p.id, p]));
  const order = Object.keys(pages);
  let cur = null, busy = false;
  const section = id => (id === 'paintings' || id === 'ceramics') ? 'works' : id;
  const mark = id => $$('.dock a').forEach(a => a.classList.toggle('on', a.dataset.go === section(id)));
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  function show(id) {
    Object.values(pages).forEach(p => p.classList.remove('current', 'under'));
    pages[id].classList.add('current'); cur = id; mark(id); document.body.classList.toggle('at-home', id === 'home');
    document.title = (id === 'home' ? '' : pages[id].dataset.title + ' · ') + 'Tian Yuan · Paraart Studio';
    window.dispatchEvent(new CustomEvent('pagechange', { detail: id }));
  }

  function go(id, mode) {
    if (!pages[id] || id === cur || busy) return;
    if (!cur) return show(id);
    busy = true;
    const old = pages[cur], nw = pages[id];
    if (mode === 'slide') {          // from inside the cube: the new page slides in, led by a wooden frame
      $('.front', nw).scrollTop = 0;
      nw.classList.add('sliding');
      mark(id);
      window.dispatchEvent(new CustomEvent('pagechange', { detail: id }));
      void nw.offsetWidth; nw.classList.add('in');
      setTimeout(() => {
        old.classList.remove('current');
        nw.classList.remove('sliding', 'in');
        show(id); busy = false;
        if (location.hash.slice(1) !== id) history.replaceState(null, '', '#' + id);
      }, 760);
      return;
    }
    nw.classList.add('under'); $('.front', nw).scrollTop = 0;
    const sheet = $('#sheet');
    if (!reduce) sheet.classList.add('on');
    old.classList.add('turning');
    void old.offsetWidth;
    old.style.transform = reduce ? '' : 'rotateY(-180deg)';
    mark(id);
    window.dispatchEvent(new CustomEvent('pagechange', { detail: id }));
    setTimeout(() => {
      old.classList.remove('turning', 'current'); old.style.transform = '';
      show(id); busy = false;
      setTimeout(() => sheet.classList.remove('on'), 450);
      if (location.hash.slice(1) !== id) history.replaceState(null, '', '#' + id);
    }, reduce ? 420 : 1200);
  }
  window.goPage = go;

  document.addEventListener('click', e => {
    const a = e.target.closest('[data-go]');
    if (!a) return;
    e.preventDefault(); go(a.dataset.go);
  });
  addEventListener('hashchange', () => go(location.hash.slice(1) || 'home'));
  addEventListener('keydown', e => {
    if (!lb.hidden || /input|textarea/i.test(e.target.tagName)) return;
    const i = order.indexOf(cur);
    if (e.key === 'PageDown') go(order[Math.min(i + 1, order.length - 1)]);
    if (e.key === 'PageUp') go(order[Math.max(i - 1, 0)]);
  });

  const start = location.hash.slice(1);
  show(pages[start] ? start : 'home');

  /* ---------- hello in many languages ---------- */
  const words = ['Hello', '你好', 'Bonjour', 'Hola', 'Ciao', 'Привет', 'مرحبا', 'Γεια σας', 'こんにちは', '안녕하세요', 'Dia duit', 'Hello'];
  const times = [900, 750, 600, 330, 300, 280, 280, 280, 280, 280, 280, 700];
  const wd = $('#word'), loader = $('#loader');
  let k = 0, done = false;
  const finish = () => { if (done) return; done = true; loader.classList.add('gone'); setTimeout(() => loader.remove(), 1500); };
  const step = () => {
    if (done) return;
    if (++k >= words.length) return finish();
    wd.classList.add('out');
    setTimeout(() => { wd.textContent = words[k]; wd.classList.remove('out'); setTimeout(step, times[k]); }, 160);
  };
  setTimeout(step, times[0]);
  loader.addEventListener('click', finish);
}
