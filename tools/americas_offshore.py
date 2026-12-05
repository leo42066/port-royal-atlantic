"""Apply the offshore terrain detail after generating navigation art and before routing."""
from americas import *
from scipy import signal
import wave
px,pz=-11400,27000
i,j=int((px-ox)//6144),int((pz-oz)//6144)
file=f'h_{i}_{j}.bin'
coarse=np.load(work/'coarse.npy')
X=ox+i*6144+np.arange(513)[None,:]*12.-px
Y=oz+j*6144+np.arange(513)[:,None]*12.-pz
r=((X+Y*.31)/206)**2+(Y/143)**2
h=79*(1-r**.77)+3*np.sin(X*.048+Y*.04)+4*np.cos(Y*.069-X*.025)-34*np.exp(-((X-142)**2+(Y+56)**2)/2300)
with zipfile.ZipFile(out/'coasts.zip') as src,zipfile.ZipFile(out/'new.zip','w') as dst:
 b=np.frombuffer(zlib.decompress(src.read(file)),'<f2').reshape(513,513) if file in src.namelist() else np.full((513,513),-30.)
 b=np.maximum(b,h)
 for key in src.namelist():
  if key!=file:dst.writestr(key,src.read(key))
 dst.writestr(file,zlib.compress(b.astype('<f2').tobytes(),3))
(out/'new.zip').replace(out/'coasts.zip')
patch=coarse[j*128:j*128+129,i*128:i*128+129]
patch[:]=np.maximum(patch,h[::4,::4])
np.save(work/'coarse.npy',coarse)
(out/'horizon.bin').write_bytes(zlib.compress(coarse.astype('<f2').tobytes(),5))
peaks=json.load(open(out/'peaks.json'))
for u in range((px-280)//384,(px+280)//384+1):
 for v in range((pz-230)//384,(pz+230)//384+1):peaks[f'{u},{v}']=90
(out/'peaks.json').write_text(json.dumps(peaks,separators=(',',':')))
# Original animal voice. Layer irregular glottal pulses, throat resonances,
# turbulent breath and a decaying series of short forest reflections.
sr=22050;t=np.arange(sr*7)/sr;rng=np.random.default_rng(844)
rough=signal.sosfilt(signal.butter(2,24,fs=sr,output='sos'),rng.normal(size=len(t)))
pitch=37+36*np.exp(-((t-1.45)/.85)**2)+3*np.sin(t*14)+rough*68
phase=np.cumsum(pitch)/sr*2*np.pi
voice=np.exp(4*np.sin(phase)-4)+.34*np.exp(4*np.sin(phase*.529+.3)-4)
voice+=rng.normal(size=len(t))*(.20+.12*np.sin(phase))
s=np.zeros(len(t))
for form,width,amp in [(126,1.9,.75),(330,2.9,1.25),(570,3.1,.83),(880,3.3,.24)]:
 a,b=signal.iirpeak(form,width,fs=sr);s+=amp*signal.lfilter(a,b,voice)
env=np.interp(t,[0,.28,.61,.85,1.12,1.64,2.3,3.7,4.35,4.6,5.5,7],[0,.18,.1,.23,.92,1,.8,.36,.08,.19,0,0])
s*=env
outvoice=s.copy()
for dt,k in [(.088,.11),(.21,.17),(.34,.11),(.51,.08),(.78,.045),(1.1,.02)]:
 n=round(dt*sr);outvoice[n:]+=s[:-n]*k
with wave.open(str(out/'call.dat'),'wb') as f:
 f.setparams((1,2,sr,0,'NONE',''));f.writeframes((28000*outvoice/np.max(abs(outvoice))).astype('<i2').tobytes())
