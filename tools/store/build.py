import json,os,sys,random,asyncio
import sysui
from PIL import Image,ImageFont
from playwright.async_api import async_playwright
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; R=sysui.REPO; CAP='/home/claude/cap/'; ST=CAP+'st/'
# ---- widgets, cut out of the CI captures
def cut(name,src,box):
    Image.open(CAP+src).convert('RGB').crop(box).save(f'w/{name}.png')
for n,s,y in [('ios-dog',1,825),('ios-owl',1,2015),('ios-alien',2,230),('ios-whale',1,1420)]: cut(n,f'cii/widget-gallery-{s}.png',(57,y,1149,y+508))
cut('and-boop','cia/widget-states.png',(31,269,871,662)); cut('and-burst','cia/widget-states.png',(31,745,871,1138)); cut('and-long','cia/widget-states.png',(31,1221,871,1614)); cut('and-fish','cia/add-3-home.png',(57,223,1023,809))
WID={'ios':['ios-dog','ios-alien','ios-owl','ios-whale'],'and':['and-boop','and-fish','and-burst','and-long']}
def hfont(size):
    f=ImageFont.truetype(R+'assets/fonts/PixelifySans.ttf',size); f.set_variation_by_axes([700]); return f
# ---- pets as crisp svg
def pet(id):
    d=json.load(open(R+f'assets/pets/core/{id}.json')); g=d['grid']; p=d['palette']
    ys=[y for y,r in enumerate(g) if r.strip('.')]; b=max(ys)+1; t=min(ys)
    rects=''.join(f'<rect x="{x}" y="{y}" width="1.02" height="1.02" fill="{p[c]}"/>' for y,r in enumerate(g) for x,c in enumerate(r) if c in p)
    return f'<svg viewBox="0 {t} {len(g[0])} {b-t}" shape-rendering="crispEdges" style="display:block;width:100%">{rects}</svg>', (b-t)/len(g[0])
