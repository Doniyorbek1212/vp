require('dotenv').config();
const express = require('express');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const PORT = Number(process.env.PORT || 8080);
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD || '';
const WG_INTERFACE = process.env.WG_INTERFACE || 'wg0';
const WG_ENDPOINT = process.env.WG_ENDPOINT || '169.58.16.157:51820';
const WG_PUBLIC_KEY_FILE = process.env.WG_PUBLIC_KEY_FILE || '/etc/wireguard/server_public.key';
const WG_SUBNET_PREFIX = '10.66.66.';
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');
const ADMIN_TOKEN_TTL_MS = 12 * 60 * 60 * 1000;
// Old builds shipped this key inside the app binary, so it is public and must never be redeemable.
const LEAKED_PRO_KEYS = new Set(['AEGIS-PRO-2026']);

// Standard WireGuard Curve25519 key: 32 bytes base64 => 43 chars + '='.
const WG_KEY_RE = /^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw480]=$/;
// New app builds send 32+ random url-safe chars; short/guessable ids are rejected.
const DEVICE_ID_RE = /^[A-Za-z0-9_-]{32,64}$/;
const WG_INTERFACE_RE = /^[A-Za-z0-9_.-]{1,15}$/;

const isValidWgKey = (key) => typeof key === 'string' && WG_KEY_RE.test(key);
const isValidDeviceId = (id) => typeof id === 'string' && DEVICE_ID_RE.test(id);

/** Returns the first free host octet (2..254) not used by any peer, or null when the pool is full. */
function allocateClientIp(peers) {
  const used = new Set(peers.map((p) => p.ip));
  for (let octet = 2; octet <= 254; octet += 1) {
    const ip = `${WG_SUBNET_PREFIX}${octet}`;
    if (!used.has(ip)) return ip;
  }
  return null;
}

/** Fixed-window in-memory limiter. shortcut: per-process only, use Redis if running several instances. */
function createRateLimiter({ windowMs, max }) {
  const hits = new Map();
  return function isLimited(key, now = Date.now()) {
    const entry = hits.get(key);
    if (!entry || now - entry.start >= windowMs) {
      hits.set(key, { start: now, count: 1 });
      if (hits.size > 10000) {
        for (const [k, v] of hits) if (now - v.start >= windowMs) hits.delete(k);
      }
      return false;
    }
    entry.count += 1;
    return entry.count > max;
  };
}

function safeEqual(a, b) {
  const ha = crypto.createHash('sha256').update(String(a)).digest();
  const hb = crypto.createHash('sha256').update(String(b)).digest();
  return crypto.timingSafeEqual(ha, hb);
}

function readServerWgPublicKey() {
  try {
    if (fs.existsSync(WG_PUBLIC_KEY_FILE)) {
      return fs.readFileSync(WG_PUBLIC_KEY_FILE, 'utf8').trim();
    }
  } catch (err) {
    console.error('Cannot read WireGuard public key file:', err.message);
  }
  return process.env.WG_PUBLIC_KEY || '';
}

function initialDb() {
  return {
    servers: [
      {
        id: 'main-vps',
        country: process.env.SERVER_COUNTRY || 'Germany',
        city: process.env.SERVER_CITY || 'Primary VPS',
        countryCode: (process.env.SERVER_COUNTRY_CODE || 'DE').toUpperCase(),
        flag: process.env.SERVER_FLAG || '🇩🇪',
        region: process.env.SERVER_REGION || 'europe',
        endpoint: WG_ENDPOINT,
        publicKey: readServerWgPublicKey(),
        virtualIp: `${WG_SUBNET_PREFIX}1`,
        isPro: false,
        enabled: true,
      },
    ],
    peers: [],
    proKeys: [],
  };
}

