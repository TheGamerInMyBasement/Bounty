import express from "express";
import crypto from "node:crypto";
import fs from "node:fs";

const PORT = process.env.PORT || 8787;
const FILE = process.env.DATA_FILE || "data.json";
const db = fs.existsSync(FILE) ? JSON.parse(fs.readFileSync(FILE, "utf8")) : { games: {}, tokens: {} };
const save = () => fs.writeFileSync(FILE, JSON.stringify(db));
db.accounts ||= {}; db.txns ||= {}; db.codes ||= {}; db.reports ||= [];

const SHOP = {
  shield:    { name: "Shield", cat: "Defense", cost: 80, detail: "Immune to capture for 10 minutes", ms: 600000 },
  ward:      { name: "Ward", cat: "Defense", cost: 200, detail: "Immune to capture for 30 minutes", ms: 1800000 },
  armor:     { name: "Armor plate", cat: "Defense", cost: 120, detail: "Absorbs the next capture attempt against you" },
  cloak:     { name: "Cloak", cat: "Stealth", cost: 70, detail: "Hidden from the map for 15 minutes", ms: 900000 },
  deepcloak: { name: "Deep cloak", cat: "Stealth", cost: 180, detail: "Hidden from the map for 1 hour", ms: 3600000 },
  radar:     { name: "Radar", cat: "Recon", cost: 90, detail: "See every active player for 5 minutes, even cloaked ones", ms: 300000 },
  reach:     { name: "Extended reach", cat: "Offense", cost: 100, detail: "Capture range +10 m for 15 minutes", ms: 900000 },
  boost:     { name: "Double bounty", cat: "Offense", cost: 60, detail: "Your next capture pays double" },
  xpboost:   { name: "XP surge", cat: "Boost", cost: 90, detail: "Double XP for 1 hour", ms: 3600000 },
  revive:    { name: "Revive", cat: "Boost", cost: 150, detail: "Return to the game after being captured" },
};
const RANKS = ["Recruit", "Scout", "Tracker", "Hunter", "Marksman", "Veteran", "Specialist", "Shadow", "Legend"];
const TITLES = [
  "Find the nearest mailbox", "Photograph the oldest tree you can find", "Visit a public park",
  "Check in at a local shop", "Find a historical marker", "Visit the nearest library",
];
const levelOf = (xp) => Math.floor(Math.sqrt(xp / 40)) + 1;
const rankOf = (xp) => RANKS[Math.min(levelOf(xp) - 1, RANKS.length - 1)];
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const BUNDLE = process.env.BUNDLE_ID || "com.example.bounty";
const hash = (t) => crypto.createHash("sha256").update(String(t)).digest("hex");
const FREE_SYMBOLS = ["person.fill", "bolt.fill", "flame.fill", "leaf.fill", "star.fill", "shield.fill", "moon.fill", "pawprint.fill"];
const PREMIUM_SYMBOLS = ["crown.fill", "eye.fill", "hare.fill", "scope", "sparkles", "atom", "ant.fill", "tortoise.fill"];
// Every perk unlocks at a career level (earned by playing) or all at once with Plus or a friend code.
const PERKS = {
  avatars: { level: 4, name: "Extra avatar icons" },
  zones: { level: 7, name: "Up to 20 zones per game (5 free)" },
  bigGames: { level: 10, name: "Games of up to 100 players (12 free)" },
  flair: { level: 14, name: "Gold star beside your name" },
};
const installOf = (req) => {
  const v = String(req.headers["x-install-id"] || "").toLowerCase();
  return /^[0-9a-f-]{36}$/.test(v) ? v : null;
};
const account = (id) => (db.accounts[id] ||= { xp: 0, plus: false, friend: false });
const bank = (p, n) => { if (p.install) account(p.install).xp += n; };
const has = (id, perk) => {
  if (!id) return false;
  const a = account(id);
  return a.plus || a.friend || levelOf(a.xp) >= PERKS[perk].level;
};