# slide: key, headline (2 lines), glow habitat, pet on the frame, pet beside it
S={
 'boop':('Tiny pets,|big opinions','land','snail','bee'),
 'play':('4 little puzzles,|every day','space','duck','pig'),
 'widget':('Boop them from|your home screen','sky','squirrel','penguin'),
 'lineup':('Who’s behind|the curtain?','red','owl','cow'),
 'walk':('One walk,|every treat','land','ladybug','dog'),
 'chewed':('Your pet ate|some letters','sand','crab','hippo'),
 'seating':('Six fussy pets,|one bus','sea','bird','giraffe'),
 'personality':('Select a|personality','space','turtle','fox'),
 'say':('Always something|to say','sky','duck','pig'),
 'all':('35 pets,|more coming','sea','frog','starfish'),
}
G={'land':('#2F5B3D','#467F50','#1f3f33'),'space':('#3f3860','#5b5282','#2a2348'),'sky':('#4c5796','#6e78b8','#2f3568'),'red':('#7d2338','#b23a50','#4d1a34'),'sand':('#6B6248','#8A7E5A','#3f3a3c'),'sea':('#24517f','#3a76a8','#1b3560')}
P=['boop','personality','say','play','widget','lineup','walk','all']
L=['boop','personality','say','lineup','walk','chewed','widget','all']
AP=['boop','personality','say','play','widget','lineup','walk','chewed','seating','all']
AL=['boop','personality','say','lineup','walk','chewed','seating','widget','all']
# out folder: W,H, capture, widget art, headline, top, frame height, lines, corner radii in points (tl,tr,br,bl), slides
D={
 'google-play/phone':(1080,1920,'android','and',92,52,1490,2,(44,)*4,P),
 'google-play/tablet-7-inch':(1440,2560,'tablet-7','and',124,64,1960,2,(26,)*4,L),
 'google-play/tablet-10-inch':(2560,1440,'tablet-10','and',108,58,1190,1,(24,)*4,L),
 'google-play/chromebook':(2560,1440,'chromebook','and',108,58,1190,1,(10,)*4,L),
 'google-play/android-xr':(3840,2400,'xr','and',180,100,1990,1,(28,)*4,L),
 'google-play/foldable-1-square':(2106,2106,'fold-square','and',124,64,1700,1,(26,)*4,['boop','play','all']),
 'google-play/foldable-2-wide':(2688,2016,'fold-wide','and',128,76,1690,1,(26,)*4,['walk','lineup','chewed']),
 'google-play/foldable-3-closed':(1260,2016,'fold-outer','and',104,50,1590,2,(40,)*4,['boop','seating']),
 'app-store/iphone-6.9-inch':(1320,2868,'iphone-large','ios',122,92,2260,2,(62,)*4,AP),
 'app-store/iphone-6.3-inch':(1206,2622,'iphone-medium','ios',112,84,2060,2,(62,)*4,AP),
 'app-store/iphone-duo-outer':(1398,2034,'duo-outer','ios',112,50,1550,2,(12,54,54,12),AL),
 'app-store/iphone-duo-inner':(2853,2007,'duo-inner','ios',138,84,1660,1,(54,)*4,AL),
 'app-store/ipad-13-inch':(2752,2064,'ipad','ios',128,84,1720,1,(30,)*4,AL),
}
LW={'iphone-large':440,'iphone-medium':402,'duo-outer':466,'duo-inner':951,'ipad':1376,'android':412,'tablet-7':600,'tablet-10':1280,'chromebook':1440,'xr':1024,'fold-square':864,'fold-wide':1024,'fold-outer':480}
SHOT={'boop':'cat-b','lineup':'lineup','walk':'walk','chewed':'chewed','seating':'seating','play':'play','all':'all'}
OVR=json.load(open('ovr.json')) if os.path.exists('ovr.json') else {}
# ---- personalities (names and vibes from lib/core/lines.dart) and lines (from assets/lines)
WHO=[('goofball','Goofball','Jokes and brain teasers','#4a3a22'),('sassy','Sassy','Teasing and strong opinions','#5a2440'),('sweetheart','Sweetheart','Kind words and cheering you on','#5c2f4e'),('mystic','Mystic','Wisdom and little predictions','#3b2c6b'),('corporate-buddy','Corporate buddy','Speaks fluent jargon, means none of it','#2c3f5e'),('rapper','Rapper','Small pet, big bars','#33502c'),('brainy','Brainy','Facts, quizzes, words and history','#1f4a55')]
SAY={'reindeer':('pun','#FFCF4A','I’m the deer-est of them all.'),'bear':('gentle roast','#FF5C8A','You’re a professional at looking busy.'),'frog':('rap verse','#B8F05E','Tiny body, giant soul<br>every boop puts me in control'),'fox':('fortune','#E0533D','You will discover a new favourite snack.'),'owl':('quiz · tap an answer','#4FD1C5','Which is the longest river in India?'),'penguin':('office meme','#8FA8C8','‘Ownership’ = it’s your fault now.'),'whale':('riddle · tap to answer','#C9A9FF','What has keys but can’t open locks?'),'koala':('cheesy line','#FFB3D1','You make my pixels sparkle.')}
def art(n):
    """The picture trimmed to its pixels, and its size in cells (30 px each)."""
    p=f'w/art-{n}.png'
    if not os.path.exists(p):
        i=Image.open(ST+f'art/{n}.png').convert('RGBA'); i.crop(i.getbbox()).save(p)
    i=Image.open(p); return p,i.width/30,i.height/30
