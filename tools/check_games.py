"""Checks the packs from scratch: own solvers, nothing shared with the generators."""
import itertools,os,re,collections,time
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def rows(n): return [l.rstrip('\n') for l in open(os.path.join(ROOT,'assets','games',n+'.txt')) if l[0]!='#']
t0=time.time()
# line-up
L=[tuple(x.split()for x in l.split('|')) for l in rows('lineup')]
assert all(len(set(a))==8 and len(set(b))==4 and set(b)<=set(a) for a,b in L); assert len({(frozenset(a),tuple(b)) for a,b in L})==len(L)
near=sum(len(set(a)&set(c)) for (a,_),(c,_) in zip(L,L[1:]))/len(L)
print('line-up',len(L),'days, all different; pets shared with the day before on average',round(near,2)); print(' appearances per pet',min(collections.Counter(p for a,_ in L for p in a).values()),'-',max(collections.Counter(p for a,_ in L for p in a).values()))
# walk: count every path with a sweep over edges (Simpath), a different method from the generator's search
def count(cells,s,h):
    cells=sorted(cells); C=set(cells); E=[(x,y) for x in cells for y in ((x+1) if x%6<5 else None,x+6) if y in C]
    last={}
    for i,(a,b) in enumerate(E): last[a]=i;last[b]=i
    st={():1}; mate0={x:x for x in cells}; seen=set()
    for i,(a,b) in enumerate(E):
        new=collections.Counter(); 
        for x in(a,b): seen.add(x)
        for m,n in st.items():
            d=dict(m); 
            for take in(0,1):
                q=dict(d); ma=q.get(a,a); mb=q.get(b,b)
                if take:
                    if ma==0-1 or mb==0-1 or ma==b: continue      # already inside a path, or a loop
                    if (a in(s,h) and ma!=a) or (b in(s,h) and mb!=b): continue
                    q[a]=q[b]=-1; q[ma]=mb; q[mb]=ma
                    for x in(a,b):
                        if x in(ma,mb) and x!=ma and x!=mb: pass
                    if ma!=a: q[a]=-1
                    if mb!=b: q[b]=-1
                    if ma==a: q[a]=mb
                    if mb==b: q[b]=ma
                ok=True
                for x in(a,b):
                    if last[x]==i:
                        v=q.get(x,x)
                        if x in(s,h):
                            if v==x: ok=False;break
                            continue
                        if v!=-1: ok=False;break
                        q.pop(x,None)
                if ok: new[tuple(sorted(q.items()))]+=n
        st=new
    return sum(n for m,n in st.items() if dict(m)=={s:h,h:s})
K=[];D={'R':1,'L':-1,'U':-6,'D':6}
for l in rows('walk'):
    s,m=l.split(); p=[int(s)]
    for c in m:
        x=p[-1]; assert not(c=='R' and x%6==5 or c=='L' and x%6==0); p.append(x+D[c]); assert 0<=p[-1]<42
    assert len(p)==36==len(set(p)); K.append(tuple(p))
assert len(set(K))==len(K)
bad=[i for i,p in enumerate(K) if count(p,p[0],p[-1])!=1]
print('walk',len(K),'days, all different; not exactly one route:',bad[:5],len(bad),f'{time.time()-t0:.0f}s')
# seating
side=lambda a,b:a//3==b//3 and abs(a-b)==1
T={'window':lambda s,a:s%3!=1,'middle':lambda s,a:s%3==1,'front':lambda s,a:s<3,'back':lambda s,a:s>2,'driver':lambda s,a:s==0,'door':lambda s,a:s==2,'next':side,'notnext':lambda s,a:not side(s,a),'behind':lambda s,a:s==a+3,'infront':lambda s,a:s==a-3,'otherrow':lambda s,a:s//3!=a//3}
keys=set();bad=0;ct=collections.Counter()
for l in rows('seating'):
    e,c=l.split(' | '); e=e.split(); c=[x.split() for x in c.split(', ')]; assert sorted(x[0] for x in c)==sorted(e); sol=[]
    for p in itertools.permutations(range(6)):
        w=dict(zip(e,p))
        if all(T[x[1]](w[x[0]],w[x[2]] if len(x)>2 else None) for x in c): sol.append(w)
    if len(sol)!=1 or sol[0]!={x:i for i,x in enumerate(e)}: bad+=1
    seat={x:i for i,x in enumerate(e)}; keys.add(tuple(sorted((seat[x[0]],x[1],seat[x[2]] if len(x)>2 else -1) for x in c))); ct.update(x[1] for x in c)
print('seating',len(rows('seating')),'days; different puzzles even ignoring the pets',len(keys),'; without exactly one answer:',bad); print(' demands',dict(ct))
# words
w=[l.split(' | ') for l in rows('chewed')]
assert all(re.fullmatch('[a-z]{5,10}',a) and set(e)<=set(a) and 2<=len(e)<=3 and b and a not in b.lower().split() for a,b,e in w); assert len({a for a,_,_ in w})==len(w)
print('words',len(w),'days, all different')

# A day that may have been played can't change: compare with what's on main.
import datetime,subprocess
LAUNCH=datetime.date(2026,12,24)  # GameDay.launch in lib/games/day.dart
src=open(os.path.join(ROOT,'lib','games','day.dart')).read()
m=re.search(r'DateTime\.utc\((\d+), (\d+), (\d+)\)',src); assert datetime.date(*map(int,m.groups()))==LAUNCH,'launch date changed'
played=(datetime.datetime.now(datetime.timezone.utc).date()-LAUNCH).days+2  # tomorrow has started somewhere
for n in('lineup','walk','seating','chewed'):
    r=subprocess.run(['git','show',f'origin/main:assets/games/{n}.txt'],capture_output=True,text=True,cwd=ROOT)
    if r.returncode: print(n,'not on main yet'); continue
    old=[l for l in r.stdout.split('\n') if l and l[0]!='#']; new=rows(n)
    assert len(new)>=len(old),f'{n}: days were removed'
    changed=[i+1 for i in range(max(0,min(played,len(old)))) if old[i]!=new[i]]
    assert not changed,f'{n}: played days changed: {changed[:5]}'
    print(n,'played days unchanged')
