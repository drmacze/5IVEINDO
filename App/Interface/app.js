"use strict";

const glyphs = {
  home: '<path d="m3 11 9-8 9 8v9H3z"/><path d="M9 20v-6h6v6"/>',
  shop: '<path d="M4 8h16l1 13H3z"/><path d="M8 9V6a4 4 0 0 1 8 0v3"/>',
  box: '<path d="M3 8h18v4H3zM5 12v9h14v-9M12 8v13"/><path d="M12 8H8a2 2 0 1 1 2-2zM12 8h4a2 2 0 1 0-2-2z"/>',
  map: '<path d="M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3zM9 3v15m6-12v15"/>',
  shield: '<path d="M12 22s7-3 7-10V5l-7-3-7 3v7c0 7 7 10 7 10z"/><path d="m9 12 2 2 4-4"/>',
  book: '<path d="M3 4h6a3 3 0 0 1 3 3v14a3 3 0 0 0-3-3H3zm18 0h-6a3 3 0 0 0-3 3v14a3 3 0 0 1 3-3h6z"/>',
  help: '<circle cx="12" cy="12" r="9"/><path d="M9 9a3 3 0 0 1 6 0c0 2-3 2-3 5m0 3h.01"/>',
  settings: '<path d="M4 7h16M4 12h16M4 17h16M8 5v4m8 1v4m-6 1v4"/>',
  user: '<circle cx="12" cy="8" r="3"/><path d="M5 21v-2a5 5 0 0 1 5-5h4a5 5 0 0 1 5 5v2"/>',
  arrow: '<path d="M4 12h15m-5-5 5 5-5 5"/>',
  play: '<path d="M7 4v16l13-8z"/>',
  copy: '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2"/>',
  lock: '<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3m-4 5v2"/>',
  search: '<circle cx="10.5" cy="10.5" r="5.5"/><path d="m15 15 5 5"/>',
  external: '<path d="M14 4h6v6m0-6-9 9"/><path d="M20 13v5a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h5"/>',
  people: '<circle cx="9" cy="8" r="3"/><path d="M3 20v-2a5 5 0 0 1 5-5h2a5 5 0 0 1 5 5v2m0-15a3 3 0 0 1 0 6m3 3a4 4 0 0 1 3 4v2"/>',
  eye: '<path d="M2 12s4-6 10-6 10 6 10 6-4 6-10 6-10-6-10-6z"/><circle cx="12" cy="12" r="2.5"/>',
  camera: '<path d="M3 7h4l2-3h6l2 3h4v13H3z"/><circle cx="12" cy="13" r="3"/>',
  grid: '<path d="M4 4h6v6H4zm10 0h6v6h-6zM4 14h6v6H4zm10 0h6v6h-6z"/>',
  vehicle: '<path d="m5 11 2-5h10l2 5m-16 0h18v7H3zm2 7v2m14-2v2M7 14h1m8 0h1"/>',
  target: '<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2"/><path d="M12 3v3m0 12v3M3 12h3m12 0h3"/>',
  star: '<path d="m12 3 2.6 5.6 6.2.8-4.5 4.5 1.1 6.2-5.4-3-5.4 3 1.1-6.2-4.5-4.5 6.2-.8z"/>'
};

const pages = [
  ["home","Beranda","home"], ["shop","Shop","shop"], ["gacha","Gacha","box"],
  ["maps","Maps","map"], ["rules","Rules","shield"], ["guide","Cara Main","book"],
  ["help","FAQ / Help","help"], ["settings","Settings","settings"]
];
const filters = [["Semua","grid"],["Kendaraan","vehicle"],["Senjata","target"],["Limited","lock"],["Special","star"]];

let category = "Semua";
let active = "home";
const historyPages = [];
let soundEnabled = true;
let lastFocus = 0;
let noticeTimer;
let previousProfile;
const byId = id => document.getElementById(id);