function loadDb() {
  if (!fs.existsSync(DB_FILE)) {
    const initial = initialDb();
    saveDb(initial);
    return initial;
  }
  const db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
  let changed = false;
  // Keep main VPS public key synced with actual /etc/wireguard/server_public.key
  const livePubKey = readServerWgPublicKey();
  for (const s of db.servers) {
    if (livePubKey && s.endpoint === WG_ENDPOINT && s.publicKey !== livePubKey) {
      s.publicKey = livePubKey;
      changed = true;
    }
  }
  const before = db.proKeys.length;
  db.proKeys = db.proKeys.filter((k) => !LEAKED_PRO_KEYS.has(k.key));
  if (db.proKeys.length !== before) changed = true;
  if (changed) saveDb(db);
  return db;
}

function saveDb(db) {
  // Write-then-rename so a crash mid-write never leaves a truncated db.json.
  const tmp = `${DB_FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(db, null, 2), 'utf8');
  fs.renameSync(tmp, DB_FILE);
}

function wg(args, options = {}) {
  return execFileSync('wg', args, { encoding: 'utf8', timeout: 5000, stdio: 'pipe', ...options });
}

function persistWgConfig() {
  try {
    execFileSync('wg-quick', ['save', WG_INTERFACE], { stdio: 'pipe', timeout: 5000 });
  } catch (err) {
    console.error('wg-quick save failed:', err.message);
  }
}

function tryRegisterWgPeerOnSystem(publicKey, clientIp) {
  if (!isValidWgKey(publicKey)) return false;
  try {
    wg(['set', WG_INTERFACE, 'peer', publicKey, 'allowed-ips', `${clientIp}/32`]);
    persistWgConfig();
    return true;
  } catch (err) {
    console.error('wg set peer failed:', err.message);
    return false;
  }
}

function tryRemoveWgPeerOnSystem(publicKey) {
  if (!isValidWgKey(publicKey)) return false;
  try {
    wg(['set', WG_INTERFACE, 'peer', publicKey, 'remove']);
    persistWgConfig();
    return true;
  } catch (err) {
    console.error('wg remove peer failed:', err.message);
    return false;
  }
}

function generateWgKeyPairOnSystem() {
  const privateKey = wg(['genkey']).trim();
  const publicKey = wg(['pubkey'], { input: privateKey }).trim();
  return { privateKey, publicKey };
}

function createApp() {
  const app = express();
  // Trust X-Forwarded-For only from a reverse proxy on this host (nginx), so rate limits see real client IPs.
  app.set('trust proxy', process.env.TRUST_PROXY || 'loopback');
  app.use(express.json({ limit: '16kb' }));

  const adminTokens = new Map(); // token -> expiresAt
  const registerLimiter = createRateLimiter({ windowMs: 60 * 60 * 1000, max: 10 });
  const redeemLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 10 });
  const loginLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 5 });

  function requireAdmin(req, res, next) {
    const auth = req.headers.authorization || '';
    const token = auth.startsWith('Bearer ') ? auth.slice(7).trim() : '';
    const expiresAt = adminTokens.get(token);
    if (!token || !expiresAt || expiresAt < Date.now()) {
      adminTokens.delete(token);
      return res.status(401).json({ ok: false, error: 'Unauthorized' });
    }
    return next();
  }

  // ---------------- PUBLIC MOBILE APP API ----------------

  app.get('/v1/health', (req, res) => {
    res.json({ ok: true, service: 'AegisVPN API', timestamp: new Date().toISOString() });
  });

  app.get('/v1/servers', (req, res) => {
    const db = loadDb();
    const active = db.servers.filter((s) => s.enabled !== false);
    res.json({ servers: active });
  });

  // Registers a mobile device and returns a live WireGuard peer config.
  app.post('/v1/peers/register', (req, res) => {
    const deviceId = req.body && req.body.deviceId;
    if (!isValidDeviceId(deviceId)) {
      return res.status(400).json({ ok: false, error: 'Invalid deviceId' });
    }

    const db = loadDb();
    const existing = db.peers.find((p) => p.deviceId === deviceId);
    if (existing) {
      return res.json({
        ok: true,
        address: `${existing.ip}/32`,
        privateKey: existing.privateKey,
        publicKey: existing.publicKey,
        serverPublicKey: readServerWgPublicKey(),
        endpoint: WG_ENDPOINT,
      });
    }

    if (registerLimiter(req.ip)) {
      return res.status(429).json({ ok: false, error: 'Too many registrations, try later' });
    }

    const ip = allocateClientIp(db.peers);
    if (!ip) {
      return res.status(503).json({ ok: false, error: 'No free tunnel addresses' });
    }

    let pair;
    try {
      pair = generateWgKeyPairOnSystem();
    } catch (err) {
      console.error('wg genkey failed:', err.message);
      return res.status(500).json({ ok: false, error: 'WireGuard tools unavailable on server' });
    }

    if (!tryRegisterWgPeerOnSystem(pair.publicKey, ip)) {
      return res.status(500).json({ ok: false, error: 'Could not add WireGuard peer' });
    }

    db.peers.push({
      id: crypto.randomUUID(),
      deviceId,
      ip,
      publicKey: pair.publicKey,
      privateKey: pair.privateKey,
      appliedToWg: true,
      createdAt: new Date().toISOString(),
    });
    saveDb(db);

    return res.json({
      ok: true,
      address: `${ip}/32`,
      privateKey: pair.privateKey,
      publicKey: pair.publicKey,
      serverPublicKey: readServerWgPublicKey(),
      endpoint: WG_ENDPOINT,
    });
  });

  app.post('/v1/auth/redeem', (req, res) => {
    if (redeemLimiter(req.ip)) {
      return res.status(429).json({ ok: false, error: 'Too many attempts, try later' });
    }
    const key = String((req.body && req.body.key) || '').trim().toUpperCase();
    if (!key) return res.status(400).json({ ok: false, error: 'Key required' });

    const db = loadDb();
    const found = db.proKeys.find((k) => k.key === key && !k.used);
    if (!found) {
      return res.status(404).json({ ok: false, error: 'Invalid or already used key' });
    }

    found.used = true;
    found.usedAt = new Date().toISOString();
    saveDb(db);

    return res.json({ ok: true, plan: 'pro', days: found.days });
  });

  // ---------------- WEB ADMIN PANEL API ----------------

  app.post('/api/admin/login', (req, res) => {
    if (loginLimiter(req.ip)) {
      return res.status(429).json({ ok: false, error: 'Too many attempts, try later' });
    }
    const password = String((req.body && req.body.password) || '');
    if (!safeEqual(password, ADMIN_PASSWORD)) {
      return res.status(401).json({ ok: false, error: 'Invalid password' });
    }
    const token = crypto.randomBytes(24).toString('hex');
    adminTokens.set(token, Date.now() + ADMIN_TOKEN_TTL_MS);
    return res.json({ ok: true, token });
  });

  app.get('/api/admin/overview', requireAdmin, (req, res) => {
    const db = loadDb();
    let wgStatus = '';
    try {
      wgStatus = wg(['show', WG_INTERFACE], { timeout: 4000 });
    } catch (_) {
      wgStatus = 'WireGuard interface info unavailable';
    }
    res.json({
      ok: true,
      endpoint: WG_ENDPOINT,
      serverPublicKey: readServerWgPublicKey(),
      servers: db.servers,
      peers: db.peers.map((p) => ({
        id: p.id,
        deviceId: p.deviceId,
        ip: p.ip,
        publicKey: p.publicKey,
        createdAt: p.createdAt,
      })),
      proKeys: db.proKeys,
      wgStatus,
    });
  });

  app.post('/api/admin/servers', requireAdmin, (req, res) => {
    const db = loadDb();
    const body = req.body || {};
    const publicKey = String(body.publicKey || readServerWgPublicKey()).trim();
    if (!isValidWgKey(publicKey)) {
      return res.status(400).json({ ok: false, error: 'Invalid server public key' });
    }
    const server = {
      id: String(body.id || `srv-${Date.now()}`).trim(),
      country: String(body.country || '').trim(),
      city: String(body.city || '').trim(),
      countryCode: String(body.countryCode || '').trim().toUpperCase().slice(0, 2),
      flag: String(body.flag || '🌍').trim(),
      region: ['europe', 'americas', 'asia'].includes(body.region) ? body.region : 'europe',
      endpoint: String(body.endpoint || WG_ENDPOINT).trim(),
      publicKey,
      virtualIp: String(body.virtualIp || `${WG_SUBNET_PREFIX}1`).trim(),
      isPro: body.isPro === true,
      enabled: true,
    };
    if (!server.country || !server.city || server.countryCode.length !== 2) {
      return res.status(400).json({ ok: false, error: 'country, city and 2-letter countryCode required' });
    }
    if (db.servers.some((s) => s.id === server.id)) {
      return res.status(409).json({ ok: false, error: 'Server id already exists' });
    }
    db.servers.push(server);
    saveDb(db);
    res.json({ ok: true, server });
  });

  app.patch('/api/admin/servers/:id/toggle', requireAdmin, (req, res) => {
    const db = loadDb();
    const srv = db.servers.find((s) => s.id === req.params.id);
    if (!srv) return res.status(404).json({ ok: false });
    srv.enabled = srv.enabled === false;
    saveDb(db);
    res.json({ ok: true, server: srv });
  });

  app.delete('/api/admin/servers/:id', requireAdmin, (req, res) => {
    const db = loadDb();
    db.servers = db.servers.filter((s) => s.id !== req.params.id);
    saveDb(db);
    res.json({ ok: true });
  });

  app.post('/api/admin/keys', requireAdmin, (req, res) => {
    const db = loadDb();
    const days = Math.min(3650, Math.max(1, Math.floor(Number(req.body && req.body.days) || 30)));
    const key = `AEGIS-${crypto.randomBytes(4).toString('hex').toUpperCase()}-${crypto
      .randomBytes(4)
      .toString('hex')
      .toUpperCase()}`;
    const entry = { key, days, used: false, createdAt: new Date().toISOString() };
    db.proKeys.unshift(entry);
    saveDb(db);
    res.json({ ok: true, entry });
  });

  app.delete('/api/admin/peers/:id', requireAdmin, (req, res) => {
    const db = loadDb();
    const peer = db.peers.find((p) => p.id === req.params.id);
    if (peer) {
      tryRemoveWgPeerOnSystem(peer.publicKey);
      db.peers = db.peers.filter((p) => p.id !== req.params.id);
      saveDb(db);
    }
    res.json({ ok: true });
  });

  // Serve Admin Web UI
  app.get(['/', '/admin'], (req, res) => {
    res.set({
      'Content-Security-Policy': "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
      'X-Content-Type-Options': 'nosniff',
      'X-Frame-Options': 'DENY',
      'Referrer-Policy': 'no-referrer',
    });
    res.sendFile(path.join(__dirname, 'public', 'admin.html'));
  });

  return app;
}

if (require.main === module) {
  if (ADMIN_PASSWORD.length < 12) {
    console.error('ADMIN_PASSWORD env var is required (min 12 chars). Refusing to start.');
    process.exit(1);
  }
  if (!WG_INTERFACE_RE.test(WG_INTERFACE)) {
    console.error(`Invalid WG_INTERFACE "${WG_INTERFACE}". Refusing to start.`);
    process.exit(1);
  }
  fs.mkdirSync(DATA_DIR, { recursive: true });
  createApp().listen(PORT, '0.0.0.0', () => {
    console.log(`AegisVPN API & Web Admin listening on port ${PORT}`);
  });
}

module.exports = { allocateClientIp, createRateLimiter, isValidWgKey, isValidDeviceId, safeEqual };
