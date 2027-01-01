// Makes the simulated nanodi menu on the home page respond: pick a channel,
// star favourites, search, play/pause/stop, and open or close the menu from
// the menu-bar icon. It plays no sound and makes no network requests.
(() => {
  const demo = document.querySelector(".demo");
  if (!demo) return;

  const $ = (selector) => demo.querySelector(selector);
  const screen = $(".demo-screen");
  const menu = $(".demo-menu");
  const icon = $(".demo-nanodi");
  const list = $(".channels");
  const search = $(".search input");
  const np = $(".np");
  const npArtist = $(".np-artist");
  const npTitle = $(".np-title");
  const npTime = $(".np-time");
  const npUp = $(".np-up");
  const npDown = $(".np-down");
  const toggle = $(".np-toggle");
  const clock = $(".demo-clock");

  // Made-up artists and tracks: [artist, title, length in seconds].
  const tracks = [
    ["Lumen Harbour", "Northern Drift", 272],
    ["Kessa Vale", "Slow Tides", 318],
    ["Orbit & Fern", "Paper Satellites", 245],
    ["Marrow Lane", "Glasshouse", 296],
    ["Tessellate", "Night Signals", 341],
    ["Aurel Moss", "Coastline", 287],
    ["Hollow Pines", "Amber Skies", 263],
    ["Seraph Row", "Faraway Lights", 305],
    ["Vela Bloom", "After Hours", 254],
    ["Cinder Bay", "Weightless", 279],
    ["Nils Arden", "Open Water", 330],
    ["Moth & Mirror", "Satellite Hearts", 268],
  ];

  const rows = [...list.children].map((el) => ({ el, name: el.dataset.name }));
  let current = rows.find((row) => row.el.classList.contains("is-current")) || null;
  let playing = current !== null;
  let track = {
    artist: npArtist.textContent,
    title: npTitle.textContent,
    duration: Number(np.dataset.duration),
    elapsed: Number(np.dataset.elapsed),
  };

  const random = (min, max) => min + Math.floor(Math.random() * (max - min + 1));
  const time = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

  // Like tuning in to a radio station: a new channel is usually mid-track.
  function nextTrack(fromStart) {
    let pick;
    do pick = tracks[random(0, tracks.length - 1)];
    while (pick[0] === track.artist);
    const [artist, title, duration] = pick;
    track = { artist, title, duration, elapsed: fromStart ? 0 : random(5, Math.floor(duration * 0.6)) };
    npUp.textContent = random(8, 90);
    npDown.textContent = random(0, 9);
  }

  function showTrack() {
    npArtist.textContent = track.artist;
    npTitle.textContent = track.title;
    npTime.textContent = `${time(track.elapsed)} / ${time(track.duration)}`;
  }

  // The same order as AppState.filteredChannels: filter by the search text,
  // move the playing channel first, then list favourites before the rest.
  function render() {
    const query = search.value.trim().toLowerCase();
    let shown = rows
      .filter((row) => row.name.toLowerCase().includes(query))
      .sort((a, b) => a.name.localeCompare(b.name));
    if (current && shown.includes(current)) {
      shown = [current, ...shown.filter((row) => row !== current)];
    }
    const isFav = (row) => row.el.classList.contains("is-fav");
    shown = [...shown.filter(isFav), ...shown.filter((row) => !isFav(row))];

    const focused = document.activeElement;
    for (const row of rows) {
      row.el.hidden = !shown.includes(row);
      row.el.classList.toggle("is-current", row === current);
    }
    for (const row of shown) list.appendChild(row.el);
    if (focused && list.contains(focused)) focused.focus({ preventScroll: true });

    demo.classList.toggle("is-playing", playing);
    toggle.setAttribute("aria-label", playing ? "Pause" : "Play");
    np.hidden = current === null;
    if (current) {
      np.style.setProperty("--h", current.el.style.getPropertyValue("--h"));
      showTrack();
    }
  }

  list.addEventListener("click", (event) => {
    const li = event.target.closest("li");
    if (!li) return;
    const star = event.target.closest(".ch-star");
    if (star) {
      star.setAttribute("aria-pressed", li.classList.toggle("is-fav"));
    } else if (event.target.closest(".ch-play")) {
      const row = rows.find((r) => r.el === li);
      if (row !== current) {
        current = row;
        nextTrack(false);
        list.scrollTop = 0;
      }
      playing = true;
    }
    render();
  });

  toggle.addEventListener("click", () => {
    playing = !playing;
    render();
  });

  $(".np-stop").addEventListener("click", () => {
    current = null;
    playing = false;
    render();
  });

  search.addEventListener("input", render);

  // The real menu opens centred under its icon, as far as the screen allows.
  function place() {
    const s = screen.getBoundingClientRect();
    const i = icon.getBoundingClientRect();
    const width = menu.offsetWidth;
    const centre = i.left + i.width / 2 - s.left;
    menu.style.left = `${Math.max(8, Math.min(centre - width / 2, s.width - width - 8))}px`;
    menu.style.right = "auto";
  }

  icon.addEventListener("click", () => {
    const open = menu.hidden;
    menu.hidden = !open;
    icon.classList.toggle("is-open", open);
    icon.setAttribute("aria-expanded", open);
    if (open) place();
  });
  window.addEventListener("resize", place);

  // The track plays on air whether or not you are listening, as on the radio.
  setInterval(() => {
    if (!current) return;
    track.elapsed += 1;
    if (track.elapsed >= track.duration) nextTrack(true);
    showTrack();
  }, 1000);

  function updateClock() {
    clock.textContent = new Date()
      .toLocaleString(undefined, { weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit" })
      .replace(/,/g, "");
  }
  setInterval(updateClock, 15000);

  updateClock();
  place();
  render();
})();
