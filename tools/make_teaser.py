#!/usr/bin/env python3
"""Klipper en kort film (trailer, inlägg) ur en inspelning av ett demo, enligt en klipplista i JSON.

Inspelningen görs av spelet självt (Godots filminspelning, bild och ljud, jämn takt):
  godot4 --path . --write-movie full.avi --fixed-fps 30 -- --demo <demo.json> --tour --tour-once --no-hud --haunt-seed 7

Klipplistan:
  {"source": "full.avi", "out": "film.mp4", "size": [1024, 768], "fps": 30,
   "look": "eq=gamma=1.3",                     # valfritt: filter på alla bilder från spelet
   "font": "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "font_bold": "...-Bold.ttf",
   "segments": [
     {"card": ["Rad ett", "rad två"], "dur": 4, "audio_from": 14},          # textskylt på svart, ljud ur inspelningen
     {"from": 14, "to": 18.5, "text": ["Undertext"]},                          # normal fart
     {"from": 34, "to": 366, "speed": 40, "badge": "▶▶ 40×"},                  # snabbspolning
     {"from": 668, "to": 673, "card_over": ["Slutskylt"], "fade_out": 1.5},    # skylt över bilden
     {"from": 640, "to": 646, "look": "eq=gamma=1.7"}                          # egen ton för en del
   ]}
Snabbspolade delar får ljudet från delens början i normal fart (inget pipljud), lite sänkt.
"""
import json
import os
import subprocess
import sys
import tempfile


def esc(s):
    return s.replace("\\", "\\\\").replace(":", "\\:").replace("'", "\u2019").replace("%", "\\%")


def drawtext_lines(lines, font, size, y_center, box=False, color="white", t0=None, t1=None, fade=0.4):
    out = []
    n = len(lines)
    for i, ln in enumerate(lines):
        y = f"({y_center})+({i}-{(n - 1) / 2})*{size}*1.35-text_h/2"
        alpha = ""
        if t0 is not None and t1 is not None:
            alpha = (f":alpha='if(lt(t,{t0}),0,if(lt(t,{t0 + fade}),(t-{t0})/{fade},"
                     f"if(lt(t,{t1 - fade}),1,if(lt(t,{t1}),({t1}-t)/{fade},0))))'")
        b = ":box=1:boxcolor=black@0.45:boxborderw=14" if box else ""
        out.append(f"drawtext=fontfile={font}:text='{esc(ln)}':fontsize={size}:fontcolor={color}"
                   f":x=(w-text_w)/2:y={y}{b}{alpha}:shadowcolor=black@0.8:shadowx=2:shadowy=2")
    return out


