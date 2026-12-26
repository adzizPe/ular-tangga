const jumps = {4:25,13:46,33:49,50:69,74:92,27:5,43:18,65:52,87:57,99:81,79:39};
export const initial = count => ({
  version:1, positions:Array(count).fill(0), turn:0, winner:null, rolls:0, last:null
});
function fairDie() {
  const buf = new Uint8Array(1);
  do { crypto.getRandomValues(buf); } while (buf[0]>=252);
  return buf[0]%6+1;
}
export function roll(room,now,die=fairDie()) {
  const game = room.game;
  const player=game.turn, from=game.positions[player];
  const landing=100-Math.abs(100-from-die);
  const to=jumps[landing]??landing;
  const kind=to>landing?'ladder':to<landing?'snake':from+die>100?'bounce':'move';
  game.last={player,from,die,landing,to,kind};
  game.positions[player]=to;
  game.rolls++;
  if(to===100){
    game.winner=player;
    room.status='finished';
    room.deadline=null;
  }else{
    if(die!==6)game.turn=(player+1)%room.capacity;
    room.deadline=now+30000+1900+360*die+(to!==landing?640:0);
  }
  room.revision++;
}