function dist(a, b) {
  const r = Math.PI / 180;
  const dLat = (b.lat - a.lat) * r, dLng = (b.lng - a.lng) * r;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371000 * Math.asin(Math.sqrt(h));
}
const num = (v) => typeof v === "number" && Number.isFinite(v);
const point = (p) => p && num(p.lat) && num(p.lng) && Math.abs(p.lat) <= 90 && Math.abs(p.lng) <= 180;
const inWindow = (g) => { const n = Date.now(); return g.windows.some((w) => n >= w.start && n <= w.end); };
const isHidden = (g, p) => !!(p.home && p.loc && dist(p.loc, p.home) < g.homeRadius);
const active = (p, k) => (p.fx[k] || 0) > Date.now();
const cloaked = (p) => active(p, "cloak") || active(p, "deepcloak");
const warded = (p) => active(p, "shield") || active(p, "ward");
const over = (g) => g.finished || over(g);
const leader = (g) => {
  const all = Object.values(g.players);
  const pool = g.mode === "assassin" && all.some((p) => p.alive) ? all.filter((p) => p.alive) : all;
  return pool.sort((a, b) => b.kills - a.kills || b.xp - a.xp)[0]?.name || null;
};
const inSafe = (g, pt) => g.zones.some((z) => z.type === "safe" && dist(pt, z) <= z.radius);
function targetInfo(g, me) {
  const t = g.mode === "assassin" && g.started && me.alive ? g.players[me.target] : null;
  if (!t) return null;
  let band = "Unknown";
  if (isHidden(g, t)) band = "Off the grid";
  else if (me.loc && t.loc) {
    const d = dist(me.loc, t.loc);
    band = d < 25 ? "Under 25 m" : d < 100 ? "25 to 100 m" : d < 500 ? "100 to 500 m" : d < 2000 ? "Up to 2 km" : "Over 2 km";
  }
  return { ...pub(t), band, lastSeen: t.loc ? t.loc.t : null };
}
const BADGES = [
  ["First capture", "Capture another player", (p) => p.kills >= 1],
  ["Hunter", "Make 5 captures", (p) => p.kills >= 5],
  ["Errand runner", "Complete 3 quests", (p) => p.done.length >= 3],
  ["Completionist", "Complete every quest", (p, g) => p.done.length >= g.quests.length],
  ["Veteran", "Reach level 5", (p) => levelOf(p.xp) >= 5],
  ["Treasury", "Hold 500 coins at once", (p) => p.coins >= 500],
  ["Bounty hunter", "Collect a placed bounty", (p) => p.collected >= 1],
];

const fresh = (name) => ({
  id: crypto.randomUUID(), name: String(name || "").trim().slice(0, 20) || "Player",
  avatar: "person.fill", color: "B3202A", coins: 0, xp: 0, kills: 0, alive: true,
  loc: null, home: null, target: null, boost: false, armor: 0, bounty: 0, collected: 0, inv: {}, fx: {}, done: [],
});

function addPlayer(g, name, install) {
  const p = fresh(name);
  p.install = install;
  g.players[p.id] = p;
  const token = crypto.randomBytes(24).toString("hex");
  db.tokens[hash(token)] = { code: g.code, pid: p.id };
  return { code: g.code, token };
}

const pub = (p) => ({
  id: p.id, name: p.name, avatar: p.avatar, color: p.color, coins: p.coins, xp: p.xp,
  level: levelOf(p.xp), rank: rankOf(p.xp), kills: p.kills, alive: p.alive, bounty: p.bounty, flair: has(p.install, "flair"), shielded: warded(p),
});