def run(cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if r.returncode != 0:
        sys.stderr.write(r.stderr[-3000:])
        raise SystemExit("ffmpeg misslyckades")


def main():
    spec = json.load(open(sys.argv[1]))
    base = os.path.dirname(os.path.abspath(sys.argv[1]))
    src = os.path.join(base, spec["source"])
    out = os.path.join(base, spec["out"]) if not os.path.isabs(spec["out"]) else spec["out"]
    w, h = spec.get("size", [1024, 768])
    fps = spec.get("fps", 30)
    look = spec.get("look", "")
    font = spec.get("font", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
    bold = spec.get("font_bold", font)
    tmp = tempfile.mkdtemp(prefix="teaser_")
    parts = []
    for i, sg in enumerate(spec["segments"]):
        part = os.path.join(tmp, f"p{i:02d}.mp4")
        vf = []
        af = []
        if "card" in sg:
            dur = float(sg["dur"])
            a0 = float(sg.get("audio_from", 0))
            vf = drawtext_lines(sg["card"], bold, sg.get("size", 46), "h/2", t0=0.15, t1=dur - 0.1, fade=0.5)
            cmd = ["ffmpeg", "-y", "-f", "lavfi", "-i", f"color=c=black:s={w}x{h}:r={fps}:d={dur}",
                   "-ss", str(a0), "-t", str(dur), "-i", src,
                   "-filter_complex",
                   f"[0:v]{','.join(vf)},format=yuv420p[v];"
                   f"[1:a]volume={sg.get('volume', 0.7)},afade=t=in:d=0.6,afade=t=out:st={dur - 0.6}:d=0.6,"
                   f"aresample=48000,aformat=channel_layouts=stereo[a]",
                   "-map", "[v]", "-map", "[a]", "-t", str(dur)]
        else:
            t0 = float(sg["from"])
            t1 = float(sg["to"])
            speed = float(sg.get("speed", 1.0))
            dur = (t1 - t0) / speed
            chain = []
            if speed > 1.0:
                # snabbspolning: blanda några rutor (rörelseoskärpa), sedan jämn takt
                chain.append(f"tmix=frames={min(6, int(speed // 4) + 2)}")
                chain.append(f"setpts=(PTS-STARTPTS)/{speed}")
                chain.append(f"fps={fps}")
            else:
                chain.append("setpts=PTS-STARTPTS")
            if sg.get("look", look):
                chain.append(sg.get("look", look)) # egen ton per del (t.ex. ljusare i mörka partier)
            chain.append(f"scale={w}:{h}")
            if sg.get("badge"):
                chain.append(f"drawtext=fontfile={bold}:text='{esc(sg['badge'])}':fontsize=30:fontcolor=white@0.9"
                             f":x=w-text_w-28:y=24:shadowcolor=black:shadowx=2:shadowy=2")
            if sg.get("text"):
                chain += drawtext_lines(sg["text"], font, sg.get("size", 34), "h-110", box=True,
                                        t0=sg.get("text_at", 0.2), t1=min(dur, sg.get("text_until", dur)) - 0.05)
            if sg.get("card_over"):
                chain.append(f"drawbox=x=0:y=0:w=iw:h=ih:color=black@{sg.get('dim', 0.45)}:t=fill")
                chain += drawtext_lines(sg["card_over"], bold, sg.get("size", 44), "h/2",
                                        t0=sg.get("text_at", 0.3), t1=dur + 5, fade=0.6)
            fi = float(sg.get("fade_in", 0.0))
            fo = float(sg.get("fade_out", 0.0))
            if fi > 0:
                chain.append(f"fade=t=in:st=0:d={fi}")
            if fo > 0:
                chain.append(f"fade=t=out:st={dur - fo}:d={fo}")
            chain.append("format=yuv420p")
            vol = float(sg.get("volume", 1.0 if speed <= 1.0 else 0.55))
            af = [f"volume={vol}", "afade=t=in:d=0.12", f"afade=t=out:st={max(0.0, dur - 0.15)}:d=0.15"]
            if fo > 0:
                af[-1] = f"afade=t=out:st={dur - fo}:d={fo}"
            af += ["aresample=48000", "aformat=channel_layouts=stereo"]
            # ljudet: i normal fart från delens början (även när bilden snabbspolas)
            cmd = ["ffmpeg", "-y", "-ss", str(t0), "-t", str(t1 - t0), "-i", src,
                   "-ss", str(t0), "-t", str(dur), "-i", src,
                   "-filter_complex", f"[0:v]{','.join(chain)}[v];[1:a]{','.join(af)}[a]",
                   "-map", "[v]", "-map", "[a]", "-t", str(dur)]
        cmd += ["-c:v", "libx264", "-preset", "medium", "-crf", "18", "-r", str(fps),
                "-c:a", "aac", "-b:a", "192k", "-ar", "48000", part]
        run(cmd)
        parts.append(part)
        print(f"del {i + 1}/{len(spec['segments'])}: {dur:.1f} s")
    lst = os.path.join(tmp, "list.txt")
    with open(lst, "w") as f:
        for p in parts:
            f.write(f"file '{p}'\n")
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-preset", "slow", "-crf", "19",
         "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out])
    print("klar:", out)


if __name__ == "__main__":
    main()
