{
  /* 三点浮生 · 3, Between Being and Becoming, in motion.
     34 frames from Violetta's video IMG_1782: the camera tilts down from a
     three-quarter view to eye level, so the dish settles onto its three feet.
     Each frame is cut out (colour on the left, mask on the right of the file),
     fitted to the same width and centred. It plays slowly back and forth;
     moving the cursor across it from left to right tilts it by hand. */
  const canvas = document.getElementById('dish');
  const stage = document.getElementById('dishStage');
  const page = document.getElementById('ceramics');
  if (canvas) {
    const N = 34, frames = new Array(N);
    let started = false;
    const name = k => `assets/dish/d${String(k).padStart(3, '0')}.jpg?v=4`;  // v4: feet redrawn as fixed matte clay balls, same size in every frame (22 Dec)
    const build = im => {
      const w = im.width / 2, h = im.height;
      const o = document.createElement('canvas'); o.width = w; o.height = h;
      const g = o.getContext('2d', { willReadFrequently: true });
      g.drawImage(im, w, 0, w, h, 0, 0, w, h);
      const m = g.getImageData(0, 0, w, h).data;
      g.clearRect(0, 0, w, h);
      g.drawImage(im, 0, 0, w, h, 0, 0, w, h);
      const col = g.getImageData(0, 0, w, h), c = col.data;
      for (let i = 3; i < c.length; i += 4) c[i] = m[i - 3];
      g.putImageData(col, 0, 0);
      return o;
    };
    const loadAll = () => {
      if (started) return; started = true;
      const order = [];
      for (const step of [6, 3, 1]) for (let k = 0; k < N; k += step) if (!order.includes(k)) order.push(k);
      let i = 0;
      const next = () => {
        if (i >= order.length) return;
        const k = order[i++], im = new Image();
        im.onload = () => { frames[k] = build(im); next(); };
        im.onerror = next;
        im.src = name(k);
      };
      for (let p = 0; p < 4; p++) next();
    };
    setTimeout(loadAll, 2000);
    addEventListener('hashchange', () => { if (location.hash === '#ceramics') loadAll(); });
    if (location.hash === '#ceramics') loadAll();

    const ctx = canvas.getContext('2d');
    const size = () => {
      const dpr = Math.min(devicePixelRatio || 1, 2);
      canvas.width = Math.round(canvas.clientWidth * dpr); canvas.height = Math.round(canvas.clientHeight * dpr);
    };
    new ResizeObserver(size).observe(canvas); size();

    // pos 0..1 runs from the raised view to eye level. It swings slowly back and forth on its own,
    // follows the cursor's left-right position over the piece, then picks the swing up from there.
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const SWING = 16;  // seconds for one full swing there and back (slower and calmer, 22 Dec)
    let pos = still ? .5 : 0, target = null, lastMove = 0, clock = 0;
    addEventListener('pointermove', e => {
      const r = stage.getBoundingClientRect();
      if (e.clientY < r.top || e.clientY > r.bottom || e.clientX < r.left || e.clientX > r.right) return;
      target = Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)); lastMove = performance.now();
      stage.classList.add('used');
    }, { passive: true });

    const pick = k => { for (let d = 0; d < N; d++) { if (frames[k - d]) return [k - d, d]; if (frames[k + d]) return [k + d, d]; } return [-1, 0]; };
    const draw = () => {
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      const f = pos * (N - 1), base = Math.max(0, Math.min(N - 2, Math.floor(f))), t = f - base;
      const [a, off] = pick(base);
      if (a < 0) return;
      const fa = frames[a], fb = off === 0 ? frames[base + 1] : null;
      const s = Math.min(canvas.width / fa.width, canvas.height / fa.height);
      const w = fa.width * s, h = fa.height * s, x = (canvas.width - w) / 2, y = (canvas.height - h) / 2;
      ctx.globalAlpha = 1; ctx.drawImage(fa, x, y, w, h);
      if (fb && t > .01) { ctx.globalAlpha = t; ctx.drawImage(fb, x, y, w, h); ctx.globalAlpha = 1; }
    };
    let last = performance.now();
    const tick = () => {
      requestAnimationFrame(tick);
      const now = performance.now(), dt = Math.min(.1, (now - last) / 1000); last = now;
      if (document.hidden || !page || getComputedStyle(page).visibility === 'hidden') return;
      const r = stage.getBoundingClientRect();
      if (r.bottom < 0 || r.top > innerHeight) return;
      let goal;
      if (target !== null && now - lastMove < 1800) goal = target;
      else {
        if (target !== null) {   // the hand has left: carry on swinging from where it stopped
          clock = Math.acos(Math.max(-1, Math.min(1, 1 - 2 * pos))) * SWING / (Math.PI * 2); target = null;
        }
        if (!still) clock += dt;
        goal = still ? pos : .5 - .5 * Math.cos(clock * Math.PI * 2 / SWING);
      }
      pos += (goal - pos) * Math.min(1, dt * 2.5);
      draw();
    };
    tick();
  }
}
