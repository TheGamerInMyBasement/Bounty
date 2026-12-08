import express from "express";
import crypto from "node:crypto";
import fs from "node:fs";

const PORT = process.env.PORT || 8787;
const FILE = process.env.DATA_FILE || "data.json";
const db = fs.existsSync(FILE) ? JSON.parse(fs.readFileSync(FILE, "utf8")) : { games: {}, tokens: {} };
const save = () => fs.writeFileSync(FILE, JSON.stringify(db));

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
const leader = (g) => Object.values(g.players).sort((a, b) => b.xp - a.xp)[0]?.name || null;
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
  avatar: "person.fill", color: "1F3A60", coins: 0, xp: 0, kills: 0, alive: true,
  loc: null, home: null, boost: false, armor: 0, bounty: 0, collected: 0, inv: {}, fx: {}, done: [],
});

function addPlayer(g, name) {
  const p = fresh(name);
  g.players[p.id] = p;
  const token = crypto.randomBytes(24).toString("hex");
  db.tokens[token] = { code: g.code, pid: p.id };
  return { code: g.code, token };
}

const pub = (p) => ({
  id: p.id, name: p.name, avatar: p.avatar, color: p.color, coins: p.coins, xp: p.xp,
  level: levelOf(p.xp), rank: rankOf(p.xp), kills: p.kills, alive: p.alive, bounty: p.bounty, shielded: warded(p),
});

function view(g, me) {
  const lv = levelOf(me.xp);
  return {
    game: {
      code: g.code, name: g.name, zone: g.zone, endsAt: g.endsAt, windows: g.windows,
      captureRange: g.captureRange, homeRadius: g.homeRadius,
      assassinActive: inWindow(g), over: Date.now() > g.endsAt, winner: Date.now() > g.endsAt ? leader(g) : null,
    },
    me: {
      ...pub(me), home: me.home, hidden: isHidden(g, me),
      curLevelXp: 40 * (lv - 1) ** 2, nextLevelXp: 40 * lv ** 2,
      armor: me.armor, boostReady: me.boost,
      badges: BADGES.map(([name, detail, test]) => ({ name, detail, earned: !!test(me, g) })),
      active: Object.entries(me.fx).filter(([, u]) => u > Date.now()).map(([key, until]) => ({ key, name: SHOP[key].name, until })),
      inventory: Object.entries(me.inv).filter(([, n]) => n > 0).map(([key, count]) => ({ key, name: SHOP[key].name, count })),
    },
    players: Object.values(g.players)
      .filter((p) => p.id !== me.id && p.alive && p.loc && !isHidden(g, p) &&
        (active(me, "radar") || (!cloaked(p) && Date.now() - p.loc.t < 120000)))
      .map((p) => ({ ...pub(p), lat: p.loc.lat, lng: p.loc.lng })),
    board: Object.values(g.players).sort((a, b) => b.xp - a.xp)
      .map((p) => ({ id: p.id, name: p.name, level: levelOf(p.xp), xp: p.xp, coins: p.coins, kills: p.kills, alive: p.alive, bounty: p.bounty })),
    quests: g.quests.map((q) => ({ ...q, done: me.done.includes(q.id) })),
    shop: Object.entries(SHOP).map(([key, v]) => ({ key, ...v })),
    chat: g.chat.slice(-60),
  };
}

const app = express();
app.use(express.json());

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
  const s = db.tokens[(req.headers.authorization || "").replace("Bearer ", "")];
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
  const g = {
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
  const out = addPlayer(g, name);
  save();
  res.json(out);
});

app.post("/games/:code/join", (req, res) => {
  const g = db.games[String(req.params.code).toUpperCase()];
  if (!g) return fail(res, "No game with that code", 404);
  const out = addPlayer(g, req.body.name);
  save();
  res.json(out);
});

app.put("/me", auth, (req, res) => {
  const { name, avatar, color, home } = req.body, p = req.me;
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
  if (now > g.endsAt) return fail(res, "The game is over");
  if (!inWindow(g)) return fail(res, "Capturing is not allowed right now");
  if (!me.alive || !t.alive) return fail(res, "That player is already out");
  if (!me.loc || !t.loc || now - t.loc.t > 120000) return fail(res, "Target out of range");
  const reach = g.captureRange + 5 + (active(me, "reach") ? 10 : 0);
  if (isHidden(g, t) || dist(me.loc, t.loc) > reach) return fail(res, "Target out of range");
  if (warded(t)) return fail(res, "Target is shielded");
  if (t.armor > 0) {
    t.armor -= 1;
    g.chat.push({ t: now, name: "System", text: `${t.name}'s armor absorbed a capture attempt.` });
    save();
    return fail(res, "Their armor absorbed the capture");
  }
  const reward = 50 * (me.boost ? 2 : 1) + t.bounty;
  if (t.bounty > 0) me.collected += 1;
  me.boost = false; t.bounty = 0;
  me.coins += reward; me.xp += 100 * (active(me, "xpboost") ? 2 : 1); me.kills += 1; t.alive = false;
  g.chat.push({ t: now, name: "System", text: `${me.name} captured ${t.name}.` });
  save();
  res.json({ reward });
});

app.post("/quests/:id/complete", auth, (req, res) => {
  const g = req.game, me = req.me, q = g.quests.find((x) => x.id === req.params.id);
  if (!q) return fail(res, "Quest not found", 404);
  if (Date.now() > g.endsAt) return fail(res, "The game is over");
  if (me.done.includes(q.id)) return fail(res, "Already completed");
  if (!me.loc || dist(me.loc, q) > 60) return fail(res, "You are too far from this quest");
  me.done.push(q.id); me.coins += q.reward; me.xp += q.reward * (active(me, "xpboost") ? 2 : 1);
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
  if (Date.now() > req.game.endsAt) return fail(res, "The game is over");
  if (key === "revive") {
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

app.post("/chat", auth, (req, res) => {
  const text = String(req.body.text || "").trim().slice(0, 280);
  if (!text) return fail(res, "Empty message");
  req.game.chat.push({ t: Date.now(), name: req.me.name, text });
  req.game.chat = req.game.chat.slice(-200);
  save();
  res.json({ ok: true });
});

app.use((err, req, res, next) => fail(res, "Bad request"));
app.listen(PORT, "127.0.0.1", () => console.log(`bounty server on ${PORT}`));