function view(g, me) {
  const lv = levelOf(me.xp);
  return {
    game: {
      code: g.code, name: g.name, zone: g.zone, endsAt: g.endsAt, windows: g.windows,
      mode: g.mode, started: g.started, isHost: g.host === me.id, zones: g.zones,
      captureRange: g.captureRange, homeRadius: g.homeRadius,
      assassinActive: inWindow(g), over: over(g), winner: over(g) ? leader(g) : null,
    },
    me: {
      ...pub(me), home: me.home, hidden: isHidden(g, me),
      curLevelXp: 40 * (lv - 1) ** 2, nextLevelXp: 40 * lv ** 2,
      target: targetInfo(g, me), armor: me.armor, boostReady: me.boost,
      badges: BADGES.map(([name, detail, test]) => ({ name, detail, earned: !!test(me, g) })),
      active: Object.entries(me.fx).filter(([, u]) => u > Date.now()).map(([key, until]) => ({ key, name: SHOP[key].name, until })),
      inventory: Object.entries(me.inv).filter(([, n]) => n > 0).map(([key, count]) => ({ key, name: SHOP[key].name, count })),
    },
    players: Object.values(g.players)
      .filter((p) => p.id !== me.id && p.alive && p.loc && !isHidden(g, p) &&
        (active(me, "radar") || (!cloaked(p) && Date.now() - p.loc.t < 120000 &&
          (g.mode === "ffa" || (me.loc && dist(me.loc, p.loc) <= g.captureRange + 30)))))
      .map((p) => ({ ...pub(p), lat: p.loc.lat, lng: p.loc.lng })),
    board: Object.values(g.players).sort((a, b) => b.xp - a.xp)
      .map((p) => ({ id: p.id, name: p.name, level: levelOf(p.xp), xp: p.xp, coins: p.coins, kills: p.kills, alive: p.alive, bounty: p.bounty, flair: has(p.install, "flair") })),
    quests: g.quests.map((q) => ({ ...q, done: me.done.includes(q.id) })),
    shop: Object.entries(SHOP).filter(([k]) => !(g.mode === "assassin" && k === "revive")).map(([key, v]) => ({ key, ...v })),
    chat: g.chat.slice(-60),
  };
}

const app = express();
app.disable("x-powered-by");
app.use((req, res, next) => { res.set({ "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" }); next(); });
app.use(express.json({ limit: "20kb" }));

const hits = new Map();
app.use((req, res, next) => {
  const key = req.headers["cf-connecting-ip"] || req.ip, now = Date.now();
  const recent = (hits.get(key) || []).filter((t) => now - t < 60000);
  recent.push(now);
  hits.set(key, recent);
  if (recent.length > 240) return res.status(429).json({ error: "Too many requests" });
  next();
});

const auth = (req, res, next) => {
  const s = db.tokens[hash((req.headers.authorization || "").replace("Bearer ", ""))];
  const g = s && db.games[s.code];
  const p = g && g.players[s.pid];
  if (!p) return res.status(401).json({ error: "Session expired" });
  req.game = g; req.me = p; next();
};
const fail = (res, msg, code = 400) => res.status(code).json({ error: msg });

app.get("/health", (_, res) => res.json({ ok: true }));

app.post("/games", (req, res) => {
  const { name, gameName, zone, endsAt, windows, captureRange, homeRadius } = req.body;
  if (!point(zone) || !num(zone.radius) || !num(endsAt) || !Array.isArray(windows)) return fail(res, "Invalid game settings");
  const code = crypto.randomBytes(3).toString("hex").toUpperCase();
  const spread = clamp(zone.radius, 20, 3000) / 111000;
  const install = installOf(req);
  const mode = req.body.mode === "ffa" ? "ffa" : "assassin";
  const g = {
    mode, started: mode === "ffa", finished: false, host: null, zones: [], created: Date.now(), cap: has(install, "bigGames") ? 100 : 12,
    code, name: String(gameName || "Untitled").slice(0, 40),
    zone: { lat: zone.lat, lng: zone.lng, radius: clamp(zone.radius, 20, 500000) },
    endsAt, windows: windows.filter((w) => num(w.start) && num(w.end)),
    captureRange: clamp(captureRange || 15, 3, 50), homeRadius: clamp(homeRadius || 150, 50, 1000),
    quests: TITLES.map((title, i) => ({
      id: String(i), title, reward: 20 + Math.floor(Math.random() * 41),
      lat: zone.lat + (Math.random() * 2 - 1) * spread,
      lng: zone.lng + ((Math.random() * 2 - 1) * spread) / Math.cos((zone.lat * Math.PI) / 180),
    })),
    chat: [], players: {},
  };
  db.games[code] = g;
  const out = addPlayer(g, name, install);
  g.host = db.tokens[hash(out.token)].pid;
  save();
  res.json(out);
});

