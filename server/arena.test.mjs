import test from "node:test";
import assert from "node:assert/strict";
import { randomBytes, randomUUID } from "node:crypto";
import { once } from "node:events";
import { io } from "socket.io-client";
import { createArena } from "./index.mjs";
import { Arena } from "./arena.mjs";

function user(a, i) {
  const secret = randomBytes(32).toString("hex"),
    name = "Pemain " + i,
    token = randomBytes(24).toString("hex");
  return { secret, name, token, id: a.account(secret, name) };
}
function join(a, p, kind = "ranked", size = 8) {
  return a.enter("match", p.id, p.token, {
    capacity: 2,
    kind,
    size,
    name: p.name,
  });
}
function move(a, code, p, action, extra = {}) {
  const [r, m] = a.seat(code, p.token);
  return a.action(r, m, {
    revision: r.revision,
    actionId: randomUUID(),
    action,
    ...extra,
  });
}
test("dua perangkat melalui HTTP dan Socket.IO, otorisasi dan retry aksi", async (t) => {
  const { http, io: server, arena } = createArena(":memory:");
  http.listen(0, "127.0.0.1");
  await once(http, "listening");
  const origin = "http://127.0.0.1:" + http.address().port;
  const [p, q] = [0, 1].map((i) => user(arena, i));
  const post = (p, route) =>
    fetch(origin + "/api/games/snakes/" + route, {
      method: "POST",
      headers: {
        "X-Rimba-Account": p.secret,
        Authorization: "Bearer " + p.token,
      },
      body: JSON.stringify({ name: p.name, capacity: 2, kind: "ranked" }),
    }).then((r) => r.json());
  const first = await post(p, "match");
  assert.equal(first.status, "lobby");
  const socket = io(origin, {
    transports: ["websocket"],
    auth: { code: first.code, token: p.token },
  });
  t.after(() => {
    socket.close();
    server.close();
  });
  await once(socket, "connect");
  const next = once(socket, "update");
  const second = await post(q, "match");
  assert.equal(first.code, second.code);
  assert.equal(second.status, "playing");
  await next;
  const body = {
    action: "roll",
    revision: second.revision,
    actionId: randomUUID(),
  };
  const act = () => socket.timeout(1500).emitWithAck("action", body);
  assert.equal((await act()).game.rolls, 1);
  assert.equal((await act()).game.rolls, 1);
  assert.throws(() => arena.seat(second.code, "wrong"), { status: 403 });
  const [room, m] = arena.seat(first.code, p.token);
  assert.throws(() => arena.social(room, m, { eventId: "no", kind: "voice" }));
  assert.equal(JSON.stringify(first).includes(p.secret), false);
});
test("keluar saat bermain menutup room bagi setiap kursi, termasuk tuan rumah", () => {
  for (const capacity of [2, 3, 4]) {
    for (const leaving of [0, capacity - 1]) {
      const sent = new Map();
      const a = new Arena(":memory:", (key, state) => sent.set(key, state));
      const players = Array.from({length: capacity}, (_, i) => user(a, i));
      let code;
      for (const p of players) {
        const path = code ? "rooms/" + code + "/join" : "rooms";
        code = a.enter(path, p.id, p.token, { name: p.name, capacity, password: "007" }).code;
      }
      for (const p of players) move(a, code, p, "ready", { ready: true });
      move(a, code, players[0], "start");
      sent.clear();
      move(a, code, players[leaving], "leave");
      assert.equal(sent.size, capacity);
      for (const state of sent.values()) {
        assert.equal(state.status, "closed");
        assert.equal(state.deadline, null);
        assert.ok(state.game);
      }
      assert.throws(() => move(a, code, players[0], "roll"), {status:409});
      a.db.close();
    }
  }
});
test("room privat dengan sandi, izin suara, TURN dan sinyal terbatas ke penerima", () => {
  const a = new Arena(":memory:"),
    [p, q] = [0, 1].map((i) => user(a, i));
  const { code } = a.enter("rooms", p.id, p.token, {
    name: p.name,
    capacity: 2,
    password: "0007",
  });
  const add = (password) =>
    a.enter("rooms/" + code + "/join", q.id, q.token, {
      name: q.name,
      capacity: 2,
      password,
    });
  assert.throws(() => add("3333"), { status: 403 });
  add("0007");
  for (const member of [p, q]) move(a, code, member, "ready", { ready: true });
  move(a, code, p, "start");
  process.env.TURN_SECRET = randomBytes(32).toString("hex");
  for (const member of [p, q]) {
    member.session = randomUUID();
    a.social(...a.seat(code, member.token), {
      kind: "voice",
      eventId: randomUUID(),
      session: member.session,
      join: true,
      enabled: true,
    });
  }
  const read = (member) => a.social(...a.seat(code, member.token));
  const status = read(p);
  assert.equal(status.voices.length, 2);
  assert.ok(status.rtc.iceServers[1].credential.length > 20);
  assert.equal(JSON.stringify(status).includes(process.env.TURN_SECRET), false);
  a.social(...a.seat(code, p.token), {
    kind: "signal",
    eventId: randomUUID(),
    session: p.session,
    to: 1,
    toSession: q.session,
    description: {
      type: "offer",
      sdp: "v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n",
    },
  });
  assert.equal(read(q).events.length, 1);
  assert.equal(read(p).events.length, 0);
  delete process.env.TURN_SECRET;
});
test("tim berempat, poin musim hanya dari server dan reset bulanan", () => {
  let now = Date.UTC(2026, 0, 18);
  const a = new Arena(
    ":memory:",
    () => {},
    () => now,
  );
  const players = [0, 1, 2, 3].map((i) => user(a, i));
  const rooms = players.map((p) => join(a, p, "team"));
  const { code } = rooms.at(-1);
  assert.equal(rooms.at(-1).status, "playing");
  now += 31000;
  a.tick();
  assert.equal(a.rooms.get(code).game.rolls, 1);
  move(a, code, players[1], "leave");
  assert.deepEqual(
    players.map((p) => a.profile(p.id).points),
    [30, 0, 30, 0],
  );
  now += 31 * 86400000;
  assert.equal(a.profile(players[0].id).points, 0);
});
for (const size of [8, 16, 32])
  test("bagan turnamen " + size + " sampai final dan hadiah satu kali", () => {
    const a = new Arena(":memory:"),
      players = Array.from({ length: size }, (_, i) => user(a, i));
    for (const p of players) join(a, p, "cup", size);
    const cup = [...a.cups.values()][0];
    while (!cup.winner) {
      for (const game of cup.rounds.at(-1)) {
        const room = a.rooms.get(game.code);
        const p = players.find((p) => p.id === game.b.id);
        move(a, room.code, p, "leave");
      }
    }
    assert.equal(cup.rounds.length, Math.log2(size));
    assert.equal(a.profile(players[0].id).prizes, 1);
    assert.equal(a.profile(players[0].id).cups[0].champion, players[0].name);
    const fresh = { ...players[0], token: randomBytes(24).toString("hex") };
    assert.equal(join(a, fresh, "cup", size).eliminated, true);
  });