function icon(glyph) {
  return '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false">' + glyphs[glyph] + '</svg>';
}

function notice(message) {
  const element = byId("notice");
  element.textContent = message;
  element.hidden = !message;
  clearTimeout(noticeTimer);
  if (message) noticeTimer = setTimeout(() => { element.hidden = true; }, 3800);
}

function native(action, payload = {}) {
  const bridge = window.webkit?.messageHandlers?.fiveindo;
  if (bridge) bridge.postMessage({action, ...payload});
  else if (action !== "ready") notice("Fitur ini tersedia di aplikasi 5IVEINDO untuk iOS.");
}

function go(page, remember = true) {
  const target = pages.find(row => row[0] === page);
  if (!target || active === page) return;
  if (remember) historyPages.push(active);
  byId(active).hidden = true;
  byId(page).hidden = false;
  active = page;
  byId("page-label").textContent = target[1];
  renderNavigationState();
  byId("back-button").hidden = historyPages.length === 0;
  byId("pages").scrollTop = 0;
  byId("pages").focus({preventScroll:true});
}

function renderNavigationState() {
  document.querySelectorAll(".nav-item").forEach(button => {
    const selected = button.dataset.go === active;
    button.classList.toggle("active", selected);
    if (selected) button.setAttribute("aria-current","page");
    else button.removeAttribute("aria-current");
  });
}

function itemCard([name, kind, dlc, year, badge]) {
  const card = document.createElement("article");
  card.className = "item";
  card.innerHTML = '<div class="item-image">' + icon("lock") + '<span>Segera hadir</span></div>' +
    '<div class="item-info"><h2></h2><b aria-label="Harga belum tersedia">(-)</b><p></p></div>';
  card.querySelector("h2").textContent = name;
  card.querySelector("p").textContent = [dlc,year,badge].filter(Boolean).join(" · ");
  return card;
}

function renderCatalog() {
  const query = byId("search").value.trim().toLocaleLowerCase("id");
  const result = catalog.filter(row => {
    const [name, kind, dlc, year, badge] = row;
    return (category === "Semua" || kind === category || badge === category) &&
      [name, dlc, year].join(" ").toLocaleLowerCase("id").includes(query);
  });
  byId("catalogue").replaceChildren(...result.map(itemCard));
  byId("catalogue-empty").hidden = result.length > 0;
  byId("categories").querySelectorAll("button").forEach(button => {
    const selected = button.dataset.filter === category;
    button.classList.toggle("active", selected);
    button.setAttribute("aria-pressed", String(selected));
  });
}

const sounds = Object.fromEntries(["intro","focus","confirm","back"].map(name => {
  const audio = new Audio(`Audio/${name}.m4a`);
  audio.preload = name === "intro" ? "none" : "auto";
  return [name,audio];
}));

function playSound(kind) {
  if (!soundEnabled) return;
  const audio = sounds[kind];
  audio.currentTime = 0;
  audio.play().catch(() => {});
}

function startWhitelist() {
  const toast = byId("whitelist-toast");
  if (!toast.hidden) return;
  playSound("confirm");
  native("whitelist");
  toast.classList.remove("toast-exit");
  toast.hidden = false;
  setTimeout(() => {
    toast.classList.add("toast-exit");
    setTimeout(() => {
      toast.hidden = true;
      byId("support-dialog").showModal();
    }, matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 180);
  }, 1040);
}

