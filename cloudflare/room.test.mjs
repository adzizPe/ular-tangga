import test from 'node:test';
import assert from 'node:assert/strict';
import {randomBytes,randomUUID} from 'node:crypto';
import {initial,roll} from './game.mjs';

test('pantulan, ular, tangga, bonus dan kemenangan',()=>{
  for(let p=0;p<100;p++){
    for(let d=1;d<=6;d++){
      const r={game:initial(2),capacity:2,status:'playing',revision:0};
      r.game.positions[0]=p;
      roll(r,1000,d);
      const g=r.game;
      assert.equal(g.turn,d===6||p+d===100?0:1);
      assert.equal(g.winner,p+d===100?0:null);
      assert.equal(g.positions[1],0);
      assert.equal(g.last.landing,p+d>100?200-p-d:p+d);
      if(p===96&&d===5)assert.equal(g.positions[0],81);
      if(p===0&&d===4)assert.equal(g.positions[0],25);
    }
  }
});

const base=process.env.TEST_STAGING==='1'?'https://ular-tangga-azurium-test.jangbinam.workers.dev/api/games/snakes/':'http://127.0.0.1:8787/api/games/snakes/';
const token=()=>randomBytes(24).toString('hex');
async function api(key,path,data,status=200){
  const response=await fetch(base+path,{
    method:data?'POST':'GET',
    headers:{Authorization:'Bearer '+key,'content-type':'application/json'},
    body:data?JSON.stringify(data):undefined
  });
  assert.equal(response.status,status,path+' status '+response.status);
  const result=await response.json();
  for(const k of ['token','password','salt','pin','recent'])assert.ok(!(k in result));
  return result;
}
test('dua klien, sandi, giliran, emote, sinyal audio dan keluar',async()=>{
  const a=token(),b=token();
  const create={password:'0012',capacity:2,token:a,name:'  Si   Raja  '};
  const room=await api(a,'rooms',create);
  assert.match(room.code,/^\d{8}$/);
  assert.equal((await api(a,'rooms',create)).code,room.code);
  const path='rooms/'+room.code;
  await api(b,path,undefined,403);
  await api(b,path+'/join',{password:'12',token:b},403);
  const join=await api(b,path+'/join',{password:'0012',token:b,name:'Luna'});
  assert.deepEqual(join.members.map(m=>m.name),['Si Raja','Luna']);
  assert.equal(join.seat,1);
  assert.equal(join.members.length,2);
  assert.equal(join.members[0].id,undefined);
  const act=(key,r,action,status=200)=>api(key,path+'/actions',{action,actionId:randomUUID(),ready:true,revision:r.revision},status);
  await act(a,join,'start',409);
  const r1=await act(a,join,'ready');
  const r2=await act(b,r1,'ready');
  await act(b,r2,'start',409);
  const playing=await act(a,r2,'start');
  assert.equal(playing.game.turn,0);assert.equal(playing.members[1].name,'Luna');
  assert.equal(playing.deadline-playing.serverTime,30000);
  await act(b,playing,'roll',409);
  const req={action:'roll',actionId:randomUUID(),revision:playing.revision};
  const [first,retry]=await Promise.all([api(a,path+'/actions',req),api(a,path+'/actions',req)]);
  assert.equal(first.game.rolls,1);assert.deepEqual(first.game,retry.game);
  assert.deepEqual((await api(b,path)).game,first.game);
  const send=(k,d,status=200)=>api(k,path+'/social',{...d,eventId:randomUUID()},status);
  await send(a,{kind:'emote',emote:'keren'});
  assert.equal((await api(b,path+'/social?after=0')).events[0].emote,'keren');
  const me=randomUUID(),other=randomUUID();
  for(const [key,session] of [[a,me],[b,other]]){
    await send(key,{kind:'voice',session,enabled:true,join:true});
  }
  const signal={kind:'signal',session:me,to:1,toSession:other};
  await send(a,{...signal,description:{type:'offer',sdp:'v=0\r\nm=video 9'}},400);
  await send(a,{...signal,description:{type:'offer',sdp:'v=0\r\nm=audio 9'}});
  const got=await api(b,path+'/social?after=0');
  assert.equal(got.voices.length,2);
  assert.equal(got.events.at(-1).toSession,other);
  assert.ok(got.rtc.iceServers.length);
  assert.equal((await api(a,path+'/social?after=0')).events.some(e=>e.kind==='signal'),false);
  await act(b,first,'leave');
  assert.equal((await api(a,path)).status,'closed');
});
test('batas percobaan sandi',async()=>{
  const a=token(),b=token();
  const {code}=await api(a,'rooms',{token:a,password:'9',capacity:4});
  for(let i=0;i<6;i++)await api(b,'rooms/'+code+'/join',{token:b,password:'1'},i===5?429:403);
});
test('empat pemain, room penuh, dan lempar otomatis setelah 30 detik',async()=>{
  const keys=[token(),token(),token(),token()];
  const create={password:'42',capacity:4,token:keys[0]};
  let r=await api(keys[0],'rooms',create);
  const path='rooms/'+r.code;
  for(const key of keys.slice(1))r=await api(key,path+'/join',{password:'42',token:key});
  assert.equal(r.members.length,4);
  const extra=token();
  await api(extra,path+'/join',{password:'42',token:extra},409);
  const action=(key,action)=>api(key,path+'/actions',{action,ready:true,actionId:randomUUID(),revision:r.revision});
  for(const key of keys)r=await action(key,'ready');
  r=await action(keys[0],'start');
  await new Promise(resolve=>setTimeout(resolve,31000));
  const next=await api(keys[2],path);
  assert.equal(next.game.rolls,1);
  assert.equal(next.game.last.player,0);
  assert.equal(next.game.turn,next.game.last.die===6?0:1);
});

