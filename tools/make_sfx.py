#!/usr/bin/env python3
# Procedural, fully-original SFX + ambient loops for UNFIRED (no external samples).
# Writes 44.1k mono WAVs; a shell wrapper transcodes to .ogg.
import numpy as np, os, wave, struct, sys

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "audio"

def wav(path, x):
    x = np.clip(x, -1, 1)
    x = (x * 32767).astype(np.int16)
    with wave.open(path, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(x.tobytes())

def env(n, a=0.005, d=0.12):
    e = np.ones(n)
    ai = int(a*SR); di = int(d*SR)
    if ai: e[:ai] = np.linspace(0,1,ai)
    if di: e[-di:] = np.linspace(1,0,di)
    return e

def tone(f, dur, kind="sine"):
    t = np.linspace(0, dur, int(dur*SR), False)
    if kind == "sine": return np.sin(2*np.pi*f*t)
    if kind == "saw": return 2*(t*f - np.floor(0.5+t*f))
    if kind == "sq": return np.sign(np.sin(2*np.pi*f*t))
    return np.sin(2*np.pi*f*t)

def noise(dur): return np.random.uniform(-1,1,int(dur*SR))

def hit():
    d=0.14; t=np.linspace(0,d,int(d*SR),False)
    body = np.sin(2*np.pi*np.linspace(220,90,len(t))*t)      # thud sweep
    crack = noise(d)*np.exp(-t*40)                            # clay crack
    return (0.6*body + 0.4*crack)*env(len(t),0.001,0.11)

def heavy():
    d=0.22; t=np.linspace(0,d,int(d*SR),False)
    body=np.sin(2*np.pi*np.linspace(160,60,len(t))*t)
    return (0.8*body+0.3*noise(d)*np.exp(-t*25))*env(len(t),0.001,0.2)

def dash():
    d=0.18; t=np.linspace(0,d,int(d*SR),False)
    sweep=noise(d)*np.exp(-t*12)
    whoosh=np.sin(2*np.pi*np.linspace(600,1400,len(t))*t)*0.3
    return (0.7*sweep+whoosh)*env(len(t),0.002,0.16)

def hurt():
    d=0.2; t=np.linspace(0,d,int(d*SR),False)
    return (np.sin(2*np.pi*np.linspace(300,120,len(t))*t)+0.3*noise(d)*np.exp(-t*20))*env(len(t),0.001,0.18)

def death():
    d=0.8; t=np.linspace(0,d,int(d*SR),False)
    low=np.sin(2*np.pi*np.linspace(140,40,len(t))*t)
    rumble=noise(d)*np.exp(-t*3)*0.4
    return (0.7*low+rumble)*env(len(t),0.01,0.6)

def cast():
    d=0.16; t=np.linspace(0,d,int(d*SR),False)
    return (np.sin(2*np.pi*np.linspace(900,500,len(t))*t)*0.6+0.2*noise(d)*np.exp(-t*30))*env(len(t),0.001,0.14)

def clear():
    d=0.6; t=np.linspace(0,d,int(d*SR),False)
    chord=sum(np.sin(2*np.pi*f*t) for f in [262,330,392])/3
    return chord*env(len(t),0.01,0.5)*0.7

def plea():
    d=0.7; t=np.linspace(0,d,int(d*SR),False)
    rise=np.sin(2*np.pi*np.linspace(200,800,len(t))*t)
    shimmer=sum(np.sin(2*np.pi*f*t) for f in [523,659,784])/3*0.5
    return (0.6*rise+shimmer)*env(len(t),0.02,0.5)

def ambient_loop(seconds, roots, bright=0.0):
    # slow evolving drone built from a minor-ish stack; loops seamlessly
    n=int(seconds*SR); t=np.linspace(0,seconds,n,False)
    x=np.zeros(n)
    for i,f in enumerate(roots):
        lfo=0.5+0.5*np.sin(2*np.pi*(0.03+0.01*i)*t)
        x+=np.sin(2*np.pi*f*t)*lfo/len(roots)
    x+= bright*noise(seconds)*0.02
    # gentle fade at the seams for a clean loop
    k=int(0.05*SR); x[:k]*=np.linspace(0,1,k); x[-k:]*=np.linspace(1,0,k)
    return x*0.5

os.makedirs(f"{OUT}/sfx", exist_ok=True)
os.makedirs(f"{OUT}/music", exist_ok=True)
for name, fn in [("hit",hit),("heavy",heavy),("dash",dash),("hurt",hurt),
                 ("death",death),("cast",cast),("clear",clear),("plea",plea)]:
    wav(f"{OUT}/sfx/{name}.wav", fn())
wav(f"{OUT}/music/hub.wav", ambient_loop(16, [98,146.8,196,246.9], 0.3))   # warm, settled
wav(f"{OUT}/music/run.wav", ambient_loop(16, [110,164.8,220,277.2], 0.6))  # tense
wav(f"{OUT}/music/boss.wav", ambient_loop(12, [73.4,110,146.8,174.6], 1.0))# heavy, dark
print("sfx+music WAVs written to", OUT)
