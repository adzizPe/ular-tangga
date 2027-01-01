import { createServer } from "node:http";
import { Server } from "socket.io";
import { pathToFileURL } from "node:url";
import { Arena, check } from "./arena.mjs";

export function createArena(path) {
  const buckets = new Map();
  function limit(ip, type, count) {
    const key = ip + "/" + type;
    const b = buckets.get(key) ?? { n: 0, until: Date.now() + 60000 };
    if (b.until <= Date.now()) {
      b.n = 0;
      b.until = Date.now() + 60000;
    }
    buckets.set(key, b);
    check(++b.n <= count, 429);
  }
  const http = createServer(async (req, res) => {
    res.setHeader("Content-Type", "application/json");
    res.setHeader("Cache-Control", "no-store");
    try {
      const ip = req.headers["x-real-ip"] || req.socket.remoteAddress;
      limit(ip, "api", 900);
      const url = new URL(req.url, "http://localhost");
      check(url.pathname.startsWith("/api/games/snakes/"), 404);
      const route = url.pathname.slice("/api/games/snakes/".length);
      const post = req.method === "POST";
      check(post || req.method === "GET");
      let result;
      if (route === "health")
        result = { arena: 9, turn: !!process.env.TURN_SECRET, publicVoice: !!process.env.TURN_SECRET };
      else {
        const token = req.headers.authorization?.match(
          /^Bearer ([a-f0-9]{48})$/,
        )?.[1];
        check(token, 401);
        let b;
        if (post) {
          let raw = "";
          req.setEncoding("utf8");
          for await (const chunk of req) {
            raw += chunk;
            check(raw.length <= 70000, 413);
          }
          try {
            b = JSON.parse(raw);
          } catch {
            check(false);
          }
          check(b && typeof b === "object");
        }
        if (
          ["profile", "match", "cancel", "rooms"].includes(route) ||
          /^rooms\/\d{8}\/join$/.test(route)
        ) {
          check(post);
          limit(
            ip,
            route.endsWith("/join") ? "join" : "entry",
            route.endsWith("/join") ? 15 : 90,
          );
          const id = arena.account(req.headers["x-rimba-account"], b.name);
          result =
            route === "profile"
              ? arena.profile(id)
              : route === "cancel"
                ? arena.cancel(id)
                : arena.enter(route, id, token, b);
        } else {
          const match = route.match(/^rooms\/(\d{8})(?:\/(actions|social))?$/);
          check(match, 404);
          const [room, member] = arena.seat(match[1], token);
          if (match[2] === "social")
            result = arena.social(
              room,
              member,
              b,
              Number(url.searchParams.get("after")),
            );
          else if (match[2] === "actions" && post)
            result = arena.action(room, member, b);
          else {
            check(!post && !match[2]);
            result = arena.snapshot(room, member);
          }
        }
      }
      res.end(JSON.stringify(result));
    } catch (e) {
      res.statusCode = e.status ?? 500;
      res.end(JSON.stringify({ error: res.statusCode }));
    }
  });
  const io = new Server(http, {
    transports: ["websocket"],
    serveClient: false,
    maxHttpBufferSize: 4096,
  });
  const arena = new Arena(path, (key, msg) => io.to(key).emit("update", msg));
  io.use((s, next) => {
    try {
      limit(
        s.handshake.headers["x-real-ip"] || s.handshake.address,
        "socket",
        80,
      );
      const { code, token } = s.handshake.auth;
      check(typeof token === "string" && token.length === 48);
      const [r, m] = arena.seat(code, token);
      s.data = { code, token, key: m.key };
      next();
    } catch {
      next(new Error("Sesi tidak valid"));
    }
  });
  io.on("connection", (s) => {
    const { code, token, key } = s.data;
    s.join(key);
    s.emit("update", arena.snapshot(...arena.seat(code, token)));
    s.on("action", (b, ack) => {
      if (typeof ack !== "function") return;
      try {
        limit(key, "action", 100);
        const [r, m] = arena.seat(code, token);
        ack(arena.action(r, m, b));
      } catch (e) {
        ack({ error: e.status ?? 500 });
      }
    });
  });
  const timer = setInterval(() => {
    arena.tick();
    for (const [k, b] of buckets) if (b.until < Date.now()) buckets.delete(k);
  }, 1000);
  http.on("close", () => {
    clearInterval(timer);
    arena.db.close();
  });
  return { http, io, arena };
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  createArena(process.env.RIMBA_DB).http.listen(
    Number(process.env.PORT || 3079),
    "127.0.0.1",
  );
}
