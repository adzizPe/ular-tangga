"""Ekspor hasil tool/play_capture_test.dart dengan FFmpeg dan audio milik studio."""
from pathlib import Path
from subprocess import run

root = Path(__file__).resolve().parents[1]
capture = root / ".work/play"
out = root / "play-store"
(out / "ponsel").mkdir(exist_ok=True, parents=True)

def encode(*args):
    run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", *args], cwd=root, check=True)

for png in sorted(capture.glob("0?-*.png")):
    encode("-i", png, "-vf", "format=rgb24", "-frames:v", "1", out / "ponsel" / png.name)

# Urutan ketukan sesuai frame video dan TurnTimeline pada kecepatan normal.
events = []
for start, die in [(1000,6), (8000,2), (13000,4), (19000,3), (24000,4)]:
    events += [(start,"click.wav"), (start+900,"dice.mp3")]
    events.extend((start+2180+i*360, "efekpion.mp3") for i in range(die))
events += [(6067,"click.wav"), (7167,"click.wav"), (27340,"confetti-pop-sound.mp3")]

args = ["-i", capture / "game-hd.mp4", "-i", "assets/audio/bgm/bgmbaru.mp3"]
filters = ["[1:a]volume=0.29,atrim=end=31,afade=t=out:st=29.5:d=1.5[music]"]
labels = "[music]"
for index,(offset,name) in enumerate(events,2):
    args.extend(["-i","assets/audio/sfx/"+name])
    gain = 0.5 if name.startswith("click") else 0.85
    filters.append(f"[{index}:a]volume={gain},adelay={offset}:all=1[s{index}]")
    labels += f"[s{index}]"
filters.append(labels+f"amix=inputs={len(events)+1}:duration=first:normalize=0,alimiter=limit=0.92:latency=1[mix]")
encode(*args, "-filter_complex", ";".join(filters), "-map","0:v","-map","[mix]",
       "-map_metadata","-1","-map_chapters","-1","-c:v","copy","-c:a","aac","-ar","48000","-ac","2","-b:a","192k",
       "-movflags","+faststart",out/"ular-tangga.mp4")