app.post("/games/:code/join", (req, res) => {
  const g = db.games[String(req.params.code).toUpperCase()];
  if (!g) return fail(res, "No game with that code", 404);
  if (g.started && g.mode === "assassin") return fail(res, "That game has already started");
  if (Object.keys(g.players).length >= g.cap) return fail(res, "This game is full");
  const out = addPlayer(g, req.body.name, installOf(req));
  save();
  res.json(out);
});

app.put("/me", auth, (req, res) => {
  const { name, avatar, color, home } = req.body, p = req.me;
  if (avatar && ![...FREE_SYMBOLS, ...PREMIUM_SYMBOLS].includes(avatar)) return fail(res, "Unknown avatar");
  if (PREMIUM_SYMBOLS.includes(avatar) && !has(p.install, "avatars")) return fail(res, "That icon is locked. Level up or get Plus.");
  if (name) p.name = String(name).trim().slice(0, 20) || p.name;
  if (avatar) p.avatar = String(avatar).slice(0, 40);
  if (/^[0-9A-Fa-f]{6}$/.test(color || "")) p.color = color;
  if (point(home)) p.home = { lat: home.lat, lng: home.lng };
  save();
  res.json({ ok: true });
});

app.post("/me/location", auth, (req, res) => {
  if (!point(req.body)) return fail(res, "Invalid location");
  req.me.loc = { lat: req.body.lat, lng: req.body.lng, t: Date.now() };
  res.json({ ok: true });
});

app.get("/state", auth, (req, res) => res.json(view(req.game, req.me)));

app.post("/capture", auth, (req, res) => {
  const g = req.game, me = req.me, t = g.players[req.body.targetId], now = Date.now();
  if (!t || t.id === me.id) return fail(res, "Invalid target");
  if (!g.started) return fail(res, "The game has not started");
  if (g.mode === "assassin" && me.target !== t.id) return fail(res, "That player is not your target");
  if (over(g)) return fail(res, "The game is over");
  if (!inWindow(g)) return fail(res, "Capturing is not allowed right now");
  if (!me.alive || !t.alive) return fail(res, "That player is already out");
  if (!me.loc || !t.loc || now - t.loc.t > 120000) return fail(res, "Target out of range");
  if (dist(me.loc, g.zone) > g.zone.radius) return fail(res, "You are outside the play zone");
  if (inSafe(g, me.loc) || inSafe(g, t.loc)) return fail(res, "Captures are not allowed inside a safe zone");
  const reach = g.captureRange + 5 + (active(me, "reach") ? 10 : 0);
  if (isHidden(g, t) || dist(me.loc, t.loc) > reach) return fail(res, "Target out of range");
  if (warded(t)) return fail(res, "Target is shielded");
  if (t.armor > 0) {
    t.armor -= 1;
    g.chat.push({ t: now, name: "System", text: `${t.name}'s armor absorbed a capture attempt.` });
    save();
    return fail(res, "Their armor absorbed the capture");
  }
  const hot = g.zones.some((z) => z.type === "hot" && dist(t.loc, z) <= z.radius);
  const reward = Math.round(50 * (me.boost ? 2 : 1) * (hot ? 1.5 : 1)) + t.bounty;
  if (t.bounty > 0) me.collected += 1;
  me.boost = false; t.bounty = 0;
  me.coins += reward; const gain = 100 * (active(me, "xpboost") ? 2 : 1); me.xp += gain; bank(me, gain); me.kills += 1; t.alive = false;
  const remaining = Object.values(g.players).filter((x) => x.alive).length;
  if (g.mode === "assassin") {
    const heir = t.target;
    t.target = null;
    me.target = heir === me.id ? null : heir;
    if (remaining <= 1) g.finished = true;
  }
  g.chat.push({ t: now, name: "System", text: `${me.name} captured ${t.name}. ${remaining} remaining.` });
  save();
  res.json({ reward });
});

