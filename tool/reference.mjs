// Hanya untuk pengujian desktop. Tidak dibundel oleh Flutter.
import {pathToFileURL} from 'node:url';
import {createRequire} from 'node:module';
import {createInterface} from 'node:readline';
import {join} from 'node:path';
const [site,backend] = process.argv.slice(2);
const moduleAt=(root,p)=>import(pathToFileURL(join(root,p)).href);
const web=await moduleAt(site,'games-src/snakes-rules.js');
const server=await moduleAt(backend,'server/snakes-rules.mjs');
const {createSnakesRooms}=await moduleAt(backend,'server/snakes-rooms.mjs');
const {createSnakesSocial}=await moduleAt(backend,'server/snakes-social.mjs');
const require=createRequire(join(backend,'server/snakes-rooms.mjs'));
const Database=require('better-sqlite3');
const db=new Database(':memory:');
let time=1700000000000;
const dice=[6,2,4,6];
const options={clock:()=>time,die:()=>dice.shift()??1};
const rooms=createSnakesRooms(db,options),social=createSnakesSocial(db,options);
function parity(){
  const out=[];
  for(const n of [2,3,4])for(let turn=0;turn<n;turn++)for(let from=0;from<100;from++)for(let die=1;die<=6;die++){
    const s={...web.newMatch(n),turn};s.positions[turn]=from;
    const w=web.roll(s,die),b=server.roll(s,die);
    if(JSON.stringify(w)!==JSON.stringify(b))throw Error('Aturan website dan server berbeda');
    out.push([w,web.walkPath(from,die)]);
  }
  return {out};
}
function route({path,token,body}){
  const [,code,op]=path.split('/');
  if(path==='compare')return parity();
  if(path==='advance'){time+=61000;return {};}
  if(path==='finish'){
    const row=db.prepare('SELECT code,state FROM casual_snakes_rooms LIMIT 1').get();
    const state=JSON.parse(row.state);
    state.game.positions[0]=94;
    db.prepare('UPDATE casual_snakes_rooms SET state=? WHERE code=?').run(JSON.stringify(state),row.code);
    return {};
  }
  if(path==='rooms')return rooms.create(body);
  if(path==='match')return rooms.match(body);
  if(op==='join')return rooms.join(code,body);
  if(op==='actions')return rooms.act(code,token,body);
  if(op?.startsWith('social'))return body?social.send(code,token,body):social.read(code,token,Number(op.split('=')[1]));
  return rooms.read(code,token);
}
for await(const line of createInterface({input:process.stdin})){
  try{console.log(JSON.stringify(route(JSON.parse(line))));}
  catch(e){console.log(JSON.stringify({statusCode:e.status??500}));}
}
db.close();
