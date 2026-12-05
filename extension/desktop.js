const launch = new URL(location.href);
const aura = launch.pathname === "/sidekick" && launch.searchParams.get("desktop") === "aura";
const morning = launch.pathname === "/dashboard" && launch.hash === "#morning-desk";
const question = launch.searchParams.get("desktopQuestion");

function whenReady(action) {
  if (action()) return;
  const timer = setInterval(() => {
    if (action() || Date.now() > deadline) clearInterval(timer);
  }, 250);
  const deadline = Date.now() + 10000;
}

if (aura) {
  function focusComposer() {
    whenReady(() => {
      const composer = document.querySelector("textarea[aria-label='Reply to Aura']");
      if (!composer) return false;
      const active = document.activeElement;
      if (active === document.body || active === document.documentElement || active === composer)
        composer.focus({ preventScroll: true });
      return true;
    });
  }
  focusComposer();
  window.addEventListener("focus", focusComposer);
}

if (morning) {
  whenReady(() => {
    if (location.pathname !== "/dashboard") return true;
    if (!document.querySelector("#agents-desk")) return false;
    const event = new KeyboardEvent("keydown", { key: "m", code: "KeyM", bubbles: true, cancelable: true });
    window.dispatchEvent(event);
    return event.defaultPrevented;
  });
}

if (question && /^[a-zA-Z0-9_-]{1,180}$/.test(question)) {
  fetch("/api/bootstrap?entries=1", { cache: "no-store", signal: AbortSignal.timeout(10000) })
    .then(response => response.ok ? response.json() : null)
    .then(desk => {
      const entry = desk?.ledger?.find(item => item.workId === question && item.lane === "you");
      if (!entry || typeof entry.title !== "string") return;
      whenReady(() => {
        const row = [...document.querySelectorAll("#agents-desk .agents-desk-item")]
          .find(item => item.textContent.includes(entry.title));
        if (!row) return false;
        row.scrollIntoView({ block: "center" });
        return true;
      });
    }).catch(() => {});
}

chrome.runtime.sendMessage("refresh").catch(() => {});
