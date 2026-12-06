const $ = id => document.getElementById(id);
const KEY = "240mp-code";
let code = localStorage.getItem(KEY) || "";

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
  $("code").value = "";
  show("pair", message);
}

async function connect() {
  setStatus("busy");
  const result = await send("ping");
  if (result === "ok") {
    localStorage.setItem(KEY, code);
    show("remote");
  } else if (result === "wrong") {
    forget("That code didn't match. Check the TV and try again.");
  } else {
    show("offline");
  }
}

$("pair").onsubmit = e => {
  e.preventDefault();
  code = $("code").value.replace(/\s/g, "").toLowerCase();
  if (!code) return show("pair", "Enter the code first.");
  show("pair");
  connect();
};

document.querySelectorAll("[data-a]").forEach(b => b.onclick = async () => {
  const result = await send(b.dataset.a);
  if (result === "wrong") forget("The code has changed. Enter the new one.");
  else if (result === "offline") show("offline");
});

// Some keyboards cover the page instead of resizing it (e.g. in full screen),
// so scroll the field to the top once the keyboard has opened
function revealCode() {
  if (document.activeElement === $("code"))
    $("code").parentElement.scrollIntoView({ block: "start", behavior: "smooth" });
}
$("code").addEventListener("focus", () => setTimeout(revealCode, 300));
if (window.visualViewport) visualViewport.addEventListener("resize", revealCode);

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
  if (result === "wrong") forget("The code has changed. Enter the new one.");
  else if (result === "offline" && onRemote) show("offline");
  else if (result === "ok" && onOffline) show("remote");   // it came back
}, 5000);

if (code) { $("code").value = code; connect(); } else show("pair");
