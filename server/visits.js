// Site visitors: a light, privacy-friendly counter for the public pages.
//
// Every HTML page view on the public site is logged with the page, the referrer's host,
// device kind and country (from Cloudflare's header when present). No raw IP is stored:
// a visitor is a salted hash of IP + browser that changes every day, which is enough to
// count unique visitors without being able to follow anyone.
// Live page: /admin/visitors.html (admin cookie), data: /admin/api/visits.
import crypto from 'node:crypto';

const BOT = /bot|crawl|spider|slurp|facebookexternalhit|whatsapp|telegram|preview|curl|wget|python|headless|lighthouse|monitor|uptime/i;
const KEEP_DAYS = 90;

export function mountVisits({ app, db, requireAdmin }) {
  db.exec(`CREATE TABLE IF NOT EXISTS visits (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    ts INTEGER NOT NULL,
    path TEXT, vid TEXT, ref TEXT, device TEXT, country TEXT
  );
  CREATE INDEX IF NOT EXISTS visits_ts ON visits(ts);`);
  const ins = db.prepare('INSERT INTO visits (ts, path, vid, ref, device, country) VALUES (?, ?, ?, ?, ?, ?)');
  const salt = crypto.randomBytes(16).toString('hex'); // per process; ids also roll daily
  setInterval(() => {
    try { db.prepare('DELETE FROM visits WHERE ts < ?').run(Date.now() - KEEP_DAYS * 86400_000); } catch { /* ignore */ }
  }, 6 * 3600_000).unref();

  const tracked = (p) => p === '/' || p === '/index.html' || p === '/app/' || p === '/app' ||
    /^\/(test|testers|privacy|survey)(\.html)?\/?$/.test(p);

  app.use((req, res, next) => {
    try {
      if (req.method !== 'GET' || !tracked(req.path)) return next();
      const ua = String(req.headers['user-agent'] || '');
      if (!ua || BOT.test(ua) || req.headers.purpose === 'prefetch') return next();
      const day = new Date().toISOString().slice(0, 10);
      const vid = crypto.createHash('sha256').update(`${salt}|${day}|${req.ip}|${ua}`).digest('hex').slice(0, 16);
      let ref = '';
      try {
        const r = new URL(String(req.headers.referer || ''));
        if (!/hadaq\.waal\.dev$/i.test(r.hostname)) ref = r.hostname.replace(/^www\.|^l\.|^lm\.|^m\./, '');
      } catch { /* none */ }
      const device = /iphone|ipad|ipod/i.test(ua) ? 'iOS' : /android/i.test(ua) ? 'Android' : /mobile/i.test(ua) ? 'جوال' : 'كمبيوتر';
      const country = String(req.headers['cf-ipcountry'] || '').slice(0, 2).toUpperCase();
      const p = req.path.replace(/\.html$/, '').replace(/\/$/, '') || '/';
      ins.run(Date.now(), p === '/index' ? '/' : p, vid, ref, device, country);
    } catch { /* never break the page for a counter */ }
    next();
  });

  app.get('/admin/api/visits', requireAdmin, (req, res) => {
    const t = Date.now();
    const midnight = new Date(); midnight.setHours(0, 0, 0, 0);
    const d0 = midnight.getTime();
    const one = (sql, ...a) => db.prepare(sql).get(...a);
    const all = (sql, ...a) => db.prepare(sql).all(...a);
    const hours = all(`SELECT CAST((ts - ?) / 3600000 AS INTEGER) h, COUNT(*) v, COUNT(DISTINCT vid) u
      FROM visits WHERE ts >= ? GROUP BY h ORDER BY h`, t - 24 * 3600_000, t - 24 * 3600_000);
    const days = all(`SELECT date(ts / 1000, 'unixepoch', 'localtime') d, COUNT(*) v, COUNT(DISTINCT vid) u
      FROM visits WHERE ts >= ? GROUP BY d ORDER BY d`, t - 14 * 86400_000);
    res.set('Cache-Control', 'no-store').json({
      now: t,
      live: one('SELECT COUNT(DISTINCT vid) n FROM visits WHERE ts >= ?', t - 5 * 60_000).n,
      today: one('SELECT COUNT(*) v, COUNT(DISTINCT vid) u FROM visits WHERE ts >= ?', d0),
      week: one('SELECT COUNT(*) v FROM visits WHERE ts >= ?', t - 7 * 86400_000),
      total: one('SELECT COUNT(*) v FROM visits'),
      hours, days,
      pages: all('SELECT path k, COUNT(*) n FROM visits WHERE ts >= ? GROUP BY path ORDER BY n DESC LIMIT 8', d0),
      refs: all(`SELECT CASE ref WHEN '' THEN 'مباشر' ELSE ref END k, COUNT(*) n FROM visits WHERE ts >= ? GROUP BY k ORDER BY n DESC LIMIT 8`, t - 7 * 86400_000),
      devices: all('SELECT device k, COUNT(*) n FROM visits WHERE ts >= ? GROUP BY device ORDER BY n DESC', t - 7 * 86400_000),
      countries: all(`SELECT country k, COUNT(*) n FROM visits WHERE ts >= ? AND country != '' GROUP BY country ORDER BY n DESC LIMIT 8`, t - 7 * 86400_000),
      recent: all('SELECT ts, path, ref, device, country FROM visits ORDER BY id DESC LIMIT 25'),
    });
  });
}
