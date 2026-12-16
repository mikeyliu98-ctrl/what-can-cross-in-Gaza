"""Generate original mono Foley for the city. Run with NumPy and SciPy,
then import the bank with Godot as described in data/STREET_AUDIO.md."""
import sys
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write

rate = 22050
rng = np.random.default_rng(5157)
output = Path(sys.argv[1])
output.mkdir(parents=True, exist_ok=True)
tau = 2*np.pi


def time(seconds):
    return np.arange(round(seconds*rate))/rate


def noise(t, centre, width):
    # Circular filtering keeps the boundary continuous on all the loop beds.
    f = np.fft.rfftfreq(len(t), 1/rate)
    x = rng.normal(size=len(t))
    x = np.fft.irfft(np.fft.rfft(x)*np.exp(-.5*((f-centre)/width)**2), n=len(t))
    return (x-x.mean())/x.std()


def save(name, y, loop=False):
    if not loop:
        for x in (y, y[::-1]):
            x[:120] *= np.linspace(0, 1, 120)
    y -= y.mean()
    amp = min(.18/y.std(), .86/max(abs(y)))
    write(output / (name+'.wav'), rate, (32767*amp*y).astype('<i2'))


def ring(t, at, freq, decay, sweep=0.):
    x = np.maximum(0, t-at)
    return np.sin(tau*x*(freq+x*sweep))*np.exp(-x*decay)


# A six-cylinder four-stroke at 1800 rpm. The body and induction recordings
# share firing times, with slightly different gains for each cylinder.
t = time(3.2)
firing = 90*t + .026*np.sin(tau*5*t/3.2) + .019*np.sin(tau*15*t)
phase = firing*tau
pump = np.exp(-6*(firing % 1))
weight = (1 + .087*np.cos(phase/6) + .16*np.cos(phase/3))
body = np.sin(phase)+.47*np.sin(phase*2+.57)+.28*np.sin(phase*3+1.6)+.14*np.sin(phase*5)
# Engine body resonance stays broad beneath the exhaust harmonics. Valve
# ticks ride on the same RPM clock but do not reset at every shift.
case = noise(t, 137, 62) + .37*noise(t, 356, 151)
case *= .32 + .55*pump
save('diesel', np.tanh(weight*body*.81 + case + .08*noise(t,760,310)), True)
save('intake', weight*(.23*np.sin(phase*4+.41)+.14*np.sin(phase*7)
     +(.52+pump)*noise(t,770,460)+pump*.95*noise(t,1800,680)), True)
save('fan', noise(t,350,210)+.45*noise(t,1650,880), True)
save('paved', .57*noise(t,140,66)+.47*noise(t,470,220)+.19*noise(t,1150,480), True)
save('reverse', np.sin(phase*5)+.46*np.sin(phase*10)+.9*noise(t,820,215), True)
for kind, count, freq in [('rough', 315, 850), ('damaged', 54, 92), ('rattle', 32, 235)]:
    hit = np.zeros_like(t)
    hit[rng.integers(len(t), size=count)] = rng.uniform(.25, 1, count)
    impulse = ring(t, 0, freq, 120) + .42*ring(t, .008, freq*1.67, 55)
    impulse += noise(t, freq*2, freq)*np.exp(-t*128)
    grit = np.fft.irfft(np.fft.rfft(hit)*np.fft.rfft(impulse))
    save(kind, grit+.12*noise(t, freq*2, freq), True)

t = time(.76)
env = np.clip(t/.035,0,1)*np.clip((.36-t)/.043,0,1)
horn = np.zeros_like(t)
for pitch in [307, 387]:
    p = tau*pitch*(t-.0014*np.sin(np.minimum(1,t/.052)*np.pi))
    horn += np.tanh(1.35*np.sin(p)+.53*np.sin(2*p)+.19*np.sin(5*p))
horn *= env
save('horn', horn+.12*np.roll(horn,880)+.058*np.roll(horn,2210))
save('brake', (.67*noise(t,1750,700)+.54*noise(t,3300,1160)+.35*noise(t,750,300))*
     np.exp(-3.5*t)*np.clip(t/.046,0,1)*(.84+.12*np.sin(tau*6*t))+.12*ring(t,.018,165,25))
save('shift', ring(t,.012,116,43)+.52*ring(t,.109,94,22)+.39*noise(t,760,310)*np.exp(-42*abs(t-.1)))

# Ambient loops with an irregular chorus of distant, non-verbal vowels.
# No sampled speech, real people or recordings of streets.
t = time(8.)
voices = np.zeros_like(t)
for _ in range(73):
    onset = rng.random()*8
    x = (t-onset)%8
    duration = rng.uniform(.47, 1.52)
    phase = tau*rng.uniform(112,234)*x + rng.uniform(2,7)*np.sin(x*11)
    formant = np.clip(np.sin(phase)+.41*np.sin(phase*3+.07), -.74, .74)
    vowel = formant + .6*np.sin(phase*4) + .28*np.sin(phase*7)
    voices += vowel * np.sin(np.minimum(np.pi,x*np.pi/duration))**2 * (.66+.34*np.sin(x*26))
breath = noise(t,1030,510) + .35*noise(t,1850,810)
save('market', voices + breath*(.56+.12*noise(t,4,2)), True)
save('fabric', noise(t,700,460)*(.68+.24*np.sin(t*tau*.5)+.19*noise(t,2,1.3)), True)
save('night', .32*noise(t,260,116)+np.clip(np.sin(t*tau*2.5),0,1)**4*
     (.55+.45*np.sin(t*tau*.375))*(np.sin(t*tau*3592)+.55*np.sin(t*tau*3650)), True)
t = time(2.15)
cups = np.zeros_like(t)
for i, at in enumerate([.08,.24,.84,1.47,1.52]):
    cups += .54*ring(t,at,283,34)+.21*ring(t,at,3122,20)+.39*ring(t,at,1781+i*34,16)
    cups += .81*noise(t,1740,840)*np.exp(-105*abs(t-at))
save('cups', cups)
save('crates', ring(t,.21,103,23)+ring(t,.33,176,34)+.52*ring(t,.69,82,21)+.16*noise(t,1460,860)*np.exp(-13*abs(t-.49))+
     .4*noise(t,420,210)*np.exp(-6*abs(t-.46)))
save('rigging', ring(t,.18,621,4)+.48*ring(t,.18,1391,7)+.62*ring(t,1.07,626,5)+
     .33*ring(t,1.06,1279,9))
coo = np.zeros_like(t)
for start, dur, base in ((.09,.21,448),(.32,.61,386),(1.08,.48,350)):
    d = np.clip((t-start)/dur,0,1)
    coo += np.sin(tau*dur*(base*d+21*np.sin(np.pi*d)/np.pi))*np.sin(np.pi*d)**1.35
save('dove', coo+.039*noise(t,430,210)+.12*coo*np.sin(tau*431*t))
