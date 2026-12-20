#!/usr/bin/env node
// Failsafe Chrome CDP token renewer for Microsoft Teams (`TEAMS_WEB_TOKEN`).
// Checks Network headers (`requestWillBeSent` + `requestWillBeSentExtraInfo`),
// cookies (`skypetoken`), and `localStorage`/`sessionStorage` inside `teams.microsoft.com/v2/`.

import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const show = process.argv.includes("--show");
const timeoutMs = show ? 180_000 : 25_000;
const home = os.homedir();
const profileDir = path.join(home, ".config/quickshell/teams-chrome-profile");
const tokensPath = path.join(home, ".config/lazyteams/tokens.env");
const port = 9229;

fs.mkdirSync(profileDir, { recursive: true });
fs.mkdirSync(path.dirname(tokensPath), { recursive: true });

function updateTokensEnv(skypeToken) {
  let lines = [];
  if (fs.existsSync(tokensPath)) {
    lines = fs.readFileSync(tokensPath, "utf8").split(/\r?\n/);
  }
  let replaced = false;
  const out = [];
  for (const line of lines) {
    if (/^(export\s+)?TEAMS_WEB_TOKEN=/.test(line.trim())) {
      out.push(`export TEAMS_WEB_TOKEN="${skypeToken}"`);
      replaced = true;
    } else if (line.length > 0) {
      out.push(line);
    }
  }
  if (!replaced) {
    out.push(`export TEAMS_WEB_TOKEN="${skypeToken}"`);
  }
  fs.writeFileSync(tokensPath, out.join("\n") + "\n", { mode: 0o600 });
}

function extractSkypeFromHeaders(headers) {
  if (!headers || typeof headers !== "object") return null;
  for (const [k, v] of Object.entries(headers)) {
    if (typeof v !== "string") continue;
    const kl = k.toLowerCase();
    if (kl === "authentication" || kl === "x-skypetoken" || kl === "authorization") {
      const m = v.match(/skypetoken=([^\s;]+)/i);
      if (m && m[1] && m[1].length > 40) return m[1];
      if (kl === "x-skypetoken" && v.length > 40) return v.trim();
    }
  }
  return null;
}

const chromeArgs = [
  `--user-data-dir=${profileDir}`,
  `--remote-debugging-port=${port}`,
  "--no-first-run",
  "--no-default-browser-check",
  "--disable-background-networking",
];
if (!show) {
  chromeArgs.push("--headless=new");
}
chromeArgs.push("--app=https://teams.microsoft.com/v2/");

const chrome = spawn("/usr/bin/google-chrome", chromeArgs, {
  stdio: "ignore",
  detached: false,
});

let done = false;
let pollTimer = null;
function finish(obj, code = 0) {
  if (done) return;
  done = true;
  if (pollTimer) clearInterval(pollTimer);
  try {
    chrome.kill("SIGTERM");
  } catch {}
  setTimeout(() => {
    try {
      chrome.kill("SIGKILL");
    } catch {}
    console.log(JSON.stringify(obj));
    process.exit(code);
  }, 150);
}

const timer = setTimeout(() => {
  finish(
    {
      ok: false,
      status: show ? "timeout" : "login_required",
      error: show
        ? "Timed out waiting for Teams login"
        : "Headless session needs interactive login — click Sign In (Visible Browser)",
    },
    1
  );
}, timeoutMs);

async function waitForWsUrl() {
  for (let i = 0; i < 40; i++) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/json/list`);
      const pages = await res.json();
      const page = pages.find((p) => p.type === "page" && p.webSocketDebuggerUrl);
      if (page) return page.webSocketDebuggerUrl;
    } catch {}
    await new Promise((r) => setTimeout(r, 250));
  }
  return null;
}

const STORAGE_PROBE_JS = `(() => {
  try {
    for (const store of [localStorage, sessionStorage]) {
      for (let i = 0; i < store.length; i++) {
        const k = store.key(i);
        const v = store.getItem(k) || "";
        if (v.includes("skypetoken") || k.toLowerCase().includes("skypetoken")) {
          try {
            const j = JSON.parse(v);
            if (j && j.skypeToken) return j.skypeToken;
            if (j && j.skypetoken) return j.skypetoken;
            if (j && j.token && typeof j.token === "string" && j.token.startsWith("eyJ")) return j.token;
          } catch {}
          if (v.startsWith("eyJ") && v.length > 80) return v;
        }
      }
    }
  } catch {}
  return "";
})()`;

(async () => {
  const wsUrl = await waitForWsUrl();
  if (!wsUrl) {
    clearTimeout(timer);
    finish({ ok: false, status: "browser_error", error: "Could not connect to Chrome CDP" }, 1);
    return;
  }

  const ws = new WebSocket(wsUrl);
  let msgId = 1;
  const evalIds = new Set();
  const cookieIds = new Set();

  function acceptToken(tok) {
    if (!tok || tok.length < 40 || done) return;
    updateTokensEnv(tok);
    clearTimeout(timer);
    try { ws.close(); } catch {}
    finish({ ok: true, status: "renewed" }, 0);
  }

  ws.addEventListener("open", () => {
    ws.send(JSON.stringify({ id: msgId++, method: "Network.enable" }));
    ws.send(JSON.stringify({ id: msgId++, method: "Runtime.enable" }));
    ws.send(JSON.stringify({
      id: msgId++,
      method: "Target.setAutoAttach",
      params: { autoAttach: true, waitForDebuggerOnStart: false, flatten: true },
    }));

    pollTimer = setInterval(() => {
      if (done || ws.readyState !== WebSocket.OPEN) return;
      const eid = msgId++;
      evalIds.add(eid);
      ws.send(JSON.stringify({
        id: eid,
        method: "Runtime.evaluate",
        params: { expression: STORAGE_PROBE_JS, returnByValue: true },
      }));
      const cid = msgId++;
      cookieIds.add(cid);
      ws.send(JSON.stringify({ id: cid, method: "Network.getAllCookies" }));
    }, 1500);
  });

  ws.addEventListener("message", (ev) => {
    try {
      const msg = JSON.parse(String(ev.data));
      if (msg.method === "Network.requestWillBeSent" || msg.method === "Network.requestWillBeSentExtraInfo") {
        const headers = msg.params?.request?.headers || msg.params?.headers;
        const tok = extractSkypeFromHeaders(headers);
        if (tok) acceptToken(tok);
      } else if (msg.id && evalIds.has(msg.id)) {
        evalIds.delete(msg.id);
        const val = msg.result?.result?.value;
        if (typeof val === "string" && val.length > 40) acceptToken(val);
      } else if (msg.id && cookieIds.has(msg.id)) {
        cookieIds.delete(msg.id);
        const cookies = msg.result?.cookies || [];
        for (const c of cookies) {
          if (c.name && c.name.toLowerCase() === "skypetoken_asm" && c.value && c.value.length > 40) {
            acceptToken(c.value);
          }
        }
      }
    } catch {}
  });
})();
