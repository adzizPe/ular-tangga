"""Tes WebRTC lokal empat peserta dengan nada sintetis, tanpa akses mikrofon fisik."""
from pathlib import Path
import subprocess
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[1]
server = subprocess.Popen(
    ["node", "--input-type=module", "-e",
     """import {createArena} from './index.mjs';
const {http}=createArena(':memory:');
http.listen(0,'127.0.0.1',()=>console.log(http.address().port));"""],
    cwd=root/"server", stdout=subprocess.PIPE, text=True)
try:
    port = int(server.stdout.readline().strip())
    with sync_playwright() as p:
        browser=p.chromium.launch(headless=True,ignore_default_args=['--mute-audio'],args=['--autoplay-policy=no-user-gesture-required','--use-fake-device-for-media-stream'])
        page=browser.new_page()
        preview=root/'play-store/pratinjau-9.0.0.html'
        import sys
        if preview.exists() and '--media-only' not in sys.argv:
            page.goto(preview.as_uri())
            cards=page.locator('.card')
            assert cards.count()==17
            for i in range(cards.count()):
                cards.nth(i).click()
                page.wait_for_function("document.querySelector('dialog img').naturalWidth > 0")
                page.keyboard.press("Escape")
            print("Galeri lokal lulus. 17 gambar dapat dibuka.")
        page.goto(f'http://127.0.0.1:{port}/api/games/snakes/health')
        page.on("console",lambda msg:print(msg.text[:400]))
        received=page.evaluate(r"""async () => {
          const audio=new AudioContext(), base='/api/games/snakes/';
          await audio.resume();
          const sleep=ms=>new Promise(r=>setTimeout(r,ms));
          const uuid=()=>crypto.randomUUID();
          const token=()=>uuid().replaceAll('-','')+uuid().replaceAll('-','');
          const people=Array.from({length:4},(_,seat)=>{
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
          const body=p=>({name:'Lokal '+p.seat,password:'0097',capacity:4});
          let room=await people[0].request('rooms',body(people[0]));
          const path='rooms/'+room.code;
          for(const p of people.slice(1))room=await p.request(path+'/join',body(p));
          for(const p of people)room=await p.request(path+'/actions',{action:'ready',actionId:uuid(),revision:room.revision,ready:true});
          room=await people[0].request(path+'/actions',{action:'start',actionId:uuid(),revision:room.revision});
          const social=(p,data)=>p.request(path+'/social',{eventId:uuid(),session:p.session,...data});
          for(const p of people)await social(p,{kind:'voice',join:true,enabled:true});
          for(const p of people){
            const data=await p.request(path+'/social?after=0');
            if(data.voices.length!==4)throw new Error('Peserta kurang');
            for(const q of people)if(q!==p){
              const pc=p.peers[q.seat]=new RTCPeerConnection({iceServers:[]});
              pc.addTrack(p.stream.getAudioTracks()[0],p.stream);
              pc.ontrack=e=>{
                const el=document.createElement('audio');
                el.srcObject=e.streams[0];el.muted=true;el.autoplay=true;
                document.body.appendChild(el);el.play();
                const source=audio.createMediaStreamSource(e.streams[0]);
                const meter=audio.createAnalyser();
                const silence=audio.createGain();silence.gain.value=0;
                source.connect(meter);meter.connect(silence);silence.connect(audio.destination);
                p.sources??=[];p.sources.push(source);
                p.levels[q.seat]=meter;
              };
            }
          }
          async function signal(p,q,offer){
            const pc=p.peers[q.seat];
            await pc.setLocalDescription(offer?await pc.createOffer():await pc.createAnswer());
            for(let i=0;i<80&&pc.iceGatheringState!=='complete';i++)await sleep(25);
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
            if(count.every(n=>n===3))break;
          }
          console.log(audio.state,people.map(p=>Object.keys(p.levels).length).join(','));
          const peer=people[0].peers[1];
          console.log(peer.iceConnectionState,peer.connectionState,peer.signalingState);
          for(const p of people)for(const pc of Object.values(p.peers))pc.close();
          await audio.close();
          return count;
        }""")
        print("Kanal masuk aktif per peserta",received)
        assert received==[3,3,3,3]
        browser.close()
finally:
    server.terminate()
    server.wait(timeout=10)
