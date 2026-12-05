#!/usr/bin/env python3
# Procedural, fully-original SFX for UNFIRED (no external samples). Own work.
# Round 3 (spec A2b): fixed seed (same file every run), 4 more voices (special, pickup, explode, shatter), every
# effect peak-normalised so the DECODED .ogg peaks at -1.0 dBFS or lower, written straight to .ogg with ffmpeg.
# usage: python3 tools/make_sfx.py [OUT_DIR=audio] [--ambient] [--only=tell,ehurt]   (--ambient also writes the old 16 s drone
# placeholders as music/*.wav; the shipped music is audio/music/*.ogg, never touched by this script)
import numpy as np, os, wave, struct, sys, subprocess, tempfile

SR = 44100
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
OUT = ARGS[0] if ARGS else "audio"
AMBIENT = "--ambient" in sys.argv
PEAK_DB = -1.0
np.random.seed(20261205)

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

# Round 4 (SOUND 3 package item 2): a 50 ms transient (band noise 2-4 kHz, 20 ms decay) on hit/heavy/hurt/explode so contact
# "clicks" through the music bass. Own RNG: the shared np.random sequence (and so the other voices) is unchanged.
_rt = np.random.default_rng(20261207)
TR_GAIN = 10**(-8/20)          # -8 dB under the body
# tuned so each lands >= 10 % of its energy at 1-4 kHz (a 15 ms layer at -8 dB only reached 1-3 %)
HIT_TR, HEAVY_TR, HURT_TR, EXPLODE_TR = 2.0, 2.7, 2.6, 1.8
def transient(n, gain=TR_GAIN, dur=0.05, tau=0.02):
    m=min(n,int(dur*SR)); x=np.zeros(n)
    X=np.fft.rfft(_rt.uniform(-1,1,m)); f=np.fft.rfftfreq(m,1/SR); X[(f<2000)|(f>4000)]=0
    y=np.fft.irfft(X,m); y/=np.max(np.abs(y))+1e-9
    x[:m]=y*np.exp(-np.arange(m)/SR/tau)*gain
    return x

def hit():
    d=0.14; t=np.linspace(0,d,int(d*SR),False)
    body = np.sin(2*np.pi*np.linspace(220,90,len(t))*t)      # thud sweep
    crack = noise(d)*np.exp(-t*40)                            # clay crack
    x=(0.6*body + 0.4*crack)*env(len(t),0.001,0.11)
    return x + transient(len(t), HIT_TR)

def heavy():
    # Round 5 (SOUND 4 item 3, spec A2.3): heavy must not sound like hit (spectral corr was 0.91). A 70 Hz clay body with a
    # 0.30 s tail, a dull 300-900 Hz knock, and TWO transients: the second 40 ms after the first, 2 dB lower (a double
    # "crack-thud"), in a lower band (1-2.5 kHz) than hit's 2-4 kHz click. Own RNG (_r5); the old body still draws its
    # noise(0.22) from the shared sequence so every later voice stays byte-identical.
    noise(0.22)
    return _heavy5()

def dash():
    d=0.18; t=np.linspace(0,d,int(d*SR),False)
    sweep=noise(d)*np.exp(-t*12)
    whoosh=np.sin(2*np.pi*np.linspace(600,1400,len(t))*t)*0.3
    return (0.7*sweep+whoosh)*env(len(t),0.002,0.16)

def hurt():
    # round 4: downward bend 500 -> 250 Hz (was 300 -> 120) so it stops sounding like "hit", + transient
    d=0.2; n=int(d*SR); t=np.linspace(0,d,n,False)
    ph=2*np.pi*np.cumsum(np.linspace(500,250,n))/SR
    x=(np.sin(ph)+0.3*noise(d)*np.exp(-t*20))*env(n,0.001,0.18)
    return x + transient(n, HURT_TR)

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

