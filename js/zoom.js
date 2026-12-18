{
  /* Works opener: as the page scrolls, the painting grows from the whole
     sheet into the two trees at its centre, so the repeated 化 characters
     and the paper fibre fill the screen. A sharper crop of the centre is
     laid over the whole image once it's large enough to need it. */
  const zoom = document.getElementById('zoom');
  const art = document.getElementById('zoomArt');
  const title = document.getElementById('zoomTitle');
  const cap = document.getElementById('zoomCap');
  const scroller = zoom && zoom.closest('.front');
  if (zoom && art && scroller) {
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const ease = t => t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
    let ticking = false;
    const update = () => {
      ticking = false;
      const range = zoom.offsetHeight - scroller.clientHeight;
      const p = Math.max(0, Math.min(1, scroller.scrollTop / Math.max(range, 1)));
      // end scale: the trees panel (about 25% of the sheet's width) spans ~80% of the screen
      const end = still ? 1 : Math.max(2.4, (scroller.clientWidth * .8) / (art.offsetWidth * .25), (scroller.clientHeight * .5) / (art.offsetHeight * .16));
      const s = 1 + (end - 1) * ease(p);
      art.style.transform = `scale(${s})`;
      art.classList.toggle('near', s > 1.8);
      title.style.opacity = String(Math.max(0, 1 - p * 3));
      title.style.transform = `translateY(${-p * 80}px)`;
      cap.classList.toggle('on', p > .85);
    };
    const onScroll = () => { if (!ticking) { ticking = true; requestAnimationFrame(update); } };
    scroller.addEventListener('scroll', onScroll, { passive: true });
    addEventListener('resize', onScroll);
    update();
  }
}
