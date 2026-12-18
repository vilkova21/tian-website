{
  /* The glazed stoneware peak, turned from Tian's 26 hand-held photographs.
     Each frame is a colour JPEG plus an alpha mask (the kitchen background
     was cut away), composited once into an offscreen canvas.
     Moving the cursor across it turns it that way; it then eases back to a
     slow drift in the last direction, like the cube on the home page. */
  const canvas = document.getElementById('peak');
  const stage = document.getElementById('peakStage');
  const page = document.getElementById('works');
  if (canvas) {
    const N = 26, frames = new Array(N);
    let loaded = 0, started = false;
    const pad = n => String(n).padStart(2, '0');
    const img = src => new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = src; });
    const loadAll = () => {
      if (started) return; started = true;
      for (let k = 0; k < N; k++) {
        Promise.all([img(`assets/peak/s${pad(k)}.jpg`), img(`assets/peak/m${pad(k)}.png`)]).then(([c, m]) => {
          if (!c || !m) return;
          const o = document.createElement('canvas'); o.width = c.width; o.height = c.height;
          const g = o.getContext('2d');
          g.drawImage(c, 0, 0);
          g.globalCompositeOperation = 'destination-in';
          g.drawImage(m, 0, 0);
          frames[k] = o; loaded++;
        });
      }
    };
    // start loading once the page is idle, or straight away if Works is opened first
    setTimeout(loadAll, 1500);
    addEventListener('hashchange', () => { if (location.hash === '#works') loadAll(); });
    if (location.hash === '#works') loadAll();

    const ctx = canvas.getContext('2d');
    let W = 0, H = 0, dpr = 1;
    const size = () => {
      dpr = Math.min(devicePixelRatio || 1, 2);
      W = canvas.clientWidth; H = canvas.clientHeight;
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    };
    new ResizeObserver(size).observe(canvas); size();

    // shadow under the piece
    const shadow = document.createElement('canvas'); shadow.width = 256; shadow.height = 64;
    {
      const g = shadow.getContext('2d'), grd = g.createRadialGradient(128, 32, 4, 128, 32, 128);
      grd.addColorStop(0, 'rgba(60,45,30,.55)'); grd.addColorStop(1, 'rgba(60,45,30,0)');
      g.setTransform(1, 0, 0, .25, 0, 24); g.fillStyle = grd; g.fillRect(0, 0, 256, 256);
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
        vel += dx * (e.pointerType === 'touch' ? .0009 : .00045) * PER;
        vel = Math.max(-.09 * PER, Math.min(.09 * PER, vel));
        if (Math.abs(dx) > 1) { drift = Math.sign(dx); stage.classList.add('used'); }
      }
      lastX = e.clientX; lastT = now;
    }, { passive: true });

    const wrap = k => ((k % N) + N) % N;
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const draw = () => {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      const a = wrap(Math.floor(pos)), b = wrap(a + 1), t = pos - Math.floor(pos);
      const fa = frames[a] || frames.find(Boolean);
      if (!fa) return;
      const fb = frames[b];
      const s = Math.min(canvas.width / fa.width, canvas.height / fa.height) * .86;
      const w = fa.width * s, h = fa.height * s, x = (canvas.width - w) / 2;
      // hover: a slow bob plus a slight sway; the shadow stays on the ground and breathes with the height
      const tm = performance.now() / 1000, bob = still ? 0 : Math.sin(tm * 1.1);   // -1 .. 1
      const lift = h * (.10 + .035 * bob);
      const ground = canvas.height * .93;
      const y = ground - h * .95 - lift;
      const k = 1 - (lift / h - .065) * 2.2;                  // higher = smaller, fainter shadow
      ctx.globalAlpha = Math.max(.25, .55 * k);
      const sw = w * .7 * k;
      ctx.drawImage(shadow, (canvas.width - sw) / 2, ground - h * .05, sw, h * .1);
      ctx.globalAlpha = 1;
      ctx.save();
      ctx.translate(canvas.width / 2, y + h);
      ctx.rotate(still ? 0 : Math.sin(tm * .7) * .012);
      ctx.translate(-canvas.width / 2, -(y + h));
      ctx.drawImage(fa, x, y, w, h);
      if (fb && t > .02) { ctx.globalAlpha = t; ctx.drawImage(fb, x, y, w, h); ctx.globalAlpha = 1; }
      ctx.restore();
    };
    const tick = () => {
      requestAnimationFrame(tick);
      if (document.hidden || !page || getComputedStyle(page).visibility === 'hidden') return;
      const r = stage.getBoundingClientRect();
      if (r.bottom < 0 || r.top > innerHeight) return;
      const idle = still ? 0 : .0022 * PER * drift;
      vel += (idle - vel) * .025;
      pos += vel;
      draw();
    };
    tick();
  }
}