def special():
    # 0.35 s rising whoosh: band-limited noise sweeping 400 -> 2,500 Hz over a low thump
    d=0.35; n=int(d*SR); t=np.linspace(0,d,n,False)
    x=noise(d)
    f=np.linspace(400,2500,n)
    # one-pole low-pass with a moving cutoff, then remove the lows: a simple swept band
    y=np.zeros(n); a=np.exp(-2*np.pi*f/SR); acc=0.0
    for i in range(n):
        acc=(1-a[i])*x[i]+a[i]*acc; y[i]=acc
    y=y-np.convolve(y,np.ones(40)/40,mode="same")
    y=y/ (np.max(np.abs(y))+1e-9)
    thump=np.sin(2*np.pi*np.linspace(110,55,n)*t)*np.exp(-t*14)
    swell=np.minimum(1.0,t/0.25)
    return (0.75*y*swell+0.6*thump)*env(n,0.004,0.08)

def pickup():
    # 0.25 s bright two-note chime: 880 Hz then 1,320 Hz, fast decay
    d=0.25; n=int(d*SR); t=np.linspace(0,d,n,False)
    a=np.sin(2*np.pi*880*t)*np.exp(-t*18)
    t2=np.clip(t-0.07,0,None)
    b=np.sin(2*np.pi*1320*t2)*np.exp(-t2*16)*(t>=0.07)
    shine=0.15*np.sin(2*np.pi*2640*t2)*np.exp(-t2*30)*(t>=0.07)
    return (0.55*a+0.6*b+shine)*env(n,0.002,0.05)

def explode():
    # 0.45 s clay burst: low noise + a 70 Hz sine dropping
    d=0.45; n=int(d*SR); t=np.linspace(0,d,n,False)
    x=noise(d); y=np.zeros(n); acc=0.0; a=np.exp(-2*np.pi*600/SR)
    for i in range(n):
        acc=(1-a)*x[i]+a*acc; y[i]=acc
    y=y/(np.max(np.abs(y))+1e-9)
    boom=np.sin(2*np.pi*np.linspace(70,35,n)*t)
    crack=noise(d)*np.exp(-t*45)
    x=(0.7*y*np.exp(-t*6)+0.7*boom*np.exp(-t*5)+0.3*crack)*env(n,0.001,0.25)
    return x + transient(n, EXPLODE_TR)

def shatter():
    # 0.30 s ceramic crack: 5 band-passed noise ticks (2-6 kHz) over a 180 Hz body
    d=0.30; n=int(d*SR); t=np.linspace(0,d,n,False)
    out=0.9*np.sin(2*np.pi*180*t)*np.exp(-t*7)+0.25*np.sin(2*np.pi*361*t)*np.exp(-t*10)
    for k,(t0,fc) in enumerate([(0.0,2600),(0.03,4200),(0.065,3300),(0.10,5600),(0.15,2900)]):
        m=int(0.06*SR); s0=int(t0*SR)
        tick=np.random.uniform(-1,1,m)
        tt=np.arange(m)/SR
        tick=tick*np.sin(2*np.pi*fc*tt)*np.exp(-tt*55)
        e=min(n,s0+m)-s0
        out[s0:s0+e]+= (1.0-0.1*k)*tick[:e]
    return out*env(n,0.001,0.08)

# ---- Round 4 (SOUND 3 package item 1, spec 4 A3.3): boss / enemy / whiff voices. Own RNG so the 12 older files
# stay byte-identical; each has >= 15 % of its energy at 1-4 kHz so it cuts through the run/boss bass.
_r4 = np.random.default_rng(20261206)
def _n4(n): return _r4.uniform(-1,1,n)
def _bp(x, lo, hi):
    """band-pass by FFT mask (offline, exact)"""
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR); X[(f<lo)|(f>hi)]=0; return np.fft.irfft(X,len(x))

