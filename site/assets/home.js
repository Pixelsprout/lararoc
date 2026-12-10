(() => {
  const tabs = [...document.querySelectorAll('[data-tab]')];
  const panels = [...document.querySelectorAll('[data-panel]')];

  function select(tab) {
    tabs.forEach((t) => {
      t.setAttribute('aria-selected', String(t === tab));
      t.tabIndex = t === tab ? 0 : -1;
    });
    panels.forEach((p) => p.classList.toggle('on', p.dataset.panel === tab.dataset.tab));
  }

  tabs.forEach((tab, i) => {
    tab.addEventListener('click', () => select(tab));
    tab.addEventListener('keydown', (e) => {
      const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
      if (!step) return;
      e.preventDefault();
      const next = tabs[(i + step + tabs.length) % tabs.length];
      select(next);
      next.focus();
    });
  });
})();

// The request flow in the hero: one timeline that loops, so the packet never jumps.
(() => {
  const flow = document.querySelector('[data-flow]');
  if (!flow) return;
  const track = flow.querySelector('.track');
  const nodes = [...track.querySelectorAll('.node')];
  const anchors = nodes.map((n) => n.querySelector('[data-anchor]'));
  const lines = [...track.querySelectorAll('[data-l]')];
  const packet = track.querySelector('.packet');
  const say = flow.querySelector('.say');
  const pause = flow.querySelector('.flow-pause');
  const narrow = matchMedia('(max-width: 860px)');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const handler = 3;

  // Each step lasts d ms. A step with from and to moves the packet; a step with at holds it on a node.
  const steps = [
    { d: 900, at: 0, pill: 'GET /notes/42', text: 'A visitor opens note 42.' },
    { d: 800, from: 0, to: 1, pill: 'GET /notes/42' },
    { d: 1300, at: 1, pill: 'GET /notes/42', text: 'Laravel Rust accepts the request and loads the session.' },
    { d: 700, from: 1, to: 2, pill: 'GET /notes/42' },
    { d: 1300, at: 2, pill: 'Request', text: 'The lararoc host hands the request to your handler, which is written in Roc.' },
    { d: 800, from: 2, to: 3, pill: 'Request' },
    { d: 1700, at: 3, line: 1, pill: 'Request', text: '<code>request.model!</code> loads note 42 from the database, through Laravel Rust. A missing note is a 404.' },
    { d: 1700, at: 3, line: 2, pill: 'Allow', text: '<code>Auth.authorize!</code> asks a pure policy function. Anyone but the owner would get a 403 here.' },
    { d: 1500, at: 3, line: 3, pill: 'Inertia.Page', text: '<code>Inertia.render</code> builds the page as a plain value.' },
    { d: 1400, from: 3, to: 0, pill: '200 OK', ok: true, text: 'Laravel Rust sends the page back.' },
    { d: 1800, at: 0, pill: '200 OK', ok: true, text: 'On the ramp of Laravel\'s benchmark, lararoc\'s median request took 0.59 ms.', fadeOut: true },
  ];
  let start = 0;
  for (const s of steps) { s.t = start; start += s.d; }
  const total = start;
  const still = steps.find((s) => s.line === 2);

  let points = [];
  function measure() {
    const box = track.getBoundingClientRect();
    points = anchors.map((a) => {
      const r = a.getBoundingClientRect();
      const x = r.left - box.left + r.width / 2;
      // In the row the pill sits above each icon. In the column the dot sits on the icon.
      return narrow.matches ? { x, y: r.top - box.top + r.height / 2 } : { x, y: r.top - box.top - 8 };
    });
  }

  const ease = (u) => (u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2);

  let shown = null;
  function draw(t, animateText) {
    const step = steps.findLast((s) => s.t <= t);
    const u = (t - step.t) / step.d;
    let pos, active;
    if (step.from !== undefined) {
      const a = points[step.from], b = points[step.to], k = ease(u);
      pos = { x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k };
      active = points.findIndex((p) => Math.hypot(p.x - pos.x, p.y - pos.y) < 40);
    } else {
      pos = points[step.at];
      active = step.at;
    }
    let opacity = 1;
    if (step === steps[0]) opacity = Math.min(1, u * 3);
    if (step.fadeOut) opacity = Math.min(1, (1 - u) * 3);
    packet.style.setProperty('--x', `${pos.x}px`);
    packet.style.setProperty('--y', `${pos.y}px`);
    packet.style.setProperty('--o', opacity);
    if (packet.textContent !== step.pill) packet.textContent = step.pill;
    packet.classList.toggle('ok', Boolean(step.ok));
    nodes.forEach((n, k) => n.classList.toggle('on', k === active || (k === handler && step.at === handler)));
    lines.forEach((l) => l.classList.toggle('on', Number(l.dataset.l) === step.line));
    if (step.text && shown !== step) {
      shown = step;
      say.innerHTML = step.text;
      if (animateText) say.animate([{ opacity: 0, transform: 'translateY(4px)' }, { opacity: 1, transform: 'none' }], { duration: 350, easing: 'ease-out' });
    }
  }

  // The flow has no hover pause: the pointer often rests on the hero, and the flow then looked stalled.
  let t = 0, last = 0, frame = 0, paused = false;
  function tick(now) {
    // A long gap, such as a background tab, moves the timeline on by at most 50 ms.
    t = (t + Math.min(Math.max(now - last, 0), 50)) % total;
    last = now;
    draw(t, true);
    frame = requestAnimationFrame(tick);
  }

  function update() {
    cancelAnimationFrame(frame);
    pause.hidden = reduced.matches;
    if (reduced.matches) {
      draw(still.t + 1, false);
      return;
    }
    pause.textContent = paused ? 'Play' : 'Pause';
    pause.setAttribute('aria-pressed', String(paused));
    if (paused) {
      draw(t, false);
    } else {
      last = performance.now();
      frame = requestAnimationFrame(tick);
    }
  }

  function remeasure() {
    measure();
    if (reduced.matches || paused) update();
  }

  pause.addEventListener('click', () => { paused = !paused; update(); });
  reduced.addEventListener('change', update);
  narrow.addEventListener('change', remeasure);
  addEventListener('resize', remeasure);
  document.fonts?.ready.then(remeasure);
  measure();
  update();
})();

(() => {
  const race = document.querySelector('[data-race]');
  if (!race) return;
  new IntersectionObserver((entries, observer) => {
    if (entries.some((e) => e.isIntersecting)) {
      race.classList.add('go');
      observer.disconnect();
    }
  }, { threshold: 0.4 }).observe(race);
})();