app.post("/quests/:id/complete", auth, (req, res) => {
  const g = req.game, me = req.me, q = g.quests.find((x) => x.id === req.params.id);
  if (!q) return fail(res, "Quest not found", 404);
  if (over(g)) return fail(res, "The game is over");
  if (me.done.includes(q.id)) return fail(res, "Already completed");
  if (!me.loc || dist(me.loc, q) > 60) return fail(res, "You are too far from this quest");
  me.done.push(q.id); me.coins += q.reward; const gain = q.reward * (active(me, "xpboost") ? 2 : 1); me.xp += gain; bank(me, gain);
  save();
  res.json({ reward: q.reward });
});

app.post("/shop/buy", auth, (req, res) => {
  const key = req.body.item, item = SHOP[key], me = req.me;
  if (!item) return fail(res, "Unknown item");
  if (me.coins < item.cost) return fail(res, "Not enough coins");
  me.coins -= item.cost;
  me.inv[key] = (me.inv[key] || 0) + 1;
  save();
  res.json({ ok: true });
});

app.post("/shop/use", auth, (req, res) => {
  const key = req.body.item, item = SHOP[key], me = req.me;
  if (!item || !(me.inv[key] > 0)) return fail(res, "You do not own that item");
  if (over(req.game)) return fail(res, "The game is over");
  if (key === "revive") {
    if (req.game.mode === "assassin") return fail(res, "Revive is not available in assassin mode");
    if (me.alive) return fail(res, "You are still in the game");
    me.alive = true;
  } else if (!me.alive) return fail(res, "You are out of the game");
  else if (key === "armor") me.armor += 1;
  else if (key === "boost") me.boost = true;
  else me.fx[key] = Math.max(Date.now(), me.fx[key] || 0) + item.ms;
  me.inv[key] -= 1;
  save();
  res.json({ ok: true });
});

app.post("/bounty", auth, (req, res) => {
  const g = req.game, me = req.me, t = g.players[req.body.targetId], amount = Math.floor(req.body.amount);
  if (!t || t.id === me.id || !t.alive) return fail(res, "Invalid target");
  if (!(amount >= 20 && amount <= 1000)) return fail(res, "A bounty must be between 20 and 1000 coins");
  if (me.coins < amount) return fail(res, "Not enough coins");
  me.coins -= amount; t.bounty += amount;
  g.chat.push({ t: Date.now(), name: "System", text: `A bounty of ${amount} was placed on ${t.name}.` });
  save();
  res.json({ ok: true });
});

app.post("/start", auth, (req, res) => {
  const g = req.game, ids = Object.keys(g.players);
  if (g.host !== req.me.id) return fail(res, "Only the host can start the game");
  if (g.started) return fail(res, "The game has already started");
  if (ids.length < 2) return fail(res, "At least two players are needed");
  for (let i = ids.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [ids[i], ids[j]] = [ids[j], ids[i]];
  }
  ids.forEach((id, i) => { g.players[id].target = ids[(i + 1) % ids.length]; });
  g.started = true;
  g.chat.push({ t: Date.now(), name: "System", text: "The game has started. Check your target." });
  save();
  res.json({ ok: true });
});

app.post("/zones", auth, (req, res) => {
  const g = req.game, { name, type, radius } = req.body;
  if (g.host !== req.me.id) return fail(res, "Only the host can edit zones");
  if (!point(req.body) || !num(radius) || !["safe", "hot"].includes(type)) return fail(res, "Invalid zone");
  if (g.zones.length >= (has(g.players[g.host] && g.players[g.host].install, "zones") ? 20 : 5)) return fail(res, "Zone limit reached. Level up or get Plus for more.");
  g.zones.push({ id: crypto.randomBytes(4).toString("hex"), name: String(name || "Zone").slice(0, 30), type, lat: req.body.lat, lng: req.body.lng, radius: clamp(radius, 10, 20000) });
  save();
  res.json({ ok: true });
});

