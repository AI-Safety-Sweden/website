// The signup form at /join posts here when it opens, and again each time more of its questions have
// an answer: { "id": "<random id made up by the browser>", "answered": 3 }. It's forwarded to the
// Lamdera app, which shows on the admin page how far people get before giving up. What people typed
// is never sent, since they haven't agreed to us storing it until they submit.
//
// Uses the same SIGNUP_FORWARD_URL and SIGNUP_SECRET as join.mjs, posting to /_r/form-progress
// next to /_r/signup.

import { isStaging } from "../staging.mjs";

// Search engine crawlers and headless browsers run the form's JavaScript too. They say what they
// are in their user agent, so their visits are dropped instead of counting as "only opened it".
const botUserAgent =
  /bot|crawl|spider|slurp|headless|lighthouse|pagespeed|preview|facebookexternalhit|embedly|inspectiontool|python|curl|wget|httpclient|phantomjs|puppeteer|playwright|selenium/i;

export default async (request) => {
  if (request.method !== "POST") {
    return new Response(null, { status: 405 });
  }

  const userAgent = request.headers.get("user-agent") ?? "";
  if (userAgent === "" || botUserAgent.test(userAgent)) {
    return new Response(null, { status: 204 });
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return new Response(null, { status: 400 });
  }

  const { id, answered } = body ?? {};
  if (typeof id !== "string" || !/^[A-Za-z0-9]{8,64}$/.test(id) || !Number.isInteger(answered) || answered < 0 || answered > 100) {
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
    const response = await fetch(new URL("form-progress", signupUrl), {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ secret, id, answered, at: new Date().toISOString() }),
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

export const config = { path: "/api/form-progress" };
