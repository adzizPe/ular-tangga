import { DatabaseSync } from "node:sqlite";
import { randomInt, randomUUID, createHash, createHmac } from "node:crypto";
import { initial, roll } from "../cloudflare/game.mjs";

const hash = (s) => createHash("sha256").update(s).digest("hex");
export function check(ok, status = 400) {
  if (!ok) throw Object.assign(new Error("request"), { status });
}
const day = 86400000;
const week = (now) => Math.floor((now + 3 * day + 7 * 3600000) / (7 * day));
const season = (now) => new Date(now + 7 * 3600000).toISOString().slice(0, 7);
const actions = ["start", "ready", "roll", "rematch", "leave"];
const emotes = [
  "keren",
  "kesal",
  "sedih",
  "semangat",
  "senang",
  "tertawa",
  "bingung",
  "kaget",
];
function cleanName(value) {
  check(
    typeof value === "string" &&
      /^[\p{L}\p{M}\p{N} _.-]{1,24}$/u.test(value) &&
      value.trim() &&
      value.length <= 24,
  );
  return value.trim();
}
export class Arena {
  constructor(path = "rimba.sqlite", push = () => {}, clock = Date.now) {
    this.db = new DatabaseSync(path);
    this.db.exec(`PRAGMA journal_mode=WAL;
      CREATE TABLE IF NOT EXISTS players (id TEXT PRIMARY KEY,name TEXT,month TEXT,points INTEGER,wins INTEGER,played INTEGER,prizes INTEGER DEFAULT 0);
      CREATE TABLE IF NOT EXISTS state (id TEXT PRIMARY KEY,data TEXT);
      CREATE INDEX IF NOT EXISTS standings ON players(month,points DESC);`);
    this.clock = clock;
    this.push = push;
    this.rooms = new Map();
    this.cups = new Map();
    this.chat = new Map();
    for (const { id, data } of this.db.prepare("SELECT * FROM state").all()) {
      (id.startsWith("cup-") ? this.cups : this.rooms).set(
        id,
        JSON.parse(data),
      );
    }
  }
  persist(r) {
    this.db
      .prepare("INSERT OR REPLACE INTO state VALUES (?,?)")
      .run(r.code, JSON.stringify(r));
  }
  account(secret, name) {
    check(typeof secret === "string" && /^[a-f0-9]{64}$/.test(secret), 401);
    const id = hash(secret);
    if (name !== undefined) {
      this.db
        .prepare(
          "INSERT INTO players VALUES (?,?,?,0,0,0,0) ON CONFLICT(id) DO UPDATE SET name=excluded.name",
        )
        .run(id, cleanName(name), season(this.clock()));
    }
    check(this.db.prepare("SELECT id FROM players WHERE id=?").get(id), 401);
    return id;
  }
  profile(id) {
    const now = this.clock(),
      month = season(now);
    const p = this.db.prepare("SELECT * FROM players WHERE id=?").get(id);
    const best = this.db
      .prepare(
        "SELECT name,points,wins,played FROM players WHERE month=? AND played>0 ORDER BY points DESC,wins DESC,id LIMIT 50",
      )
      .all(month);
    return {
      id: id.slice(0, 10),
      month,
      points: p.month === month ? p.points : 0,
      prizes: p.prizes,
      best,
      week: week(now),
      ends: (week(now) + 1) * 7 * day - 3 * day - 7 * 3600000,
      cups: [...this.cups.values()]
        .filter((c) => c.winner || c.players.some((m) => m.id === id))
        .slice(-12)
        .reverse()
        .map((c) => ({
          size: c.size,
          week: c.week,
          champion: c.winner?.name,
          rounds: c.rounds.map((round) =>
            round.map((g) => ({
              a: g.a.name,
              b: g.b.name,
              winner: g.winner?.name,
            })),
          ),
        })),
    };
  }
  seat(code, token) {
    const r = this.rooms.get(code);
    check(r && this.clock() < r.expires, 404);
    const m = r.members.find((p) => p.key === hash(token));
    check(m, 403);
    m.last = this.clock();
    return [r, m];
  }
  snapshot(r, m) {
    const now = this.clock();
    return {
      code: r.code,
      seat: m.seat,
      capacity: r.capacity,
      hostSeat: 0,
      revision: r.revision,
      status: r.status,
      deadline: r.deadline,
      serverTime: now,
      expiresAt: r.expires,
      reason: r.reason,
      game: r.game,
      kind: r.kind,
      round: r.round,
      matchId: r.matchId,
      members: r.members.map(({ seat, name, ready, last }) => ({
        seat,
        name,
        ready,
        connected: now - last < 45000,
      })),
    };
  }
  changed(r) {
    this.persist(r);
    for (const m of r.members) this.push(m.key, this.snapshot(r, m));
  }
  make(members, capacity, kind, pin) {
    let code;
    do {
      code = String(randomInt(10000000, 100000000));
    } while (this.rooms.has(code));
    const r = {
      code,
      members: members.map((p, seat) => ({ ...p, seat })),
      capacity,
      kind,
      revision: 0,
      status: "lobby",
      reason: "",
      pin: pin ? hash(code + pin) : null,
      expires: this.clock() + 2 * 3600000,
      game: null,
      deadline: null,
      seen: [],
    };
    this.rooms.set(code, r);
    return r;
  }
  start(r) {
    r.game = initial(r.capacity);
    r.matchId = randomUUID();
    r.status = "playing";
    r.deadline = this.clock() + 30000;
    r.expires = this.clock() + 3 * 3600000;
    r.revision++;
    this.chat.delete(r.code);
  }
  enter(path, id, token, b) {
    const now = this.clock(),
      key = hash(token),
      name = cleanName(b.name),
      capacity = b.capacity;
    check([2, 3, 4].includes(capacity));
    const existing = [...this.rooms.values()].find(
      (r) =>
        r.expires > now && r.members.some((m) => m.key === key && m.id === id),
    );
    if (existing) return this.snapshot(...this.seat(existing.code, token));
    const m = { name, id, key, last: now, ready: false };
    let r;
    if (path === "match") {
      const kind = b.kind ?? "ranked";
      check(["ranked", "team", "cup"].includes(kind));
      const active = [...this.rooms.values()].find(
        (x) =>
          x.expires > now &&
          x.kind !== "private" &&
          ["playing", "lobby"].includes(x.status) &&
          x.members.some((p) => p.id === id),
      );
      if (active) {
        const p = active.members.find((p) => p.id === id);
        p.key = key;
        p.last = now;
        this.changed(active);
        return this.snapshot(active, p);
      }
      m.ready = true;
      if (kind === "cup") {
        const size = b.size;
        check([8, 16, 32].includes(size));
        const weekId = week(now);
        let c = [...this.cups.values()].find(
          (c) => c.week === weekId && c.players.some((p) => p.id === id),
        );
        if (c?.rounds.length) {
          const last = c.rounds.at(-1);
          if (!c.winner && last.some((g) => g.winner?.id === id))
            return { waiting: 1, size: 0 };
          return { eliminated: true, champion: c.winner?.name };
        }
        c ??= [...this.cups.values()].find(
          (c) => c.week === weekId && c.size === size && !c.rounds.length,
        );
        if (!c) {
          c = {
            code: "cup-" + randomUUID(),
            size,
            players: [],
            week: weekId,
            rounds: [],
          };
          this.cups.set(c.code, c);
        }
        const prev = c.players.find((p) => p.id === id);
        if (prev) Object.assign(prev, m);
        else c.players.push(m);
        if (c.players.length < c.size) {
          this.persist(c);
          return { waiting: c.players.length, size: c.size };
        }
        this.pair(c, c.players);
        const pair = [...this.rooms.values()].find(
          (x) => x.cup === c.code && x.members.some((p) => p.id === id),
        );
        return this.snapshot(...this.seat(pair.code, token));
      }
      this.cancel(id);
      const count = kind === "team" ? 4 : 2;
      r = [...this.rooms.values()].find(
        (x) =>
          x.kind === kind &&
          x.status === "lobby" &&
          x.expires > now &&
          x.members.every((p) => now - p.last < 30000),
      );
      if (!r) r = this.make([], count, kind);
      r.members.push({ ...m, seat: r.members.length });
      r.revision++;
      if (r.members.length === count) this.start(r);
    } else {
      check(typeof b.password === "string" && /^\d{1,4}$/.test(b.password));
      if (path === "rooms") {
        check(
          ![...this.rooms.values()].some(
            (x) =>
              x.kind === "private" &&
              ["lobby", "playing"].includes(x.status) &&
              x.expires > now &&
              x.members[0]?.id === id,
          ),
          409,
        );
        r = this.make([m], capacity, "private", b.password);
      } else {
        r = this.rooms.get(path.split("/")[1]);
        check(r && r.expires > now, 404);
        check(r.kind === "private" && r.pin === hash(r.code + b.password), 403);
        check(
          r.status === "lobby" &&
            r.members.length < r.capacity &&
            !r.members.some((p) => p.id === id),
          409,
        );
        r.members.push({
          ...m,
          seat: [1, 2, 3].find((i) => !r.members.some((p) => p.seat === i)),
        });
        r.revision++;
      }
    }
    this.changed(r);
    return this.snapshot(...this.seat(r.code, token));
  }
  pair(c, players) {
    const round = [];
    c.rounds.push(round);
    for (let i = 0; i < players.length; i += 2) {
      const a = players[i],
        b = players[i + 1];
      const last = this.clock();
      const r = this.make(
        [
          { ...a, last },
          { ...b, last },
        ],
        2,
        "cup",
      );
      r.cup = c.code;
      r.round = c.rounds.length;
      this.start(r);
      round.push({ a, b, code: r.code });
      this.changed(r);
    }
    this.persist(c);
  }
  complete(r, win) {
    if (r.settled || r.kind === "private") return;
    r.settled = true;
    const month = season(this.clock());
    this.db.exec("BEGIN IMMEDIATE");
    try {
      for (const m of r.members) {
        const won = r.kind === "team" ? m.seat % 2 === win % 2 : m.seat === win;
        this.db
          .prepare(
            `UPDATE players SET points=MAX(0,(CASE WHEN month=? THEN points ELSE 0 END)+?),
          wins=(CASE WHEN month=? THEN wins ELSE 0 END)+?,played=(CASE WHEN month=? THEN played ELSE 0 END)+1,month=? WHERE id=?`,
          )
          .run(month, won ? 30 : -10, month, Number(won), month, month, m.id);
      }
      if (r.cup) {
        const c = this.cups.get(r.cup),
          round = c.rounds.at(-1);
        const g = round.find((g) => g.code === r.code);
        g.winner = win === 0 ? g.a : g.b;
        if (round.length === 1) {
          c.winner = g.winner;
          this.db
            .prepare("UPDATE players SET prizes=prizes+1 WHERE id=?")
            .run(c.winner.id);
        } else if (round.every((g) => g.winner))
          this.pair(
            c,
            round.map((g) => g.winner),
          );
        this.persist(c);
      }
      this.persist(r);
      this.db.exec("COMMIT");
    } catch (e) {
      this.db.exec("ROLLBACK");
      throw e;
    }
  }
  leave(r, m) {
    if (r.status === "playing" && r.kind !== "private") {
      const win = (m.seat + 1) % r.capacity;
      if (r.cup || r.game.rolls > 0) this.complete(r, win);
    }
    if (r.status === "lobby" && r.kind === "private" && m.seat !== 0)
      r.members = r.members.filter((p) => p !== m);
    else if (r.status !== "finished" || r.kind === "private") {
      r.status = "closed";
      r.reason = r.cup
        ? "Pertandingan berakhir karena pemain keluar. Periksa bagan di Rank."
        : r.kind === "private"
          ? "Room telah ditutup."
          : "Seorang pemain keluar. Silakan cari lawan lagi.";
      r.deadline = null;
      r.expires = this.clock() + 60000;
      this.chat.delete(r.code);
    }
    r.revision++;
    this.changed(r);
    return { left: true };
  }
  action(r, m, b) {
    check(
      actions.includes(b.action) &&
        typeof b.actionId === "string" &&
        b.actionId.length <= 64,
    );
    if (r.seen.includes(b.actionId)) return this.snapshot(r, m);
    if (b.action === "leave") return this.leave(r, m);
    check(b.revision === r.revision, 409);
    if (b.action === "roll") {
      check(r.status === "playing" && r.game.turn === m.seat, 409);
      roll(r, this.clock());
      if (r.status === "finished") this.complete(r, r.game.winner);
    } else {
      check(r.kind === "private", 403);
      if (b.action === "ready") {
        check(r.status === "lobby", 409);
        m.ready = b.ready === true;
        r.revision++;
      } else {
        check(m.seat === 0, 403);
        check(
          (b.action === "rematch" && r.status === "finished") ||
            (b.action === "start" &&
              r.status === "lobby" &&
              r.members.length === r.capacity &&
              r.members.every((m) => m.ready)),
          409,
        );
        this.start(r);
      }
    }
    r.seen = [...r.seen.slice(-31), b.actionId];
    this.changed(r);
    return this.snapshot(r, m);
  }
  tick() {
    const now = this.clock();
    for (const [code, r] of this.rooms) {
      if (r.expires <= now && r.status === "playing" && r.cup) {
        const [a, b] = r.game.positions;
        this.complete(r, a === b ? randomInt(2) : Number(b > a));
      }
      if (r.expires <= now) {
        this.rooms.delete(code);
        this.chat.delete(code);
        this.db.prepare("DELETE FROM state WHERE id=?").run(code);
        continue;
      }
      if (r.kind !== "private" && ["lobby", "playing"].includes(r.status)) {
        const gone = r.members.find(
          (m) => now - m.last > (r.status === "playing" ? 120000 : 35000),
        );
        if (gone) {
          this.leave(r, gone);
          continue;
        }
      }
      if (r.status === "playing" && now >= r.deadline) {
        roll(r, now);
        if (r.status === "finished") this.complete(r, r.game.winner);
        this.changed(r);
      }
    }
    for (const [code, c] of this.cups) {
      if (c.week + 8 < week(now) || (!c.rounds.length && c.week < week(now))) {
        this.cups.delete(code);
        this.db.prepare("DELETE FROM state WHERE id=?").run(code);
      } else if (!c.rounds.length) {
        const remaining = c.players.filter((m) => now - m.last < 30000);
        if (remaining.length !== c.players.length) {
          c.players = remaining;
          this.persist(c);
        }
      }
    }
  }
  cancel(id) {
    for (const c of this.cups.values())
      if (!c.rounds.length && c.players.some((m) => m.id === id)) {
        c.players = c.players.filter((m) => m.id !== id);
        this.persist(c);
      }
    return { left: true };
  }
  social(r, m, b, after = 0) {
    check(r.status === "playing", 409);
    const now = this.clock(),
      seat = m.seat;
    const s = this.chat.get(r.code) ?? { voices: [], events: [], seq: 0 };
    this.chat.set(r.code, s);
    s.voices = s.voices.filter((v) => v.at > now - 18000);
    s.events = s.events.filter((e) => e.at > now - 45000).slice(-64);
    if (!b) {
      const iceServers = [{ urls: "stun:stun.cloudflare.com:3478" }];
      if (process.env.TURN_SECRET && s.voices.some((v) => v.seat === seat)) {
        const username =
          Math.ceil(now / 1000 + 3600) + ":" + m.key.slice(0, 12);
        iceServers.push({
          urls: ["udp", "tcp"].map(
            (t) =>
              "turn:" +
              (process.env.TURN_HOST || "129.226.88.24") +
              ":3478?transport=" +
              t,
          ),
          username,
          credential: createHmac("sha1", process.env.TURN_SECRET)
            .update(username)
            .digest("base64"),
        });
      }
      return {
        serverTime: now,
        voices: s.voices,
        events: s.events.filter(
          (e) => e.id > after && (e.kind === "emote" || e.to === seat),
        ),
        rtc: { iceServers },
      };
    }
    check(typeof b.eventId === "string" && b.eventId.length <= 64);
    if (s.events.some((e) => e.seat === seat && e.eventId === b.eventId)) return { ok: true };
    const event = {
      id: ++s.seq,
      eventId: b.eventId,
      at: now,
      seat,
      kind: b.kind,
    };
    if (b.kind === "emote") {
      check(emotes.includes(b.emote));
      event.emote = b.emote;
      s.events.push(event);
    } else {
      const shared = r.kind === "ranked" || r.kind === "team";
      check(shared || r.kind === "private", 403);
      // Pertandingan publik hanya menggunakan relai, tanpa alamat langsung antar pemain.
      if (shared) check(process.env.TURN_SECRET, 503);
      check(typeof b.session === "string" && b.session.length === 36);
      if (b.kind === "voice") {
        const old = s.voices.find((v) => v.seat === seat);
        check(typeof b.enabled === "boolean");
        check((b.join === true && b.enabled) || old?.session === b.session, 409);
        s.voices = s.voices.filter((v) => v.seat !== seat);
        if (b.enabled)
          s.voices.push({
            seat,
            session: b.session,
            muted: !!b.muted,
            at: now,
          });
      } else {
        check(
          b.kind === "signal" &&
            b.to !== seat &&
            s.voices.some((v) => v.seat === seat && b.session === v.session) &&
            s.voices.some((v) => v.seat === b.to && b.toSession === v.session),
          403,
        );
        const d = b.description;
        check(
          ["answer", "offer"].includes(d?.type) &&
            typeof d.sdp === "string" &&
            d.sdp.length < 60000 &&
            d.sdp.startsWith("v=0") &&
            /^m=audio /m.test(d.sdp) &&
            !/^m=(?!audio )/m.test(d.sdp),
        );
        if (shared) {
          const candidates = d.sdp.split(/\r?\n/).filter((l) => l.startsWith("a=candidate:"));
          check(candidates.length && candidates.every((l) => / typ relay(?: |$)/.test(l)));
        }
        s.events.push({
          ...event,
          to: b.to,
          session: b.session,
          toSession: b.toSession,
          description: { type: d.type, sdp: d.sdp },
        });
      }
    }
    for (const p of r.members)
      if (p !== m)
        this.push(p.key, b.kind === "emote" ? event : { voiceUpdate: true });
    return { ok: true };
  }
}