app.delete("/zones/:id", auth, (req, res) => {
  if (req.game.host !== req.me.id) return fail(res, "Only the host can edit zones");
  req.game.zones = req.game.zones.filter((z) => z.id !== req.params.id);
  save();
  res.json({ ok: true });
});

function removePlayer(g, id) {
  const p = g.players[id];
  if (!p) return;
  if (g.mode === "assassin" && g.started) {
    const hunter = Object.values(g.players).find((x) => x.alive && x.target === id);
    if (hunter) hunter.target = p.target === hunter.id ? null : p.target;
  }
  delete g.players[id];
  for (const [h, t] of Object.entries(db.tokens)) if (t.code === g.code && t.pid === id) delete db.tokens[h];
  if (g.host === id) g.host = Object.keys(g.players)[0] || null;
  if (g.mode === "assassin" && g.started && Object.values(g.players).filter((x) => x.alive).length <= 1) g.finished = true;
  if (!Object.keys(g.players).length) delete db.games[g.code];
}

app.post("/leave", auth, (req, res) => { removePlayer(req.game, req.me.id); save(); res.json({ ok: true }); });

app.post("/kick", auth, (req, res) => {
  const g = req.game, t = g.players[req.body.targetId];
  if (g.host !== req.me.id) return fail(res, "Only the host can remove players");
  if (!t || t.id === req.me.id) return fail(res, "Invalid player");
  g.chat.push({ t: Date.now(), name: "System", text: `${t.name} was removed by the host.` });
  removePlayer(g, t.id);
  save();
  res.json({ ok: true });
});

app.post("/report", auth, (req, res) => {
  const g = req.game;
  const t = g.players[req.body.targetId] || Object.values(g.players).find((x) => x.name === req.body.targetName);
  db.reports.push({ t: Date.now(), game: g.code, by: req.me.id, target: t ? t.id : null, reason: String(req.body.reason || "").slice(0, 200) });
  db.reports = db.reports.slice(-500);
  save();
  res.json({ ok: true });
});

app.get("/account", (req, res) => {
  const id = installOf(req);
  if (!id) return fail(res, "Missing install id");
  const a = account(id);
  res.json({
    plus: a.plus, friend: a.friend, xp: a.xp, level: levelOf(a.xp),
    perks: Object.entries(PERKS).map(([key, v]) => ({ key, name: v.name, level: v.level, unlocked: has(id, key) })),
  });
});

const redeemFails = new Map();
app.post("/redeem", (req, res) => {
  const id = installOf(req), ip = req.headers["cf-connecting-ip"] || req.ip;
  if (!id) return fail(res, "Missing install id");
  const tries = (redeemFails.get(ip) || []).filter((t) => Date.now() - t < 3600000);
  if (tries.length >= 10) return fail(res, "Too many attempts. Try again later.", 429);
  const entry = db.codes[hash(String(req.body.code || "").trim().toUpperCase())];
  if (!entry || entry.used) { tries.push(Date.now()); redeemFails.set(ip, tries); return fail(res, "That code is not valid"); }
  entry.used = { by: id, at: Date.now() };
  account(id).friend = true;
  save();
  res.json({ ok: true });
});

// Only reachable directly on the server machine: requests through the tunnel carry cf-connecting-ip and are refused.
app.post("/admin/codes", (req, res) => {
  const key = process.env.ADMIN_KEY || "", given = String(req.headers["x-admin-key"] || "");
  const ok = key.length >= 16 && given.length === key.length && crypto.timingSafeEqual(Buffer.from(given), Buffer.from(key));
  if (req.headers["cf-connecting-ip"] || !ok) return fail(res, "Not found", 404);
  const codes = [];
  for (let i = 0; i < clamp(Number(req.body.count) || 1, 1, 50); i++) {
    const code = "BNTY-" + crypto.randomBytes(6).toString("hex").toUpperCase();
    db.codes[hash(code)] = { created: Date.now(), used: null };
    codes.push(code);
  }
  save();
  res.json({ codes });
});