test('live: update privat untuk host, tolak orang luar, emote dan lempar',async t=>{
  const {default:WebSocket}=await import('ws');
  const {once}=await import('node:events');
  const a=token(),b=token();
  const r=await api(a,'rooms',{password:'0021',capacity:2,token:a});
  const path='rooms/'+r.code;
  const socket=key=>new WebSocket(base.replace(/^http/,'ws')+path+'/live',{headers:{Authorization:'Bearer '+key},handshakeTimeout:7000});
  const outsider=socket(b);
  const [,rejected]=await once(outsider,'unexpected-response');
  assert.equal(rejected.statusCode,403);rejected.resume();outsider.on("error",()=>{});outsider.terminate();
  const ws=socket(a);t.after(()=>ws.terminate());
  const receive=async()=>JSON.parse((await once(ws,'message',{signal:AbortSignal.timeout(7000)}))[0].toString());
  assert.equal((await receive()).seat,0);
  let push=receive();
  const join=await api(b,path+'/join',{password:'0021',token:b});
  const update=await push;
  assert.equal(update.seat,0);assert.equal(update.members.length,2);
  assert.ok(!JSON.stringify(update).includes(a));assert.equal(update.members[1].id,undefined);
  let rev=join.revision;
  for(const [key,action] of [[a,'ready'],[b,'ready'],[a,'start'],[a,'roll']]){
    push=receive();
    const start=Date.now();
    const response=await api(key,path+'/actions',{action,actionId:randomUUID(),ready:true,revision:rev});
    const frame=await push;
    console.log(action,Date.now()-start,'ms');
    assert.equal(frame.revision,response.revision);
    assert.deepEqual(frame.game,response.game);rev=response.revision;
  }
  push=receive();
  await api(b,path+'/social',{kind:'emote',eventId:randomUUID(),emote:'keren'});
  assert.equal((await push).emote,'keren');
  const guest=socket(b);t.after(()=>guest.terminate());
  const guestFrame=async()=>JSON.parse((await once(guest,'message',{signal:AbortSignal.timeout(7000)}))[0].toString());
  assert.equal((await guestFrame()).seat,1);
  const sessions=[randomUUID(),randomUUID()];
  for(const [seat,key] of [a,b].entries()){
    const events=Promise.all([receive(),guestFrame()]);
    await api(key,path+'/social',{kind:'voice',session:sessions[seat],enabled:true,join:true,eventId:randomUUID()});
    assert.deepEqual(await events,[{voiceUpdate:true},{voiceUpdate:true}]);
  }
  for(const [seat,key] of [a,b].entries()){
    const events=Promise.all([receive(),guestFrame()]);
    await api(key,path+'/social',{kind:'signal',session:sessions[seat],to:1-seat,toSession:sessions[1-seat],
      description:{type:seat?'answer':'offer',sdp:'v=0\r\nm=audio 9'},eventId:randomUUID()});
    assert.deepEqual(await events,[{voiceUpdate:true},{voiceUpdate:true}]);
    const receiver=await api(seat?a:b,path+'/social?after=0');
    assert.equal(receiver.events.at(-1).description.type,seat?'answer':'offer');
    assert.ok(receiver.events.filter(e=>e.kind==='signal').every(e=>e.to===1-seat));
  }
  await api(a,path+'/actions',{action:'leave',actionId:randomUUID(),revision:rev});
});

test('host keluar sebelum mulai menutup lobi tanpa memindahkan tagihan',async()=>{
  const a=token(),b=token();
  const {code}=await api(a,'rooms',{token:a,password:'03',capacity:2});
  const path='rooms/'+code;
  const joined=await api(b,path+'/join',{token:b,password:'03'});
  await api(a,path+'/actions',{action:'leave',actionId:randomUUID(),revision:joined.revision});
  assert.equal((await api(b,path)).status,'closed');
});
