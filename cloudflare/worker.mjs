import {DurableObject} from 'cloudflare:workers';
import {initial,roll} from './game.mjs';

const prefix='/api/games/snakes/';
const enc=new TextEncoder();
const json=(value,status=200)=>Response.json(value,{status,headers:{'Cache-Control':'no-store'}});
const fail=status=>json({error:status},status);
const hex=b=>Array.from(new Uint8Array(b),v=>v.toString(16).padStart(2,'0')).join('');
const hash=async s=>hex(await crypto.subtle.digest('SHA-256',enc.encode(s)));
const uuid=s=>typeof s==='string' && /^[a-f0-9-]{36}$/i.test(s);
const emotes=new Set(['keren','kesal','sedih','semangat','senang','tertawa','bingung','kaget']);

async function pinHash(password,salt,pepper){
  if(pepper){
    const mac=await crypto.subtle.importKey('raw',enc.encode(pepper),{name:'HMAC',hash:'SHA-256'},false,['sign']);
    return hex(await crypto.subtle.sign('HMAC',mac,enc.encode(salt+'/'+password)));
  }
  // Pengujian lokal tanpa secret Cloudflare.
  const key=await crypto.subtle.importKey('raw',enc.encode(password),'PBKDF2',false,['deriveBits']);
  return hex(await crypto.subtle.deriveBits({name:'PBKDF2',hash:'SHA-256',salt:enc.encode(salt),iterations:100000},key,256));
}

async function body(req){
  const reader=req.body?.getReader();
  if(!reader)throw Error();
  const bytes=new Uint8Array(65536);
  let used=0;
  for(;;){
    const {done,value}=await reader.read();
    if(done)break;
    if(used+value.length>bytes.length){await reader.cancel();throw Error();}
    bytes.set(value,used);used+=value.length;
  }
  return JSON.parse(new TextDecoder().decode(bytes.subarray(0,used)));
}

export default {
  async fetch(req,env){
    const url=new URL(req.url);
    if(!url.pathname.startsWith(prefix))return fail(404);
    const path=url.pathname.slice(prefix.length);
    if(path==='health'&&req.method==='GET')return json({ok:true,service:'ular-tangga'});
    const match=/^rooms(?:\/([0-9]{8})(?:\/(join|actions|social|live))?)?$/.exec(path);
    if(!match)return fail(404);
    const op=match[2]??(match[1]?'read':'create');
    const post=req.method==='POST';
    if(!(post||req.method==='GET')||(op!=='social'&&post===((op==='read'||op==='live'))))return fail(405);
    const token=/^Bearer ([a-f0-9]{48})$/.exec(req.headers.get('Authorization')??'')?.[1];
    if(!token)return fail(401);
    let data=null;
    if(post){
      try{data=await body(req);}catch{return fail(400);}
      if(!data||typeof data!=='object'||Array.isArray(data))return fail(400);
      if(op==='create'||op==='join'){
        if(typeof data.password!=='string'||!/^\d{1,4}$/.test(data.password)||data.token!==token)return fail(400);
        if(op==='create'&&![2,3,4].includes(data.capacity))return fail(400);
        delete data.token;
      }
    }
    const identity=await hash('player/'+token);
    // Satu token pembuatan menghasilkan kode yang sama saat respons pertama hilang.
    const code=match[1]??String(parseInt((await hash('room/'+token)).slice(0,12),16)%100000000).padStart(8,'0');
    const room=env.ROOMS.get(env.ROOMS.idFromName(code));
    if(op==='live'){
      if(req.headers.get('Upgrade')?.toLowerCase()!=='websocket')return fail(400);
      return room.fetch('https://internal/live',{headers:{Upgrade:'websocket','X-Member':identity}});
    }
    return room.handle(code,identity,op,data,Number(url.searchParams.get('after')??0));
  }
};

export class Room extends DurableObject {
  voices=new Map();
  events=[];
  cursor=0;
  seen=new Map();
  credentials=null;

  snapshot(r,seat,now){
    return {code:r.code,seat,capacity:r.capacity,hostSeat:r.hostSeat,status:r.status,game:r.game,
      revision:r.revision,deadline:r.deadline,serverTime:now,expiresAt:r.expiresAt,reason:r.reason,
      members:r.members.map(m=>({seat:m.seat,name:m.name,ready:m.ready,connected:now-(this.seen.get(m.seat)??0)<15000}))};
  }
  async fetch(req){
    const id=req.headers.get('X-Member');
    const r=await this.ctx.storage.get('room');
    if(!r||r.expiresAt<=Date.now()||r.status==='closed')return fail(404);
    const member=r.members.find(m=>m.id===id);
    if(!member)return fail(403);
    const [client,server]=Object.values(new WebSocketPair());
    for(const old of this.ctx.getWebSockets(id))old.close(1000,'Reconnected');
    this.ctx.acceptWebSocket(server,[id]);
    this.seen.set(member.seat,Date.now());
    server.send(JSON.stringify(this.snapshot(r,member.seat,Date.now())));
    return new Response(null,{status:101,webSocket:client});
  }
  webSocketMessage(ws){ws.close(1008,'Read only');}
  webSocketClose(ws){ws.close(1000);}
  webSocketError(ws){ws.close(1011);}
  publish(r){
    for(const ws of this.ctx.getWebSockets()){
      try{
        const [id]=this.ctx.getTags(ws);
        const m=r.members.find(member=>member.id===id);
        if(m)ws.send(JSON.stringify(this.snapshot(r,m.seat,Date.now())));
        if(!m||r.status==='closed')ws.close(1000);
      }catch{/* HTTP clients resync independently. */}
    }
  }

