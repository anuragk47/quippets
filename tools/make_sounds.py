import numpy as np,wave,os
SR=22050
V={'meow':[[520,950,.12,'tri'],[950,430,.28,'tri']],'woof':[[230,150,.09,'sq'],[0,0,.07],[250,160,.11,'sq']],
'ribbit':[[150,110,.06,'sq'],[0,0,.03],[170,120,.09,'sq']],'chirp':[[1900,2700,.05,'sin'],[0,0,.04],[2100,3000,.06,'sin'],[0,0,.03],[2300,3200,.05,'sin']],
'buzz':[[170,210,.4,'saw']],'bloop':[[280,900,.12,'sin'],[0,0,.04],[350,1100,.1,'sin']],'moo':[[190,140,.6,'saw']],
'oink':[[320,210,.08,'sq'],[0,0,.04],[340,220,.09,'sq']],'hoot':[[440,410,.18,'sin'],[0,0,.08],[420,380,.28,'sin']],
'quack':[[620,380,.12,'saw'],[0,0,.04],[600,360,.13,'saw']],'whale':[[180,520,.6,'sin'],[520,240,.5,'sin']],
'warble':[[600,1300,.25,'sin'],[1300,500,.25,'sin'],[500,1500,.3,'sin']],'growl':[[95,70,.45,'saw']],
'click':[[1300,1300,.025,'sq'],[0,0,.05],[1500,1500,.025,'sq'],[0,0,.05],[1300,1300,.025,'sq']],
'squeak':[[1500,2300,.08,'tri'],[0,0,.03],[1700,2500,.06,'tri']],'yawn':[[340,140,.7,'tri']],'pop':[[700,1500,.07,'tri']],
'yip':[[900,1500,.06,'sq'],[0,0,.05],[950,1600,.06,'sq']],
'twinkle':[[1046,1046,.07,'tri'],[1318,1318,.07,'tri'],[1568,1568,.07,'tri'],[2093,2093,.14,'tri']],
'hiss':[[0,0,.55,'noise']],'boom':[[523,523,.08,'sq'],[659,659,.08,'sq'],[784,784,.08,'sq'],[1046,1046,.22,'sq']],
'hoho':[[220,200,.14,'saw'],[0,0,.06],[220,200,.14,'saw'],[0,0,.06],[196,170,.22,'saw']],
'jingle':[[1568,1568,.05,'tri'],[2093,2093,.05,'tri'],[1568,1568,.05,'tri'],[2349,2349,.12,'tri']],
'purr':[[60,55,.5,'purr']],'combo':[[784,784,.06,'tri'],[988,988,.06,'tri'],[1175,1175,.06,'tri'],[1568,1568,.06,'tri'],[1976,1976,.14,'tri']],
'whoosh':[[0,0,.35,'noise']],'thud':[[140,60,.12,'sin']]}
def tone(f0,f1,d,w):
    n=int(SR*d);t=np.arange(n)/SR
    if w=='noise': s=np.random.uniform(-1,1,n); s=np.diff(np.concatenate([[0],s]))*0.6
    else:
        f=f0*(f1/f0)**(t/d) if f0>0 and f1>0 else np.full(n,max(f0,1))
        ph=2*np.pi*np.cumsum(f)/SR
        if w=='sin': s=np.sin(ph)
        elif w=='tri': s=2/np.pi*np.arcsin(np.sin(ph))
        elif w=='sq': s=np.sign(np.sin(ph))*0.6
        elif w=='saw': s=(2*((ph/(2*np.pi))%1)-1)*0.6
        elif w=='purr': s=np.sin(ph)*(0.5+0.5*np.sin(2*np.pi*24*t))*np.sign(np.sin(ph*3))*0.8
    env=np.minimum(1,t/0.01)*np.exp(-np.maximum(0,t-0.01)/max(d*0.45,0.02))
    return s*env
for name,seq in V.items():
    parts=[]
    for seg in seq:
        if len(seg)<4: parts.append(np.zeros(int(SR*seg[2])))
        else: parts.append(tone(*seg))
    x=np.concatenate(parts+[np.zeros(int(SR*0.03))])*0.55
    pcm=(np.clip(x,-1,1)*32767).astype('<i2')
    with wave.open(os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds', f'{name}.wav'), 'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes(pcm.tobytes())
print(len(V))
