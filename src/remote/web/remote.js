const $ = id => document.getElementById(id);
const KEY = "240mp-code";
let code = localStorage.getItem(KEY) || "";   // the long token, received when pairing

// The six code boxes behave like one field
const boxes = [...document.querySelectorAll("#code input")];

function clearCode() {
  boxes.forEach(b => b.value = "");
}

// Put typed or pasted characters into the boxes, starting at box i
function fillCode(i, text) {
  const chars = text.toUpperCase().replace(/[^A-Z0-9]/g, "");
  boxes[i].value = "";
  if (!chars) return;
  if (chars.length >= boxes.length) i = 0;           // a whole code was pasted
  for (const c of chars) {
    if (i === boxes.length) break;
    boxes[i++].value = c;
  }
  boxes[Math.min(i, boxes.length - 1)].focus();      // move on to the next box
}

boxes.forEach((box, i) => {
  box.onfocus = () => box.select();                  // typing replaces what's there
  box.oninput = () => fillCode(i, box.value);
  box.onpaste = e => {
    e.preventDefault();
    fillCode(i, e.clipboardData.getData("text"));
  };
  box.onkeydown = e => {
    if (e.key === "Backspace" && !box.value && i > 0) {   // empty: step back and erase
      e.preventDefault();
      boxes[i - 1].value = "";
      boxes[i - 1].focus();
    }
  };
});

const STATES = { ok: "connected", busy: "connecting", off: "disconnected", idle: "unpaired" };
function setStatus(state) {
  $("status").dataset.state = state;
  $("status").textContent = STATES[state];
}

// Exactly one screen is visible at a time
function show(screen, message) {
  for (const id of ["pair", "remote", "offline", "menu", "confirm"]) $(id).hidden = id !== screen;
  $("menuButton").hidden = screen !== "remote";
  $("full").hidden = screen !== "remote" || !document.documentElement.requestFullscreen;
  $("msg").textContent = message || "";
  if (screen === "pair") setStatus("idle");
  if (screen === "remote") setStatus("ok");
  if (screen === "offline") setStatus("off");
}

// Returns "ok", "wrong" (the TV rejected the code) or "offline"
async function send(action) {
  try {
    const r = await fetch("/" + encodeURIComponent(code) + "/" + action,
                          { cache: "no-store", signal: AbortSignal.timeout(4000) });
    if (r.status === 401) return "wrong";
    return r.ok ? "ok" : "offline";
  } catch (e) {
    return "offline";
  }
}

function forget(message) {
  code = "";
  localStorage.removeItem(KEY);
  clearCode();
  show("pair", message);
}

async function connect() {
  setStatus("busy");
  const result = await send("ping");
  if (result === "ok") {
    localStorage.setItem(KEY, code);
    show("remote");
  } else if (result === "wrong") {
    forget("This phone needs to pair again.");
  } else {
    show("offline");
  }
}

// Trade the 6-character code on the TV for the long token
async function pair(shortCode) {
  setStatus("busy");
  try {
    const r = await fetch("/pair/" + encodeURIComponent(shortCode),
                          { cache: "no-store", signal: AbortSignal.timeout(4000) });
    if (r.ok) {
      code = await r.text();
      localStorage.setItem(KEY, code);
      clearCode();
      show("remote");
    } else if (r.status === 403) {
      show("pair", "Open Settings > Network Remote on the TV, then try again.");
    } else {
      show("pair", "That code didn't match. Check the TV and try again.");
    }
  } catch (e) {
    show("pair", "Can't reach the TV. Check your network.");
  }
}

$("pair").onsubmit = e => {
  e.preventDefault();
  const shortCode = boxes.map(b => b.value).join("");
  if (shortCode.length !== 6) return show("pair", "Enter the 6-character code.");
  show("pair");
  pair(shortCode);
};

document.querySelectorAll("[data-a]").forEach(b => b.onclick = async () => {
  const result = await send(b.dataset.a);
  if (result === "wrong") forget("This phone needs to pair again.");
  else if (result === "offline") show("offline");
});

$("retry").onclick = connect;
$("other").onclick = () => forget();

// Disconnect is two steps away from the remote, so it can't be hit by accident
$("menuButton").onclick = () => show("menu");
$("close").onclick = () => show("remote");
$("forget").onclick = () => show("confirm");
$("no").onclick = () => show("menu");
$("yes").onclick = () => forget();

// Theme: "auto" follows the phone's setting; the choice is saved on this phone
const THEME_KEY = "240mp-theme";
const MODES = ["auto", "light", "dark"];
const phoneLight = matchMedia("(prefers-color-scheme: light)");
let mode = localStorage.getItem(THEME_KEY);
if (!MODES.includes(mode)) mode = "auto";

function applyTheme() {
  const theme = mode === "auto" ? (phoneLight.matches ? "light" : "dark") : mode;
  document.documentElement.dataset.theme = theme;
  document.querySelector('meta[name="theme-color"]').content = theme === "light" ? "#ffffff" : "#000000";
  for (const b of document.querySelectorAll("[data-mode]"))
    b.setAttribute("aria-pressed", b.dataset.mode === mode);
}
document.querySelectorAll("[data-mode]").forEach(b => b.onclick = () => {
  mode = b.dataset.mode;
  localStorage.setItem(THEME_KEY, mode);
  applyTheme();
});
phoneLight.addEventListener("change", applyTheme);
applyTheme();

// Browsers only allow full screen after a tap. iPhone Safari has no support,
// so the button stays hidden there (use Add to Home Screen instead).
const ICON_ENTER = "M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5";
const ICON_EXIT = "M9 4v5H4M20 9h-5V4M15 20v-5h5M4 15h5v5";
const root = document.documentElement;
if (root.requestFullscreen) {
  $("full").onclick = () => document.fullscreenElement ? document.exitFullscreen()
                                                       : root.requestFullscreen();
  document.onfullscreenchange = () => {
    const on = !!document.fullscreenElement;
    $("full").setAttribute("aria-label", on ? "Exit full screen" : "Full screen");
    $("full").querySelector("path").setAttribute("d", on ? ICON_EXIT : ICON_ENTER);
  };
}

// Check the TV every few seconds, so the status is honest without pressing anything
setInterval(async () => {
  if (document.hidden || !code) return;
  const onRemote = !$("remote").hidden, onOffline = !$("offline").hidden;
  if (!onRemote && !onOffline) return;
  const result = await send("ping");
  if (result === "wrong") forget("This phone needs to pair again.");
  else if (result === "offline" && onRemote) show("offline");
  else if (result === "ok" && onOffline) show("remote");   // it came back
}, 5000);

if (code) connect(); else show("pair");
