{
  /* The glass cube, rebuilt in 3D from Tian's three photographs.
     Each glass wall takes its drawing from the photo, unwarped from the
     four corners of that wall, with the white background made transparent. */
  const canvas = document.getElementById('cube');
  const stage = document.getElementById('stage');
  if (!window.THREE || !canvas) {
    if (stage) stage.innerHTML = '<img src="assets/cube/cube-31.jpg" alt="Glass cube with ink drawings" style="width:100%;height:100%;object-fit:contain">';
  } else {
    const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
    renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(30, 1, .1, 50);
    camera.position.set(0, 1.45, 4.3);
    camera.lookAt(0, .38, 0);

    scene.add(new THREE.AmbientLight(0xffffff, .75));
    const sun = new THREE.DirectionalLight(0xfff4e6, .65); sun.position.set(2, 3, 2.5); scene.add(sun);

    const cube = new THREE.Group(); scene.add(cube);
    const S = 1, H = .92, P = .075; // side, wall height, post thickness

    // base: white board on chipboard
    const box = (w, h, d, color, y) => {
      const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color, roughness: .9 }));
      m.position.y = y; cube.add(m); return m;
    };
    box(1.5, .025, 1.4, 0xf3efe6, .0125);
    box(1.46, .018, 1.36, 0xc9ab80, -.009);

    // soft shadow
    const sh = document.createElement('canvas'); sh.width = sh.height = 128;
    const g = sh.getContext('2d'), grd = g.createRadialGradient(64, 64, 10, 64, 64, 64);
    grd.addColorStop(0, 'rgba(70,50,30,.28)'); grd.addColorStop(1, 'rgba(70,50,30,0)');
    g.fillStyle = grd; g.fillRect(0, 0, 128, 128);
    const shadow = new THREE.Mesh(new THREE.PlaneGeometry(2.6, 2.3), new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(sh), transparent: true, depthWrite: false }));
    shadow.rotation.x = -Math.PI / 2; shadow.position.y = -.019; scene.add(shadow);

    // oak posts with a little grain
    const wood = document.createElement('canvas'); wood.width = 64; wood.height = 256;
    const wx = wood.getContext('2d'); wx.fillStyle = '#c99d62'; wx.fillRect(0, 0, 64, 256);
    for (let i = 0; i < 40; i++) { wx.fillStyle = `rgba(${120 + Math.random() * 40},${80 + Math.random() * 30},40,${.08 + Math.random() * .12})`; wx.fillRect(Math.random() * 64, 0, 1 + Math.random() * 3, 256); }
    const oak = new THREE.MeshStandardMaterial({ map: new THREE.CanvasTexture(wood), roughness: .75 });
    for (const [x, z] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(P, H, P), oak);
      post.position.set(x * (S / 2), .025 + H / 2, z * (S / 2)); cube.add(post);
    }

    // glass + drawings
    const glassMat = new THREE.MeshStandardMaterial({ color: 0xd8ebe4, transparent: true, opacity: .1, roughness: .05, side: THREE.DoubleSide, depthWrite: false });
    const edgeMat = new THREE.LineBasicMaterial({ color: 0x8fb3a6, transparent: true, opacity: .75 });

    // Each wall's drawing, flattened from Tian's photographs and cleaned of what showed through the
    // glass (the other panes' edges and the far walls' panels), stored as grey ink: white = clear glass.
    const walls = [
      { img: 'wall-garden', pos: [0, 0, 1], rot: 0 },
      { img: 'wall-text', pos: [1, 0, 0], rot: Math.PI / 2 },
      { img: 'wall-text', pos: [0, 0, -1], rot: Math.PI },
      { img: 'wall-garden', pos: [-1, 0, 0], rot: -Math.PI / 2 },
    ];

    const inkCache = {};
    const loadInk = name => inkCache[name] || (inkCache[name] = new Promise(res => {
      const im = new Image();
      im.onload = () => {
        const c = document.createElement('canvas'); c.width = im.width; c.height = im.height;
        const x = c.getContext('2d'); x.drawImage(im, 0, 0);
        const d = x.getImageData(0, 0, c.width, c.height), p = d.data;
        for (let i = 0; i < p.length; i += 4) { const a = 255 - p[i]; p[i] = p[i + 1] = p[i + 2] = 28; p[i + 3] = a; }
        x.putImageData(d, 0, 0);
        const t = new THREE.CanvasTexture(c); t.minFilter = THREE.LinearMipmapLinearFilter; t.anisotropy = renderer.capabilities.getMaxAnisotropy();
        res(t);
      };
      im.src = `assets/cube/${name}.jpg?v=4`;
    }));

    walls.forEach(wl => {
      const w = S - P * .6, h = H - .02;
      const holder = new THREE.Group();
      holder.position.set(wl.pos[0] * S / 2, .025 + H / 2, wl.pos[2] * S / 2);
      holder.rotation.y = wl.rot; cube.add(holder);

      const pane = new THREE.Mesh(new THREE.PlaneGeometry(S, H), glassMat); holder.add(pane);
      const edges = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.PlaneGeometry(S, H)), edgeMat); holder.add(edges);

      loadInk(wl.img).then(t => {
        const mat = new THREE.MeshBasicMaterial({ map: t, transparent: true, side: THREE.DoubleSide, depthWrite: false, opacity: .92 });
        const ink = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat); ink.position.z = .002; holder.add(ink);
      });
    });
    cube.rotation.y = -.55;

    /* ---------- turning with the cursor's direction ---------- */
    let vel = .0025, drift = 1, lastX = null, lastT = 0;
    const near = e => {
      const r = stage.getBoundingClientRect(), m = r.width * .12;
      return e.clientX > r.left - m && e.clientX < r.right + m && e.clientY > r.top - m && e.clientY < r.bottom + m;
    };
    addEventListener('pointermove', e => {
      const now = performance.now();
      if (lastX !== null && now - lastT < 120 && near(e)) {
        const dx = e.clientX - lastX;
        vel += dx * (e.pointerType === 'touch' ? .0009 : .00045);
        vel = Math.max(-.09, Math.min(.09, vel));
        if (Math.abs(dx) > 1) { drift = Math.sign(dx); stage.classList.add('used'); }
      }
      lastX = e.clientX; lastT = now;
    }, { passive: true });

    let baseZ = 4.3;
    const size = () => {
      const w = canvas.clientWidth, h = canvas.clientHeight;
      if (!w || !h) return;
      renderer.setSize(w, h, false); camera.aspect = w / h;
      baseZ = stage.clientWidth / stage.clientHeight < .9 ? 4.6 : 3.7;
      camera.updateProjectionMatrix();
      if (typeof flyApply === "function") { flyApply(); renderer.render(scene, camera); } // repaint at once so a resize never flashes blank
    };
    const ro = new ResizeObserver(size); ro.observe(canvas); size();

    const home = document.getElementById('home');
    const front = home.querySelector('.front');
    const fade = [...home.querySelectorAll('.intro, .practice, .hint')];
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;

    /* ---------- scroll on Home flies into the spinning cube, then on to Works ---------- */
    /* ---------- a click or tap anywhere on Home flies into the spinning cube; Works slides in behind a wooden frame ---------- */
    let z = 0, flyStart = 0, leaving = false, r0 = null, o0 = null, rotStart = 0, rotTarget = 0;
    const FLY = still ? 1 : 1500;     // ms
    front.addEventListener('click', e => {
      if (flyStart || e.target.closest('a, button, [data-go], .dock, input, textarea')) return;
      if (!document.body.classList.contains('at-home') || (getSelection && String(getSelection()).length)) return;
      flyStart = performance.now(); stage.classList.add('used');
      // turn on, in the direction it is already spinning, until a text wall faces us square-on
      rotStart = cube.rotation.y;
      const dir = drift >= 0 ? 1 : -1, faces = [-Math.PI / 2, Math.PI];   // text walls at +x and -z
      let best = null;
      for (let k = -3; k <= 3; k++) for (const f of faces) {
        const th = f + k * 2 * Math.PI, d = (th - rotStart) * dir;
        if (d > .35 && (best === null || d < (best - rotStart) * dir)) best = th; }
      rotTarget = best;
    });
    addEventListener('pagechange', e => {
      if (e.detail === 'home') { z = 0; flyStart = 0; leaving = false; vel = .0025; flyApply(); }
    });

    const ease = t => t * t * (3 - 2 * t);
    const lerp1 = (a, b, t) => a + (b - a) * t;
    var flyApply = () => {
      const t = ease(z);
      // the canvas grows from its place on the page to the full screen
      if (z > 0) {
        if (!r0) { r0 = stage.getBoundingClientRect(); o0 = stage.getBoundingClientRect(); }
        const g = ease(Math.min(1, z / .35));
        // the stage is transformed, so 'fixed' is measured from the stage, not the window: subtract its corner
        Object.assign(canvas.style, {
          position: 'fixed', zIndex: 5,
          left: (lerp1(r0.left, 0, g) - o0.left) + 'px', top: (lerp1(r0.top, 0, g) - o0.top) + 'px',
          width: lerp1(r0.width, innerWidth, g) + 'px', height: lerp1(r0.height, innerHeight, g) + 'px',
          opacity: String(lerp1(.62, 1, g))
        });
      } else {
        r0 = null; canvas.removeAttribute('style');
      }
      fade.forEach(el => { el.style.opacity = String(Math.max(0, 1 - z * 4)); });
      // camera comes down to eye level and moves straight in, level with the floor, towards the text wall,
      // aiming at the clear glass between its two panels, so the last frame is open glass, then Works slides in
      const tx = (.615 - .5) * (S - P * .6), ty = .025 + H * .47, tz = S / 2;
      const lv = ease(Math.min(1, t / .55));             // levelling out happens in the first half
      camera.up.set(0, 1, 0);
      camera.position.set(lerp1(0, tx, t), lerp1(1.45, ty, lv), lerp1(baseZ, tz - .02, t));
      camera.lookAt(lerp1(0, tx, lv), lerp1(.38, ty, lv), lerp1(0, tz - 3, lv));
      camera.fov = lerp1(30, 50, t * t); camera.updateProjectionMatrix();
    };

    let lastT0 = performance.now();
    const tick = () => {
      requestAnimationFrame(tick);
      const now0 = performance.now(), dt = Math.min(.1, (now0 - lastT0) / 1000); lastT0 = now0;
      if (document.hidden || getComputedStyle(home).visibility === 'hidden') return;
      const idle = still ? 0 : .0022 * drift;
      vel += (idle - vel) * .025;          // ease back to a slow drift in the last direction
      cube.rotation.y += vel;
      if (flyStart) {   // the cube settles square-on to a text wall while the camera levels out and moves in
        const p = Math.min(1, (now0 - flyStart) / FLY); z = p;
        const r = 1 - Math.pow(1 - Math.min(1, p / .6), 3);
        cube.rotation.y = rotStart + (rotTarget - rotStart) * r; vel = 0; }
      flyApply();
      if (flyStart && z > .86 && !leaving) { leaving = true; window.goPage && window.goPage('works', 'slide'); }
      renderer.render(scene, camera);
    };
    tick();
  }
}
