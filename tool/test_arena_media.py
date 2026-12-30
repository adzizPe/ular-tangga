"""Tes lokal 4 pemain. --relay udp atau --relay tcp menguji 2 sesi privat di VPS.
Semua sumber suara berupa nada sintetis, tanpa akses mikrofon fisik.
"""
import argparse
from pathlib import Path
import subprocess
from playwright.sync_api import sync_playwright

parser = argparse.ArgumentParser()
parser.add_argument('--media-only', action='store_true')
parser.add_argument('--relay', choices=('udp', 'tcp'))
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
server = None if args.relay else subprocess.Popen(
    ["node", "--input-type=module", "-e",
     """import {createArena} from './index.mjs';
const {http}=createArena(':memory:');
http.listen(0,'127.0.0.1',()=>console.log(http.address().port));"""],
    cwd=root/"server", stdout=subprocess.PIPE, text=True)
try:
    if server:
        port = int(server.stdout.readline().strip())
        origin = f'http://127.0.0.1:{port}'
    else:
        origin = "https://rimba.129-226-88-24.sslip.io"
    with sync_playwright() as p:
        browser=p.chromium.launch(headless=True,ignore_default_args=['--mute-audio'],args=['--autoplay-policy=no-user-gesture-required','--use-fake-device-for-media-stream'])
        page=browser.new_page()
        preview=root/'play-store/pratinjau-9.0.0.html'
        if preview.exists() and not (args.media_only or args.relay):
            page.goto(preview.as_uri())
            cards=page.locator('.card')
            assert cards.count()==17
            for i in range(cards.count()):
                cards.nth(i).click()
                page.wait_for_function("document.querySelector('dialog img').naturalWidth > 0")
                page.keyboard.press("Escape")
            print("Galeri lokal lulus. 17 gambar dapat dibuka.")
        page.goto(origin+'/api/games/snakes/health')
        received=page.evaluate(r"""async transport => {
          const size=transport?2:4;
          const audio=new AudioContext(), base='/api/games/snakes/';
          await audio.resume();
          const sleep=ms=>new Promise(r=>setTimeout(r,ms));
          const uuid=()=>crypto.randomUUID();
          const token=()=>uuid().replaceAll('-','')+uuid().replaceAll('-','');
          const people=Array.from({length:size},(_,seat)=>{
            const key=token(),auth=token().slice(0,48);
            const dest=audio.createMediaStreamDestination();
            const osc=audio.createOscillator();
            osc.frequency.value=440+110*seat;
            osc.connect(dest);osc.start();
            return {seat,osc,dest,session:uuid(),stream:dest.stream,peers:{},levels:{},
              async request(path,body){
                const reply=await fetch(base+path,{method:body?'POST':'GET',
                  headers:{Authorization:'Bearer '+auth,'X-Rimba-Account':key,'Content-Type':'application/json'},
                  body:JSON.stringify(body)});
                if(!reply.ok)throw new Error(path+' '+reply.status);
                return reply.json();
              }};
          });
          const pin=String(crypto.getRandomValues(new Uint16Array(1))[0]%10000).padStart(4,'0');
          const body=p=>({name:'Uji suara '+p.seat,password:pin,capacity:size});
          let room=await people[0].request('rooms',body(people[0]));
          const path='rooms/'+room.code;
          try {
          for(const p of people.slice(1))room=await p.request(path+'/join',body(p));
          for(const p of people)room=await p.request(path+'/actions',{action:'ready',actionId:uuid(),revision:room.revision,ready:true});
          room=await people[0].request(path+'/actions',{action:'start',actionId:uuid(),revision:room.revision});
          const social=(p,data)=>p.request(path+'/social',{eventId:uuid(),session:p.session,...data});
          for(const p of people)await social(p,{kind:'voice',join:true,enabled:true});
          for(const p of people){
            const data=await p.request(path+'/social?after=0');
            if(data.voices.length!==size)throw new Error('Peserta kurang');
            for(const q of people)if(q!==p){
              const iceServers=transport?data.rtc.iceServers.map(s=>({
                ...s,urls:[].concat(s.urls).filter(u=>u.startsWith('stun:')||u.endsWith('transport='+transport))
              })).filter(s=>s.urls.length):[];
              if(transport&&!iceServers.some(s=>s.credential))throw Error('TURN belum siap');
              const pc=p.peers[q.seat]=new RTCPeerConnection({
                iceServers,iceTransportPolicy:transport&&p.seat===0?'relay':'all'
              });
              pc.addTrack(p.stream.getAudioTracks()[0],p.stream);
              pc.ontrack=e=>{
                const el=document.createElement('audio');
                el.srcObject=e.streams[0];el.muted=true;el.autoplay=true;
                document.body.appendChild(el);el.play();
                const source=audio.createMediaStreamSource(e.streams[0]);
                const meter=audio.createAnalyser();
                meter.smoothingTimeConstant=0;
                const silence=audio.createGain();silence.gain.value=0;
                source.connect(meter);meter.connect(silence);silence.connect(audio.destination);
                p.sources??=[];p.sources.push(source);
                p.levels[q.seat]=meter;
              };
            }
          }
          async function signal(p,q,offer){
            const pc=p.peers[q.seat];
            await pc.setLocalDescription(offer?await pc.createOffer({offerToReceiveVideo:false,offerToReceiveAudio:true}):await pc.createAnswer());
            for(let i=0;i<240&&pc.iceGatheringState!=='complete';i++)await sleep(25);
            if(!/^m=audio /m.test(pc.localDescription.sdp)||/^m=(?!audio )/m.test(pc.localDescription.sdp))
              throw Error('Deskripsi harus khusus audio');
            await social(p,{kind:'signal',to:q.seat,toSession:q.session,description:pc.localDescription.toJSON()});
          }
          const pairs=people.flatMap(p=>people.filter(q=>q.seat>p.seat).map(q=>[p,q]));
          await Promise.all(pairs.map(([p,q])=>signal(p,q,true)));
          async function apply(p,type){
            const data=await p.request(path+'/social?after=0');
            await Promise.all(data.events.filter(e=>e.description.type===type).map(async e=>{
              if(e.toSession!==p.session)throw new Error('Sesi salah');
              await p.peers[e.seat].setRemoteDescription(e.description);
              if(type==='offer')await signal(p,people[e.seat],false);
            }));
          }
          await Promise.all(people.map(p=>apply(p,'offer')));
          await Promise.all(people.map(p=>apply(p,'answer')));
          const heard=p=>Object.entries(p.levels).filter(([seat,m])=>{
            const bins=new Float32Array(m.frequencyBinCount);
            m.getFloatFrequencyData(bins);
            const peak=Math.max(...bins);
            const hz=bins.indexOf(peak)*audio.sampleRate/m.fftSize;
            return peak>-45&&Math.abs(hz-(440+Number(seat)*110))<45;
          }).length;
          let count=[];
          for(let i=0;i<150;i++){
            await sleep(100);count=people.map(heard);
            if(count.every(n=>n===size-1))break;
          }
          if(transport) {
            const stats=await people[0].peers[1].getStats();
            const pair=[...stats.values()].find(s=>s.type==='candidate-pair'&&s.nominated&&s.state==='succeeded');
            if(!pair||stats.get(pair.localCandidateId)?.candidateType!=='relay')throw Error('Relai tidak terpakai');
          }
          if(!count.every(n=>n===size-1))throw Error('Kanal tidak lengkap '+count.join(','));
          people[0].stream.getAudioTracks()[0].enabled=false;
          await sleep(1200);
          if(heard(people[1])!==size-2)throw Error('Mute gagal '+people.map(heard).join(','));
          people[0].stream.getAudioTracks()[0].enabled=true;
          await sleep(1200);
          if(heard(people[1])!==size-1)throw Error('Unmute gagal');
          return count;
          } finally {
            for(const p of people)for(const pc of Object.values(p.peers))pc.close();
            await audio.close();
            await people[0].request(path+'/actions',{action:'leave',actionId:uuid(),revision:room.revision});
          }
        }""", args.relay)
        print("Media", args.relay or "lokal", "kanal masuk aktif per peserta", received, "mute dan unmute OK")
        assert received==([1,1] if args.relay else [3,3,3,3])
        browser.close()
finally:
    if server:
        server.terminate()
        server.wait(timeout=10)