  async handle(code,id,op,data,after){
    const response=await this.ctx.blockConcurrencyWhile(async()=>{
      const now=Date.now();
      let r=await this.ctx.storage.get('room');
      if(r&&r.expiresAt<=now){await this.clear();r=null;}
      if(!r){
        if(op!=='create')return fail(404);
        const salt=crypto.randomUUID();
        r={code,capacity:data.capacity,hostSeat:0,status:'lobby',members:[],revision:0,
          game:null,deadline:null,expiresAt:now+21600000,reason:'',salt,
          pin:await pinHash(data.password,salt,this.env.PIN_PEPPER),attempts:[],recent:[]};
      }
      let member=r.members.find(m=>m.id===id);
      if(op==='create'&&r.members.length&&(!member||member.seat!==r.hostSeat))return fail(409);
      if(!member&&(op==='create'||op==='join')){
        if(r.status!=='lobby'||r.members.length>=r.capacity)return fail(409);
        if(op==='join'){
          r.attempts=r.attempts.filter(t=>now-t<60000);
          if(r.attempts.length>=5)return fail(429);
          if(await pinHash(data.password,r.salt,this.env.PIN_PEPPER)!==r.pin){
            r.attempts.push(now);await this.ctx.storage.put('room',r);return fail(403);
          }
        }
        const seat=Array.from({length:r.capacity},(_,i)=>i).find(i=>!r.members.some(m=>m.seat===i));
        const nick=typeof data.name==='string'?data.name.normalize('NFC').trim().replace(/\s+/gu,' '):'';
        if(nick.length>24||/[\p{Cc}\p{Cf}\p{Cs}]/u.test(nick))return fail(400);
        member={id,seat,ready:false,name:nick&&nick!=='Pemain'?nick:'Pemain '+(seat+1)};
        r.members.push(member);r.revision++;
        await this.save(r);
      }
      if(!member){
        if(op==='actions'&&data.action==='leave'&&r.recent.includes(id+data.actionId))return json({ok:true});
        return fail(403);
      }
      const seat=member.seat;
      this.seen.set(seat,now);
      if(r.status==='playing'&&r.deadline<=now){roll(r,now);await this.save(r);}
      if(op==='social'){
        if(r.status!=='playing')return fail(409);
        const result=this.social(seat,data,after,now);
        if(data && result.ok && (data.kind==='signal'||(data.kind==='voice'&&(data.join||!data.enabled)))){
          for(const ws of this.ctx.getWebSockets()){
            try{ws.send(JSON.stringify({voiceUpdate:true}));}catch{}
          }
        }
        return result;
      }
      if(op==='actions'){
        if(!uuid(data.actionId))return fail(400);
        const key=id+data.actionId;
        if(!r.recent.includes(key)){
          if(data.revision!==r.revision&&data.action!=='leave')return fail(409);
          const host=seat===r.hostSeat;
          r.recent=[...r.recent.slice(-23),key];
          switch(data.action){
            case 'ready':
              if(r.status!=='lobby'||typeof data.ready!=='boolean')return fail(409);
              member.ready=data.ready;r.revision++;break;
            case 'start':
              if(!host||r.status!=='lobby'||r.members.length!==r.capacity||r.members.some(m=>!m.ready))return fail(409);
              r.game=initial(r.capacity);r.status='playing';r.deadline=now+30000;r.revision++;break;
            case 'roll':
              if(r.status!=='playing'||seat!==r.game.turn)return fail(409);
              roll(r,now);break;
            case 'rematch':
              if(!host||r.status!=='finished')return fail(409);
              r.status='lobby';r.game=null;r.members.forEach(m=>m.ready=false);
              this.resetSocial();r.revision++;break;
            case 'leave':
              r.members=r.members.filter(m=>m.id!==id);
              this.seen.delete(seat);
              if(host)r.hostSeat=r.members[0]?.seat??-1;
              if(host||r.status!=='lobby'||!r.members.length){
                r.status='closed';r.reason='Pemain keluar dari room.';r.deadline=null;
                r.expiresAt=Math.min(now+60000,r.expiresAt);this.resetSocial();
              }
              r.revision++;await this.save(r);return json({ok:true});
            default:return fail(400);
          }
          await this.save(r);
        }
      }
      return json(this.snapshot(r,seat,now));
    });
    if(response instanceof Response)return response;
    const rtc=response.voices.some(v=>v.seat===response.mine)?await this.ice():{iceServers:[]};
    return json({...response,rtc});
  }
  async save(r){
    await this.ctx.storage.put('room',r);
    await this.ctx.storage.setAlarm(r.deadline??r.expiresAt);
    this.publish(r);
  }
  async alarm(){
    const r=await this.ctx.storage.get('room'),now=Date.now();
    if(!r||r.expiresAt<=now){await this.clear();return;}
    if(r.status==='playing'&&now>=r.deadline)roll(r,now);
    await this.save(r);
  }
  resetSocial(){
    this.voices.clear();this.events=[];this.credentials=null;
  }
  async clear(){
    for(const ws of this.ctx.getWebSockets())ws.close(1000);
    this.resetSocial();this.seen.clear();
    await this.ctx.storage.deleteAlarm();await this.ctx.storage.deleteAll();
  }
  social(seat,d,after,now){
    for(const [k,v] of this.voices)if(now-v.at>16000)this.voices.delete(k);
    this.events=this.events.filter(e=>now-e.at<20000);
    if(!d){
      if(!Number.isSafeInteger(after)||after<0)return fail(400);
      return {mine:seat,serverTime:now,cursor:this.cursor,voices:[...this.voices.values()],
        events:this.events.filter(e=>e.id>after&&(e.kind==='emote'||e.to===seat))};
    }
    if(!uuid(d.eventId))return fail(400);
    if(this.events.some(e=>e.eventId===d.eventId&&e.seat===seat))return json({ok:true});
    const v=this.voices.get(seat);
    if(d.kind==='voice'){
      if(!uuid(d.session)||typeof d.enabled!=='boolean')return fail(400);
      if(d.enabled){
        if(d.join!==true&&v?.session!==d.session)return fail(409);
        this.voices.set(seat,{seat,session:d.session,muted:d.muted===true,at:now});
      }else if(v?.session===d.session)this.voices.delete(seat);
      return json({ok:true});
    }
    const e={seat,at:now,kind:d.kind,eventId:d.eventId};
    if(d.kind==='emote'&&emotes.has(d.emote)){
      if(this.events.some(x=>x.kind==='emote'&&x.seat===seat&&now-x.at<500))return fail(429);
      e.emote=d.emote;
    }else if(d.kind==='signal'){
      const desc=d.description;
      if(!v||v.session!==d.session||d.to===seat||!uuid(d.toSession)||this.voices.get(d.to)?.session!==d.toSession)return fail(403);
      if(!['offer','answer'].includes(desc?.type)||typeof desc.sdp!=='string'||desc.sdp.length>60000||
        !desc.sdp.startsWith('v=0')||!/^m=audio /m.test(desc.sdp)||/^m=(?!audio )/m.test(desc.sdp))return fail(400);
      Object.assign(e,{to:d.to,toSession:d.toSession,session:d.session,description:{sdp:desc.sdp,type:desc.type}});
    }else return fail(400);
    e.id=this.cursor=Math.max(now,this.cursor+1);
    this.events.push(e);
    if(e.kind==='emote'){
      for(const ws of this.ctx.getWebSockets()){
        try{ws.send(JSON.stringify({emote:e.emote,seat,id:e.id}));}catch{}
      }
    }
    while(this.events.length>48||this.events.reduce((n,x)=>n+(x.description?.sdp.length??0),0)>200000)this.events.shift();
    return json({ok:true});
  }
  async ice(){
    const fallback={iceServers:[{urls:['stun:stun.cloudflare.com:3478']}]};
    if(!this.env.TURN_KEY_ID||!this.env.TURN_API_TOKEN)return fallback;
    if(this.credentials?.until>Date.now())return this.credentials.rtc;
    try{
      const res=await fetch('https://rtc.live.cloudflare.com/v1/turn/keys/'+this.env.TURN_KEY_ID+'/credentials/generate-ice-servers',{
        method:'POST',headers:{Authorization:'Bearer '+this.env.TURN_API_TOKEN,'Content-Type':'application/json'},
        body:JSON.stringify({ttl:1800}),signal:AbortSignal.timeout(3500)
      });
      if(res.ok){
        const rtc=await res.json();
        if(Array.isArray(rtc.iceServers)){
          this.credentials={rtc,until:Date.now()+1500000};return rtc;
        }
      }
    }catch{}
    this.credentials={rtc:fallback,until:Date.now()+60000};
    return fallback;
  }
}
