{
  /* The glazed stoneware peak, turned from Tian's hand-held photographs.
     23 photos shot from the same height were cut out, pinned at the tip,
     scaled consistently and evened out in exposure, then
     in-between frames were generated from the motion between neighbours
     (optical flow), giving 58 evenly spaced frames for one smooth turn.
     Each file holds the colour on the left and the cut-out mask on the right.
     Moving the cursor across it turns it that way; it then eases back to a
     slow drift in the last direction, like the cube on the home page. */
  const canvas = document.getElementById('peak');
  const stage = document.getElementById('peakStage');
  const page = document.getElementById('works');
  if (canvas) {
    const N = 58, frames = new Array(N);
    let started = false;
    const name = k => `assets/peak/p${String(k).padStart(3, '0')}.jpg`;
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
      // coarse frames first (every 6th), then fill in, so it can turn straight away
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
    setTimeout(loadAll, 1500);
    addEventListener('hashchange', () => { if (location.hash === '#works') loadAll(); });
    if (location.hash === '#works') loadAll();

    const ctx = canvas.getContext('2d');
    const size = () => {
      const dpr = Math.min(devicePixelRatio || 1, 2);
      canvas.width = Math.round(canvas.clientWidth * dpr); canvas.height = Math.round(canvas.clientHeight * dpr);
    };
    new ResizeObserver(size).observe(canvas); size();

    // soft shadow under the piece
    const shadow = document.createElement('canvas'); shadow.width = 256; shadow.height = 64;
    {
      const g = shadow.getContext('2d'), grd = g.createRadialGradient(128, 128, 4, 128, 128, 128);
      grd.addColorStop(0, 'rgba(60,45,30,.32)'); grd.addColorStop(1, 'rgba(60,45,30,0)');
      g.setTransform(1, 0, 0, .25, 0, 0); g.fillStyle = grd; g.fillRect(0, 0, 256, 256);
    }

    let pos = 0, vel = 0, drift = 1, lastX = null, lastT = 0;
    const PER = N / (Math.PI * 2);            // frames per radian, to match the cube's feel
    const near = e => {
      const r = stage.getBoundingClientRect(), m = r.width * .12;
      return e.clientX > r.left - m && e.clientX < r.right + m && e.clientY > r.top - m && e.clientY < r.bottom + m;
    };
    addEventListener('pointermove', e => {
      const now = performance.now();
      if (lastX !== null && now - lastT < 120 && near(e)) {
        const dx = e.clientX - lastX;
        vel += dx * (e.pointerType === 'touch' ? .0004 : .0002) * PER;
        vel = Math.max(-.035 * PER, Math.min(.035 * PER, vel));
        if (Math.abs(dx) > 1) { drift = Math.sign(dx); stage.classList.add('used'); }
      }
      lastX = e.clientX; lastT = now;
    }, { passive: true });

    const wrap = k => ((k % N) + N) % N;
    // nearest loaded frame at or before k (while the fine frames are still arriving)
    const pick = k => { for (let d = 0; d < N; d++) if (frames[wrap(k - d)]) return [wrap(k - d), d]; return [-1, 0]; };
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const draw = () => {
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      const base = Math.floor(pos), t = pos - base;
      const [a, back] = pick(base);
      if (a < 0) return;
      const fa = frames[a], fb = back === 0 && a !== N - 1 ? frames[wrap(base + 1)] : null;   // no blend across the loop join
      const s = Math.min(canvas.width / fa.width, canvas.height / fa.height);
      const w = fa.width * s, h = fa.height * s, x = (canvas.width - w) / 2, y = (canvas.height - h) / 2;
      ctx.globalAlpha = 1;
      ctx.drawImage(shadow, x + w * .16, y + h * .815, w * .68, h * .08);
      ctx.drawImage(fa, x, y, w, h);
      if (fb && t > .05) { ctx.globalAlpha = t; ctx.drawImage(fb, x, y, w, h); ctx.globalAlpha = 1; }
    };
    const tick = () => {
      requestAnimationFrame(tick);
      if (document.hidden || !page || getComputedStyle(page).visibility === 'hidden') return;
      const r = stage.getBoundingClientRect();
      if (r.bottom < 0 || r.top > innerHeight) return;
      const idle = still ? 0 : .0008 * PER * drift;
      vel += (idle - vel) * .018;
      pos += vel;
      draw();
    };
    tick();
  }
}