function applyNative(state) {
  if (typeof state.donationCodeReady === "boolean") byId("donation-code").hidden = !state.donationCodeReady;
  if (typeof state.sound === "boolean") {
    soundEnabled = state.sound;
    byId("app-sound").checked = soundEnabled;
    if (!soundEnabled) Object.values(sounds).forEach(audio => audio.pause());
  }
  if (typeof state.notice === "string") notice(state.notice);
  if (typeof state.loading === "boolean") {
    document.querySelectorAll('[data-native="prepare"],[data-native="manifest"]').forEach(button => {
      button.disabled = state.loading;
    });
  }
  if (state.profile) {
    const {username, displayName, avatar} = state.profile;
    if (!previousProfile || username !== previousProfile.username) byId("username").value = username;
    if (!previousProfile || displayName !== previousProfile.displayName) byId("display-name").value = displayName;
    previousProfile = state.profile;
    document.querySelectorAll(".avatar").forEach(control => {
      const image = control.querySelector("img");
      const present = typeof avatar === "string" && /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(avatar);
      if (present) image.src = avatar;
      else image.removeAttribute("src");
      image.hidden = !present;
    });
    byId("profile-button").setAttribute("aria-label", displayName ? "Buka profil " + displayName : "Buka profil");
  }
  if (typeof state.lock === "boolean") {
    byId("app-lock").checked = state.lock;
    byId("app-lock").disabled = false;
  }
}

window.fiveIndo = {applyNative};

document.querySelectorAll("[data-icon]").forEach(element => { element.innerHTML = icon(element.dataset.icon); });
byId("navigation").innerHTML = pages.slice(0,7).map(([page, label, glyph]) =>
  '<button class="nav-item" data-go="' + page + '">' + icon(glyph) + '<span>' + label + '</span></button>'
).join("");
byId("categories").innerHTML = filters.map(([label, glyph]) =>
  '<button class="category" type="button" data-filter="' + label + '">' + icon(glyph) + label + '</button>'
).join("");

document.addEventListener("focusin", event => {
  if (!event.target.matches(":focus-visible") || !event.target.matches("button, input, summary")) return;
  const time = performance.now();
  if (time - lastFocus < 135) return;
  lastFocus = time;
  playSound("focus");
});
document.addEventListener("click", event => {
  const button = event.target.closest("button, summary");
  if (!button || button.disabled || button.id === "whitelist-button") return;
  if (button.id === "back-button" || button.id === "support-later") {
    playSound("back");
    return;
  }
  playSound("confirm");
  if (button.dataset.go) go(button.dataset.go);
  if (button.dataset.native) native(button.dataset.native);
  if (button.dataset.filter) {
    category = button.dataset.filter;
    renderCatalog();
  }
});
byId("whitelist-button").onclick = startWhitelist;
byId("back-button").onclick = () => {
  if (historyPages.length) go(historyPages.pop(), false);
};
byId("support-later").onclick = () => byId("support-dialog").close();
byId("support-donate").onclick = () => {
  byId("support-dialog").close();
  native("donate");
};
byId("support-dialog").addEventListener("cancel", () => playSound("back"));
byId("app-sound").onchange = event => {
  soundEnabled = event.target.checked;
  if (!soundEnabled) Object.values(sounds).forEach(audio => audio.pause());
  else playSound("focus");
  if (window.webkit?.messageHandlers?.fiveindo) native("sound", {enabled:soundEnabled});
};

byId("search").addEventListener("input", renderCatalog);
byId("profile-form").addEventListener("submit", event => {
  event.preventDefault();
  native("profile", {username:byId("username").value, displayName:byId("display-name").value});
});
byId("app-lock").addEventListener("change", event => {
  const control = event.target;
  if (!window.webkit?.messageHandlers?.fiveindo) {
    control.checked = false;
    native("lock");
    return;
  }
  control.disabled = true;
  native("lock", {enabled:control.checked});
});

renderNavigationState();
renderCatalog();

const intro = byId("intro");
if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
  intro.hidden = false;
  document.querySelector(".shell").inert = true;
  setTimeout(() => {
    if (!intro.hidden) playSound("intro");
  }, 250);
  setTimeout(() => {
    intro.classList.add("dismiss");
    document.querySelector(".shell").inert = false;
    setTimeout(() => { intro.hidden = true; }, 550);
  }, 4650);
}
native("ready");