def tell():
    # 0.40 s wind-up cue: rising tone 600 -> 1,400 Hz + soft noise, swells in
    d=0.40; n=int(d*SR); t=np.arange(n)/SR
    f=np.linspace(600,1400,n); ph=2*np.pi*np.cumsum(f)/SR
    tonal=np.sin(ph)+0.35*np.sin(2*ph)
    air=_bp(_n4(n),1000,4000); air/=np.max(np.abs(air))+1e-9
    swell=np.minimum(1.0,0.25+t/0.30)
    return (0.75*tonal+0.25*air)*swell*env(n,0.01,0.08)

def ehurt():
    # 0.08 s dry clay "tock": band noise 1.5-4 kHz + 220 Hz body, 30 ms decay
    d=0.08; n=int(d*SR); t=np.arange(n)/SR
    click=_bp(_n4(n),1500,4000); click/=np.max(np.abs(click))+1e-9
    body=np.sin(2*np.pi*220*t)
    dec=np.exp(-t/0.030)
    return (0.8*click+0.55*body)*dec*env(n,0.0005,0.02)

def whiff():
    # 0.12 s airy swish: band noise 2-6 kHz with a fast swell and fall (-6 dB vs hit: set in the call / mix)
    d=0.12; n=int(d*SR); t=np.arange(n)/SR
    x=_bp(_n4(n),2000,6000); x/=np.max(np.abs(x))+1e-9
    shape=np.sin(np.pi*np.clip(t/d,0,1))**1.5
    return x*shape*0.5

def bossphase():
    # 1.2 s low bell (110 Hz + 2.76x partial + 5.40x) with a ceramic crack on top
    d=1.2; n=int(d*SR); t=np.arange(n)/SR
    bell=(np.sin(2*np.pi*110*t)*np.exp(-t*2.2)+0.6*np.sin(2*np.pi*110*2.76*t)*np.exp(-t*3.0)
          +0.45*np.sin(2*np.pi*110*5.40*t)*np.exp(-t*4.0)+0.35*np.sin(2*np.pi*110*8.93*t)*np.exp(-t*6.0))
    crack=np.zeros(n)   # 8 ceramic ticks over the first 0.32 s (>= 15 % of the energy at 1-4 kHz)
    for k,fc in enumerate([2400,3600,2900,3900,2600,3300,2200,3000]):
        m=int(0.07*SR); s0=int(k*0.32/7*SR); tt=np.arange(m)/SR
        tick=_bp(_n4(m),fc*0.7,min(fc*1.3,4000))*np.exp(-tt*30); tick/=np.max(np.abs(tick))+1e-9
        e=min(n,s0+m)-s0; crack[s0:s0+e]+=(1.0-0.06*k)*tick[:e]
    return (0.55*bell+0.9*crack)*env(n,0.001,0.4)

def ui():
    # 0.05 s menu click at 1.8 kHz (-8 dB is applied in the call)
    d=0.05; n=int(d*SR); t=np.arange(n)/SR
    return (np.sin(2*np.pi*1800*t)+0.3*_bp(_n4(n),1500,4000))*np.exp(-t/0.012)*env(n,0.0005,0.01)

# ---- Round 5 (SOUND 4 items 2+3, spec A2.2/A2.3): heavy v2 + footsteps. Own RNG: older files stay byte-identical.
_r5 = np.random.default_rng(20261208)
def _n5(n): return _r5.uniform(-1,1,n)
def _heavy5():
    d=0.36; n=int(d*SR); t=np.arange(n)/SR
    ph=2*np.pi*np.cumsum(np.linspace(78,62,n))/SR
    body=np.sin(ph)*np.minimum(1.0,t/0.004)*np.exp(-t/0.16)            # 70 Hz body, 0.30 s tail (-16 dB at 0.30 s)
    sub=0.35*np.sin(0.5*ph)*np.exp(-t/0.14)
    knock=_bp(_n5(n),300,900); knock/=np.max(np.abs(knock))+1e-9
    knock*=np.exp(-t/0.035)
    def tr(t0, g):
        m=int(0.05*SR); s0=int(t0*SR); y=np.zeros(n)
        z=_bp(_n5(m),1000,2500); z/=np.max(np.abs(z))+1e-9
        y[s0:s0+m]=z*np.exp(-np.arange(m)/SR/0.016)*g
        return y
    x=1.0*body+sub+0.45*knock+tr(0.0,0.40)+tr(0.040,0.40*10**(-2/20))
    return x*env(n,0.001,0.06)

