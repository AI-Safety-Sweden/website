// Every page posts here when it's opened, and again when it's hidden or left:
// { "id": "<random id made up by the browser>", "path": "/blog/some-post", "seconds": 42, "scroll": 80 }.
// seconds is how long the page has been visible and scroll is how far down it the reader got, in
// percent. It's forwarded to the Lamdera app, which shows it on the admin page. Nothing
// identifying the reader is sent.
//
// Uses the same SIGNUP_FORWARD_URL and SIGNUP_SECRET as join.mjs, posting to /_r/page-view
// next to /_r/signup.

import { isStaging } from "../staging.mjs";

const botUserAgent =
  /bot|crawl|spider|slurp|headless|lighthouse|pagespeed|preview|facebookexternalhit|embedly|inspectiontool|python|curl|wget|httpclient|phantomjs|puppeteer|playwright|selenium/i;

const validPath = /^\/[A-Za-z0-9\/_.-]{0,199}$/;

// A tab left open for hours would otherwise swamp the reading times.
const maxSeconds = 2 * 60 * 60;

export default async (request) => {
  if (request.method !== "POST") {
    return new Response(null, { status: 405 });
  }

  const userAgent = request.headers.get("user-agent") ?? "";
  if (userAgent === "" || botUserAgent.test(userAgent)) {
    return new Response(null, { status: 204 });
  }

  // navigator.sendBeacon sends the JSON as text/plain, so it's parsed from the text.
  let body;
  try {
    body = JSON.parse(await request.text());
  } catch {
    return new Response(null, { status: 400 });
  }

  const { id, path, seconds, scroll } = body ?? {};
  if (
    typeof id !== "string" ||
    !/^[A-Za-z0-9]{8,64}$/.test(id) ||
    typeof path !== "string" ||
    !validPath.test(path) ||
    !Number.isInteger(seconds) ||
    seconds < 0 ||
    !Number.isInteger(scroll) ||
    scroll < 0 ||
    scroll > 100
  ) {
    return new Response(null, { status: 400 });
  }

  if (isStaging()) {
    return new Response(null, { status: 204 });
  }

  const signupUrl = Netlify.env.get("SIGNUP_FORWARD_URL");
  const secret = Netlify.env.get("SIGNUP_SECRET");
  if (!signupUrl || !secret) {
    console.error("SIGNUP_FORWARD_URL or SIGNUP_SECRET isn't set");
    return new Response(null, { status: 500 });
  }

  try {
    const response = await fetch(new URL("page-view", signupUrl), {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        secret,
        id,
        path,
        seconds: Math.min(seconds, maxSeconds),
        scroll,
        at: new Date().toISOString(),
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) {
      console.error(`Lamdera app answered ${response.status}: ${await response.text()}`);
      return new Response(null, { status: 502 });
    }
  } catch (error) {
    console.error("Couldn't reach the Lamdera app", error);
    return new Response(null, { status: 502 });
  }

  return new Response(null, { status: 204 });
};

export const config = { path: "/api/page-view" };