def people(W,H,y0,end,land):
    cols,rows=(4,2) if land else (2,4); g=min(W,H)*.022; mx=W*.055; cw=(W-2*mx-g*(cols-1))/cols; ch=(end-y0-g*(rows-1))/rows; o=''
    fs=min(cw*.098,ch*.125); k=min(cw/20,(ch*.93-fs*2.75)/23.5)
    for i in range(8):
        x=mx+(i%cols)*(cw+g); y=y0+(i//cols)*(ch+g)
        box=f'position:absolute;z-index:2;left:{x}px;top:{y}px;width:{cw}px;height:{ch}px;border-radius:{min(cw,ch)*.11}px;overflow:hidden;box-shadow:0 {g*.4}px 0 #0007;'
        if i<7:
            n,name,vibe,c=WHO[i]; p,aw,ah=art('cat-'+n); bb=Image.open(ST+f'art/cat-{n}.png').getbbox()
            ax=cw*.5+(bb[0]/30-12)*k; ay=ch*.03+(bb[1]/30)*k
            o+=f'<div style="{box}background:{c}"><img src="{p}" style="position:absolute;image-rendering:pixelated;left:{ax}px;top:{ay}px;width:{aw*k}px"><div class="t" style="position:absolute;left:4%;right:4%;bottom:{ch*.045}px;text-align:center"><b style="font-size:{fs}px;color:#FFCF4A;line-height:1.05;display:inline-block">{name}</b><br><span style="font-size:{fs*.62}px;color:#F4EFFC;line-height:1.15;display:inline-block;margin-top:{fs*.12}px;min-height:{fs*1.43}px">{vibe}</span></div></div>'
        else:
            ks=min(cw*.3/16,(ch*.78-fs*2.75)/23.5); fc=''
            for j,n in enumerate(('goofball','rapper','brainy')):
                p,aw,ah=art('cat-'+n); bb=Image.open(ST+f'art/cat-{n}.png').getbbox(); fc+=f'<img src="{p}" style="position:absolute;image-rendering:pixelated;left:{cw/2+(j-1)*cw*.27+(bb[0]/30-12)*ks}px;top:{ch*.05+(bb[1]/30)*ks+(ch*.07 if j!=1 else 0)}px;width:{aw*ks}px">'
            o+=f'<div style="{box}background:#FFCF4A">{fc}<div class="t" style="position:absolute;left:4%;right:4%;bottom:{ch*.055}px;text-align:center"><b style="font-size:{fs}px;color:#2A1A00">Mix your own</b><br><span style="font-size:{fs*.6}px;color:#2A1A00;line-height:1.15;display:inline-block;margin-top:{fs*.12}px;min-height:{fs*1.38}px">Or leave it on Random</span></div></div>'
    return o
def says(W,H,y0,end,land):
    if land: cols=[['reindeer','bear','owl','penguin'],['whale','frog','fox','koala']]
    else: cols=[['reindeer','bear','frog','owl','fox']+(['penguin'] if H/W>1.5 else [])+(['whale'] if H/W>2 else [])]
    o=''; cg=W*.03; mx=W*.05; cw=(W-2*mx-cg*(len(cols)-1))/len(cols)
    for ci,col in enumerate(cols):
        wt=[1.45 if n=='owl' else 1 for n in col]; g=(end-y0)*.022; u_=(end-y0-g*(len(col)-1))/sum(wt); y=y0; k=min(u_/19,cw*.27/16)
        fs=min(u_*.185,cw*(.041 if land else .052))
        for i,n in enumerate(col):
            h=u_*wt[i]; left=i%2==0; p,aw,ah=art('say-'+n); aw*=k; ah*=k; tag,dot,t=SAY[n]; slot=16.5*k; x=mx+ci*(cw+cg)
            ax=x+(slot-aw)/2 if left else x+cw-slot+(slot-aw)/2
            chips=''
            if n=='owl': chips=f'<div style="display:flex;flex-wrap:nowrap;gap:{fs*.4}px;margin-top:{fs*.55}px">'+''.join(f'<span style="font-weight:700;font-size:{fs*.8}px;white-space:nowrap;padding:{fs*.28}px {fs*.45}px;border:{max(2,fs*.07)}px solid #1A143088;border-radius:{fs*.42}px;box-shadow:0 {fs*.12}px 0 #1A143033">{z}</span>' for z in ('Yamuna','Ganga','Godavari'))+'</div>'
            bx=f'left:{x+slot+fs*.55}px' if left else f'right:{W-(x+cw-slot-fs*.55)}px'; tail=f'left:{-fs*.5}px' if left else f'right:{-fs*.5}px'
            tp=('100% 0,100% 100%,0 100%' if left else '0 0,0 100%,100% 100%')
            o+=f'<img src="{p}" style="position:absolute;z-index:3;image-rendering:pixelated;left:{ax}px;top:{y+h-ah}px;width:{aw}px"><div class="t" style="position:absolute;z-index:2;{bx};top:{y+h-fs*.6}px;transform:translateY(-100%);max-width:{cw-slot-fs*.6}px;background:#F4EFFC;color:#1A1430;border-radius:{fs*.62}px;padding:{fs*.5}px {fs*.75}px {fs*.62}px;box-shadow:0 {fs*.2}px 0 #0b081899"><i style="position:absolute;bottom:{fs*.62}px;{tail};width:{fs*.55}px;height:{fs*.62}px;background:#F4EFFC;clip-path:polygon({tp})"></i><div style="font-size:{fs*.6}px;color:#1A1430A6;display:flex;align-items:center;gap:{fs*.28}px"><i style="width:{fs*.32}px;height:{fs*.32}px;background:{dot}"></i>{tag}</div><div style="font-size:{fs}px;line-height:1.24;font-weight:600;text-wrap:pretty;margin-top:{fs*.12}px">{t}</div>{chips}</div>'
            y+=h+g
    return o
def page(dev,key):
    W,H,cap,osn,hs,top,fh,lines,rad,_=D[dev]; head,glow,p1,p2=S[key]
    u=max(6,round(min(W,H)/150)); rnd=random.Random(key)
    land=W>H; c1,c2,c3=G[glow]
    # pixel ground + hills
    n=W//u+1; gh=round(H*(.085 if not land else .1)/u)
    hill=[];h=rnd.randint(4,9)
    for x in range(0,n,3):
        h=max(3,min(13,h+rnd.choice([-1,-1,0,1,1]))); hill.append(f'<rect x="{x}" y="{-h}" width="3.05" height="{h+1}"/>')
    sp=''.join(f'<rect x="{rnd.randrange(n)}" y="{rnd.randrange(2,gh+2)}" width="{rnd.choice([1,2])}" height="1"/>' for _ in range(n//4))
    ground=f'<svg shape-rendering="crispEdges" viewBox="0 -14 {n} {gh+14}" style="position:absolute;left:0;bottom:0;width:{n*u}px;height:{(gh+14)*u}px"><g fill="{c3}">{"".join(hill)}</g><rect y="0" width="{n}" height="{gh}" fill="{c1}"/><rect y="0" width="{n}" height="1" fill="{c2}"/><g fill="{c2}" opacity=".55">{sp}</g></svg>'
    stars=''.join(f'<rect x="{rnd.randrange(n)}" y="{rnd.randrange(H//u)}" width="1" height="1" opacity="{rnd.choice([.18,.3,.5])}"/>' for _ in range(46 if not land else 80))
    stars=f'<svg shape-rendering="crispEdges" viewBox="0 0 {n} {H//u}" style="position:absolute;left:0;top:0;width:{n*u}px;height:{H//u*u}px" fill="#CFC6F2">{stars}</svg>'
    title=head.replace('|','<br>' if lines==2 else ' '); hh=hs*1.08*lines; sh=round(hs*.06)
    h1=f'<h1 style="position:absolute;left:0;right:0;top:{top}px;font-size:{hs}px;text-shadow:{sh}px {sh}px 0 #5B2A86">{title}</h1>'
    bot=round(H*.022)
    def spr(id,w,x,y,flip=False,z=0):
        svg,r=pet(id); return f'<div style="position:absolute;z-index:{z};left:{x}px;top:{y-w*r}px;width:{w}px;{"transform:scaleX(-1);" if flip else ""}">{svg}</div>'
    y0=top+hh+H*(.032 if not land else .035)
    if key=='personality': body=people(W,H,y0,H*.955,land)
    elif key=='say': body=says(W,H,y0,H*.955,land)
    elif key=='widget':
        ws=WID[osn]; y0=top+hh+H*(.05 if not land else .06); out=''
        def im_(n,x,y,w,h): return f'<img src="w/{n}.png" style="position:absolute;z-index:2;left:{x}px;top:{y}px;width:{w}px;height:{h}px;border-radius:{h*.135}px;box-shadow:0 {u*1.5}px 0 #0008">'
        rt={n:(lambda i:i.width/i.height)(Image.open(f'w/{n}.png')) for n in ws}; end=H*.93
        if not land:
            ws=ws[:3]; gap=H*.022; q=sum(1/rt[n] for n in ws); w=min(W*.87,(end-y0-2*gap)/q); y0+=max(0,(end-y0-2*gap-w*q)/2)
            for n_ in ws: out+=im_(n_,(W-w)/2,y0,w,w/rt[n_]); y0+=w/rt[n_]+gap
        else:
            gap=W*.018; rows=[[ws[0],ws[3]],[ws[2],ws[1]]]; f=lambda T:[(T-gap)/sum(rt[n] for n in r_) for r_ in rows]
            T=W*.9
            while sum(f(T))+gap>end-y0: T-=4
            y0+=(end-y0-sum(f(T))-gap)/2
            for r_,h_ in zip(rows,f(T)):
                x=(W-T)/2
                for n_ in r_: out+=im_(n_,x,y0,h_*rt[n_],h_); x+=h_*rt[n_]+gap
                y0+=h_+gap
        body=out
    else:
        f=ST+cap+'/'+(OVR.get(cap+'/'+key) or ('whale-b' if key=='boop' and cap.startswith(('duo','fold-outer')) else SHOT[key]))+'.png'; im=Image.open(f); bz=0 if cap=='xr' else round(min(W,H)*.011)
        lw=LW[cap]; ih=im.height*lw/im.width; lh=ih+(sysui.CAPTION+sysui.SHELF if cap=='chromebook' else 0)
        fy=H-bot-fh; w=(fh-2*bz)*lw/lh; fw=w+2*bz; fx=(W-fw)/2; s=w/lw
        rr=' '.join(f'{q*s}px' for q in rad); ro=' '.join(f'{q*s+bz}px' for q in rad)
        it=sysui.CAPTION*s if cap=='chromebook' else 0
        ps=min((W-fw)/2*1.75,H*.13) if not land else min((W-fw)/2*1.35,H*.17)
        side=spr(p2,ps,fx-ps*.62,H-bot-H*.012) if rnd.random()<.5 else spr(p2,ps,fx+fw-ps*.38,H-bot-H*.012,True)
        ra=pet(p1)[1]; tw=min(min(W,H)*(.085 if land else .12),(fy-top-hh-H*.006)/ra if not land else H*.09/ra)
        topx=fx+fw*(.012 if land else .12) if rnd.random()<.5 else fx+fw*(.988 if land else .88)-tw
        if land:  # never on the headline: beside it, or small enough to sit under it
            hw=hfont(hs).getlength(title)+sh; l_,r_=(W-hw)/2-W*.012,(W+hw)/2+W*.012
            if topx<W/2 and topx+tw>l_: topx=l_-tw
            elif topx>W/2 and topx<r_: topx=r_
            topx=max(fx-tw*.1,min(topx,fx+fw-tw*.9))
        body=side+spr(p1,tw,topx,fy+1,topx>W/2,3)+f'<div style="position:absolute;z-index:2;left:{fx}px;top:{fy}px;width:{fw}px;height:{fh}px;border-radius:{ro};background:#0a0716;box-shadow:0 0 0 {max(3,W/500 if cap=="xr" else bz//4)}px #4A4170,0 {u*1.5}px 0 {max(2,bz//4)}px #0007"></div><div style="position:absolute;z-index:3;left:{fx+bz}px;top:{fy+bz}px;width:{w}px;height:{fh-2*bz}px;border-radius:{rr};overflow:hidden"><img src="file://{f}" style="position:absolute;left:0;top:{it}px;width:{w}px;height:{ih*s}px;display:block">{sysui.overlay(cap,lw,lh)}</div>'
    return f'''<!doctype html><meta charset=utf8><style>
@font-face{{font-family:Px;src:url(file://{R}assets/fonts/PixelifySans.ttf);font-weight:400 700}}
@font-face{{font-family:Dg;src:url(file://{R}assets/fonts/QuippetsDigits-Bold.ttf);unicode-range:U+30-39}}
*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;background:#15112A;position:relative;overflow:hidden}}
h1,.t{{font-variant-ligatures:none}}.t{{font-family:Dg,Px}}h1{{font-family:Dg,Px;font-weight:700;color:#FFCF4A;text-align:center;line-height:1.08;z-index:4}}</style>{stars}{ground}{h1}{body}'''
async def main(only):
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--allow-file-access-from-files'])
        for dev,v in D.items():
            if only and not any(o in dev for o in only): continue
            os.makedirs('out/'+dev,exist_ok=True); [os.remove(f'out/{dev}/{f}') for f in os.listdir('out/'+dev)]
            pg=await b.new_page(viewport={'width':v[0],'height':v[1]})
            for i,k in enumerate(v[-1],1):
                open('p.html','w').write(page(dev,k)); await pg.goto('file://'+HERE+'p.html'); await pg.evaluate('document.fonts.ready')
                t=f'out/{dev}/{i:02d}-{k}.png'; await pg.screenshot(path=t)
                im=Image.open(t).convert('RGB'); assert im.size==v[:2]; im.save(t)
            await pg.close()
        await b.close()
if __name__=='__main__': asyncio.run(main(sys.argv[1:]))