def _step(seed_shift):
    # 0.07 s dry clay scuff: band noise 300 Hz-3 kHz, 8 ms attack, 50 ms decay; step2 is a little darker
    d=0.07; n=int(d*SR); t=np.arange(n)/SR
    x=_bp(_n5(n),300,3000 if seed_shift==0 else 2400); x/=np.max(np.abs(x))+1e-9
    grit=_bp(_n5(n),1200,4000); grit/=np.max(np.abs(grit))+1e-9
    e=np.minimum(1.0,t/0.008)*np.exp(-np.maximum(0.0,t-0.008)/0.018)
    return (0.85*x+0.35*grit)*e*env(n,0.0005,0.012)
def step1(): return _step(0)
def step2(): return _step(1)

def norm(x, peak_db=PEAK_DB):
    return x/(np.max(np.abs(x))+1e-9)*(10**(peak_db/20))

def to_ogg(path, x):
    """write x as mono OGG Vorbis; Vorbis overshoots a little, so lower the gain until the decoded peak <= PEAK_DB"""
    g=1.0
    for attempt in range(8):
        with tempfile.TemporaryDirectory() as td:
            w=os.path.join(td,"x.wav"); wav(w, norm(x)*g)
            subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-c:a","libvorbis","-q:a","6",path],check=True)
            dec=subprocess.run(["ffmpeg","-v","error","-i",path,"-f","f32le","-ac","1","-"],check=True,capture_output=True).stdout
        y=np.frombuffer(dec,dtype=np.float32)
        pk=20*np.log10(np.max(np.abs(y))+1e-12)
        if pk <= PEAK_DB - 0.01: return pk, 20*np.log10(np.sqrt(np.mean(y**2))+1e-12)
        g*=10**((PEAK_DB-pk-0.1)/20)
    raise SystemExit("could not bring %s under %.1f dBFS" % (path, PEAK_DB))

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
# --only a,b writes just those voices (the others keep their files byte-identical). Every voice is still
# synthesised in the same order, so the shared RNG sequence (and every file) is the same either way.
ONLY = set(next((a.split("=",1)[1] for a in sys.argv[1:] if a.startswith("--only=")), "").split(",")) - {""}
for name, fn in [("hit",hit),("heavy",heavy),("dash",dash),("hurt",hurt),
                 ("death",death),("cast",cast),("clear",clear),("plea",plea),
                 ("special",special),("pickup",pickup),("explode",explode),("shatter",shatter),
                 ("tell",tell),("ehurt",ehurt),("whiff",whiff),("bossphase",bossphase),("ui",ui),
                 ("step1",step1),("step2",step2)]:
    x = fn()
    if ONLY and name not in ONLY: continue
    pk, rms = to_ogg(f"{OUT}/sfx/{name}.ogg", x)
    print(f"{name:8s} peak {pk:6.2f} dBFS  rms {rms:6.1f} dB")
if AMBIENT:
    os.makedirs(f"{OUT}/music", exist_ok=True)
    wav(f"{OUT}/music/hub.wav", ambient_loop(16, [98,146.8,196,246.9], 0.3))   # warm, settled
    wav(f"{OUT}/music/run.wav", ambient_loop(16, [110,164.8,220,277.2], 0.6))  # tense
    wav(f"{OUT}/music/boss.wav", ambient_loop(12, [73.4,110,146.8,174.6], 1.0))# heavy, dark
print("sfx written to", OUT)