test("pemain yang menang dapat menunggu lawan berikutnya tanpa kode", () => {
  let now = 10000000;
  const a = new Arena(
    ":memory:",
    () => {},
    () => now,
  );
  const players = Array.from({ length: 8 }, (_, i) => user(a, i));
  players.forEach((p) => join(a, p, "cup", 8));
  const cup = [...a.cups.values()][0];
  const next = { ...players[0], token: randomBytes(24).toString("hex") };
  move(a, cup.rounds[0][0].code, players[1], "leave");
  assert.equal(join(a, next, "cup").waiting, 1);
  for (let i = 1; i < 4; i++)
    move(a, cup.rounds[0][i].code, players[2 * i + 1], "leave");
  assert.equal(join(a, next, "cup").round, 2);
  now += 30000;
  a.tick();
  assert.equal(join(a, next, "cup").game.rolls, 1);
});
test("pencarian dibatalkan dan room tanpa lawan kedaluwarsa", () => {
  let now = 10000000;
  const a = new Arena(
      ":memory:",
      () => {},
      () => now,
    ),
    p = user(a, 0);
  const { code } = join(a, p);
  now += 40000;
  a.tick();
  assert.equal(a.rooms.get(code).status, "closed");
  const next = { ...p, token: randomBytes(24).toString("hex") };
  join(a, next, "cup");
  a.cancel(p.id);
  assert.equal([...a.cups.values()][0].players.length, 0);
});

for (const kind of ["ranked", "team"]) {
  test("Suara " + kind + " hanya lewat relai antar anggota aktif", (t) => {
    const old = process.env.TURN_SECRET;
    const a = new Arena(":memory:");
    t.after(() => {
      a.db.close();
      if (old === undefined) delete process.env.TURN_SECRET;
      else process.env.TURN_SECRET = old;
    });
    const people = Array.from({ length: kind === "team" ? 4 : 2 }, (_, i) => user(a,i));
    const {code} = people.map(p => join(a,p,kind)).at(-1);
    const send = (p,b) => a.social(...a.seat(code,p.token), b && {eventId:randomUUID(), session:p.session,...b});
    const [p,q]=people;
    delete process.env.TURN_SECRET;
    const joinAudio = x => {
      x.session=randomUUID();
      send(x,{kind:"voice",enabled:true,join:true});
    };
    assert.throws(()=>joinAudio(p),{status:503});
    process.env.TURN_SECRET=randomBytes(32).toString("hex");
    joinAudio(p);
    assert.equal(send(q).rtc.iceServers.length,1);
    people.slice(1).forEach(joinAudio);
    assert.equal(send(p).voices.length,people.length);
    const sdp="v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\na=candidate:1 1 udp 12 192.0.2.1 5000 typ ";
    const offer = (type) => send(p, {kind:"signal", to:1, toSession:q.session,description:{type:"offer",sdp:sdp+type+"\r\n"}});
    assert.throws(()=>offer("host"));
    assert.throws(()=>offer("relay\r\nm=video 9"));
    offer("relay");
    assert.equal(send(q).events.length,1);
    for (const other of people.filter(x=>x!==q)) assert.equal(send(other).events.length,0);
    send(q,{kind:"voice",enabled:false});
    assert.throws(()=>offer("relay"),{status:403});
  });
}
