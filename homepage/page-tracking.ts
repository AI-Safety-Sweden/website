// Reports how people use the website: one record per page visit, with how many seconds the page was
// visible and how far down it they scrolled (the furthest point, in percent).
// Records go to the Netlify function /api/page-view, which forwards them to the Lamdera admin app.
// A visit is sent when it starts, so it counts even if the later reports are lost, and again each
// time the page is hidden or left. The backend keeps the largest numbers it gets for each visit.

type Visit = {
  id: string;
  path: string;
  visibleMs: number;
  visibleSince: number | null;
  scrollPercent: number;
};

function randomId(): string {
  const chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
  const bytes = crypto.getRandomValues(new Uint8Array(20));
  return Array.from(bytes, (byte) => chars[byte % chars.length]).join("");
}

function currentPath(): string {
  const path = location.pathname;
  return path.length > 1 && path.endsWith("/") ? path.slice(0, -1) : path;
}

// How much of the page has been on screen, from its top. Pages can mark the part that counts with
// data-scroll-content (blog posts mark their text, so the footer doesn't count); otherwise it's <main>.
function scrollPercent(): number {
  const content = document.querySelector("[data-scroll-content]") ?? document.querySelector("main");
  if (content === null) {
    return 0;
  }
  const rect = content.getBoundingClientRect();
  if (rect.height <= 0) {
    return 0;
  }
  const seen = (window.innerHeight - rect.top) / rect.height;
  return Math.round(100 * Math.min(1, Math.max(0, seen)));
}

export function startPageTracking(): void {
  if (navigator.webdriver === true) {
    return;
  }

  let visit: Visit | null = null;

  function seconds(visit: Visit): number {
    const ongoing = visit.visibleSince === null ? 0 : Date.now() - visit.visibleSince;
    return Math.round((visit.visibleMs + ongoing) / 1000);
  }

  function send(visit: Visit): void {
    const body = JSON.stringify({
      id: visit.id,
      path: visit.path,
      seconds: seconds(visit),
      scroll: visit.scrollPercent,
    });
    if (!navigator.sendBeacon("/api/page-view", body)) {
      fetch("/api/page-view", { method: "POST", body, keepalive: true }).catch(() => {});
    }
  }

  function measureScroll(): void {
    if (visit !== null && visit.path === currentPath()) {
      visit.scrollPercent = Math.max(visit.scrollPercent, scrollPercent());
    }
  }

  function pathChanged(): void {
    const path = currentPath();
    if (visit !== null && visit.path === path) {
      return;
    }
    if (visit !== null) {
      send(visit);
    }
    if (/^\/[A-Za-z0-9\/_.-]{0,199}$/.test(path)) {
      const visit2: Visit = {
        id: randomId(),
        path,
        visibleMs: 0,
        visibleSince: document.visibilityState === "visible" ? Date.now() : null,
        scrollPercent: 0,
      };
      visit = visit2;
      send(visit2);
      // After moving between pages the new page is drawn a moment later, so wait before measuring
      // how much of it fits on screen without scrolling.
      setTimeout(measureScroll, 1000);
    } else {
      visit = null;
    }
  }

  function hidden(): void {
    if (visit !== null) {
      if (visit.visibleSince !== null) {
        visit.visibleMs += Date.now() - visit.visibleSince;
        visit.visibleSince = null;
      }
      send(visit);
    }
  }

  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden") {
      hidden();
    } else if (visit !== null && visit.visibleSince === null) {
      visit.visibleSince = Date.now();
    }
  });
  window.addEventListener("pagehide", hidden);
  window.addEventListener("scroll", measureScroll, { passive: true });
  window.addEventListener("resize", measureScroll, { passive: true });
  window.addEventListener("popstate", pathChanged);

  // elm-pages moves between pages with history.pushState, which doesn't fire an event.
  for (const method of ["pushState", "replaceState"] as const) {
    const original = history[method];
    history[method] = function (...args: Parameters<History["pushState"]>) {
      original.apply(this, args);
      pathChanged();
    };
  }

  pathChanged();
}