function verifyJws(jws) {
  const [h, p, sig] = jws.split(".");
  if (!h || !p || !sig) throw new Error("malformed");
  const payload = JSON.parse(Buffer.from(p, "base64url"));
  if (process.env.IAP_DEV === "1") return payload; // local Xcode testing only, never in production
  const header = JSON.parse(Buffer.from(h, "base64url"));
  if (header.alg !== "ES256" || !Array.isArray(header.x5c)) throw new Error("header");
  const chain = header.x5c.map((c) => new crypto.X509Certificate(Buffer.from(c, "base64")));
  const root = new crypto.X509Certificate(fs.readFileSync(process.env.APPLE_ROOT || "AppleRootCA-G3.cer"));
  const now = Date.now();
  chain.forEach((c, i) => {
    if (now < Date.parse(c.validFrom) || now > Date.parse(c.validTo)) throw new Error("expired");
    if (i < chain.length - 1 && !c.verify(chain[i + 1].publicKey)) throw new Error("chain");
  });
  if (chain[chain.length - 1].fingerprint256 !== root.fingerprint256) throw new Error("root");
  const ok = crypto.verify("sha256", Buffer.from(`${h}.${p}`), { key: chain[0].publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(sig, "base64url"));
  if (!ok) throw new Error("signature");
  return payload;
}

app.post("/iap/verify", (req, res) => {
  const id = installOf(req);
  if (!id) return fail(res, "Missing install id");
  let tx;
  try { tx = verifyJws(String(req.body.signedTransaction || "")); } catch (e) { return fail(res, "Purchase could not be verified"); }
  if (tx.bundleId !== BUNDLE || tx.productId !== `${BUNDLE}.plus`) return fail(res, "Unknown product");
  if (tx.revocationDate) return fail(res, "That purchase was refunded");
  if (tx.environment === "Sandbox" && process.env.ALLOW_SANDBOX !== "1") return fail(res, "Test purchases are disabled");
  const key = String(tx.originalTransactionId || tx.transactionId);
  const installs = (db.txns[key] ||= []);
  if (!installs.includes(id)) { if (installs.length >= 5) return fail(res, "That purchase is on too many devices"); installs.push(id); }
  account(id).plus = true;
  save();
  res.json({ ok: true });
});

app.post("/chat", auth, (req, res) => {
  const text = String(req.body.text || "").trim().slice(0, 280)
    .replace(/https?:\/\/\S+|www\.\S+/gi, "[link removed]")
    .replace(/[\w.+-]+@[\w-]+\.[\w.]+/g, "[email removed]")
    .replace(/(?:\+?\d[\s().-]*){10,}/g, "[number removed]");
  if (!text) return fail(res, "Empty message");
  req.game.chat.push({ t: Date.now(), name: req.me.name, text });
  req.game.chat = req.game.chat.slice(-200);
  save();
  res.json({ ok: true });
});

app.use((err, req, res, next) => fail(res, "Bad request"));
setInterval(() => {
  const now = Date.now();
  for (const [code, g] of Object.entries(db.games)) {
    if (over(g)) { g.endedAt ||= now; for (const p of Object.values(g.players)) { p.loc = null; p.home = null; } }
    const stale = (g.endedAt && now - g.endedAt > 864e5) || (!g.started && now - g.created > 6048e5);
    if (stale) {
      for (const [h, t] of Object.entries(db.tokens)) if (t.code === code) delete db.tokens[h];
      delete db.games[code];
    }
  }
  save();
}, 600000);

if (process.env.IAP_DEV === "1") console.warn("IAP_DEV is on: purchases are NOT verified. Never use this in production.");
app.listen(PORT, "127.0.0.1", () => console.log(`bounty server on ${PORT}`));
