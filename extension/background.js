const origin = "https://personalos-kappa.vercel.app";
const alarm = "avlio-attention";
const safeId = /^[a-zA-Z0-9_-]{1,180}$/;
let refreshing = false;

async function readBootstrap(query) {
  const response = await fetch(origin + "/api/bootstrap" + query, {
    credentials: "include",
    cache: "no-store",
    signal: AbortSignal.timeout(10000),
  });
  if (response.status === 401) return null;
  if (!response.ok) throw new Error("Avlio bootstrap failed");
  return response.json();
}

async function refresh() {
  if (refreshing) return;
  refreshing = true;
  try {
    const [desk, snapshot] = await Promise.all([readBootstrap("?entries=1"), readBootstrap("")]);
    const question = desk?.ledger?.find(item =>
      item.lane === "you" && safeId.test(item.workId || "") &&
      item.key === "work:" + item.workId + ":needs_you");
    const user = snapshot?.currentUser;
    const run = user && snapshot.runs?.find(item =>
      safeId.test(item.id) && item.outboundCallbacks?.some(callback => callback.status === "blocked"));
    const approval = user && (
      user.pendingWidgetEdits?.some(item => item.status === "pending") ||
      user.pendingSlackPosts?.some(item => item.status === "pending") ||
      user.pendingRoutineProposals?.some(item => item.status === "preview") ||
      user.publicShareApprovalRequests?.some(item => item.status === "requested")
    );
    const target = run ? "/agents/runs/" + run.id :
      approval ? "/activity" : question ? "/dashboard?desktopQuestion=" + question.workId + "#agents-desk" : "";
    await chrome.runtime.sendNativeMessage("io.avlio.omarchy", { target });
  } catch (error) {
    console.warn("Avlio attention refresh failed", error.message);
  } finally {
    refreshing = false;
  }
}

function start() {
  chrome.alarms.create(alarm, { periodInMinutes: 15 });
  void refresh();
}

chrome.runtime.onStartup.addListener(start);
chrome.runtime.onInstalled.addListener(start);
chrome.alarms.onAlarm.addListener(event => {
  if (event.name === alarm) void refresh();
});
chrome.runtime.onMessage.addListener((message, sender) => {
  if (message === "refresh" && sender.url?.startsWith(origin + "/")) void refresh();
});
