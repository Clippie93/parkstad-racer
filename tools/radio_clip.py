# Spraakstukje klaarmaken voor de portofoon: stilte eraf, radioband, licht overstuurd, zachte ruis.
# radio_clip.py <in.wav> <uit.wav>   (spreektoon en squelch komen uit het spel zelf)
import sys, wave, struct, math, random
src, dst = sys.argv[1], sys.argv[2]
w = wave.open(src); R = w.getframerate()
x = [v/32768 for v in struct.unpack("<%dh" % w.getnframes(), w.readframes(w.getnframes()))]
# stilte voor en na eraf (venster van 10 ms)
win = int(0.01*R)
def loud(i): return max(abs(v) for v in x[i:i+win]) > 0.02
a = 0
while a < len(x)-win and not loud(a): a += win
b = len(x)-win
while b > a and not loud(b): b -= win
x = x[max(0, a-win*3): min(len(x), b+win*6)]
peak = max(abs(v) for v in x) or 1; x = [v/peak for v in x]
def biquad(sig, b0,b1,b2,a1,a2):
    out=[];x1=x2=y1=y2=0.0
    for v in sig:
        y=b0*v+b1*x1+b2*x2-a1*y1-a2*y2; x2=x1;x1=v;y2=y1;y1=y; out.append(y)
    return out
def hp(sig,f,q=0.707):
    w0=2*math.pi*f/R; al=math.sin(w0)/(2*q); c=math.cos(w0); a0=1+al
    return biquad(sig,(1+c)/2/a0,-(1+c)/a0,(1+c)/2/a0,-2*c/a0,(1-al)/a0)
def lp(sig,f,q=0.707):
    w0=2*math.pi*f/R; al=math.sin(w0)/(2*q); c=math.cos(w0); a0=1+al
    return biquad(sig,(1-c)/2/a0,(1-c)/a0,(1-c)/2/a0,-2*c/a0,(1-al)/a0)
def peq(sig,f,g,q=1.0):
    A=10**(g/40); w0=2*math.pi*f/R; al=math.sin(w0)/(2*q); c=math.cos(w0); a0=1+al/A
    return biquad(sig,(1+al*A)/a0,-2*c/a0,(1-al*A)/a0,-2*c/a0,(1-al/A)/a0)
v = hp(hp(x,380),380); v = lp(lp(v,2900),2900); v = peq(v,1800,6)
v = [math.tanh(s*3.2)*0.55 for s in v]
random.seed(len(v)); h=0.0
out=[]
for s in v:
    h += (random.uniform(-1,1)-h)*0.5
    out.append(s + h*0.035)
out = hp(out,300)
o = wave.open(dst,"w"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(R)
o.writeframes(b"".join(struct.pack("<h", int(max(-1,min(1,s))*30000)) for s in out)); o.close()
