"""Rebuilds assets/games/*.txt. Only for a fresh start: once a day has been played, append instead.
  cd tools/games && gcc -O3 -o walks walks.c && ./walks > walks_raw.txt
  gcc -O3 -o seats seats.c && ./seats > seats_all.txt && python3 build.py
Words are read from the existing assets/games/chewed.txt, so edit clues there."""
import json,random,collections
idx=json.load(open('../../assets/pets/index.json'))
PETS=[p.split('/')[1][:-5] for c in idx['collections'] if c['id']=='core' for p in c['pets']]
words=[l.rstrip('\n') for l in open('../../assets/games/chewed.txt') if l[0]!='#']; N=len(words)
HEAD='# Day 1 is the first line after this header. Never reorder, edit or delete a day that has been played.\n'
R=random.Random(2027)
def deal(k,rng):   # a shuffled deck of all 30, so every pet turns up equally often
    deck=[]
    while True:
        out=[]
        while len(out)<k:
            if not deck: deck=PETS[:]; rng.shuffle(deck)
            j=next((i for i,p in enumerate(deck) if p not in out),None)
            if j is None: rest=deck; deck=PETS[:]; rng.shuffle(deck); deck=rest+deck; continue
            out.append(deck.pop(j))
        yield out
# line-up
g=deal(8,R); seen=set(); L=[]
while len(L)<N:
    e=next(g); s=R.sample(e,4); key=(frozenset(e),tuple(s))
    if key in seen: continue
    seen.add(key); show=e[:]; R.shuffle(show); L.append(' '.join(show)+' | '+' '.join(s))
# walk: start cell, then moves
def moves(p): return ''.join({1:'R',-1:'L',6:'D',-6:'U'}[b-a] for a,b in zip(p,p[1:]))
W=6;H=7
def sym(p):
    c=[(x//W,x%W) for x in p]
    fs=[lambda r,k:(r,k),lambda r,k:(r,W-1-k),lambda r,k:(H-1-r,k),lambda r,k:(H-1-r,W-1-k)]
    return min(min(tuple(f(*x) for x in q) for f in fs) for q in (c,c[::-1]))
pool=[];seen=set()
for l in open('walks_raw.txt'):
    a,b,p=l.split('|'); br=int(a.split()[0]); p=list(map(int,p.split()))
    if not 10<=br<=15: continue
    k=sym(p)
    if k in seen: continue
    seen.add(k); pool.append(p)
print('walks to choose from',len(pool)); R.shuffle(pool); K=[f'{p[0]} {moves(p)}' for p in pool[:N]]
# seating
T='window middle front back driver door next notnext behind infront otherrow'.split(); S=[]
for l in open('seats_all.txt'):
    *c,n=l.split(); c=[tuple(map(int,x.split(':'))) for x in c]; t=collections.Counter(x for x,_ in c)
    if int(n)>=5 and len(t)>=4 and t[4]+t[5]<=1 and t[7]<=2 and t[10]<=2 and max(t.values())<=2: S.append(c)
print('seating to choose from',len(S)); R.shuffle(S); g=deal(6,R); B=[]
for c in S[:N]:
    e=next(g); order=list(range(6)); R.shuffle(order)      # e[s] sits in seat s
    B.append(' '.join(e)+' | '+', '.join(e[s]+' '+T[c[s][0]]+(' '+e[c[s][1]] if c[s][1]>=0 else '') for s in order))
desc={'lineup':'Secret line-up: eight pets | the four hiding, left to right.','walk':'One long walk: start tile (0-41, six across) then moves. Tiles never visited are the obstacles.','seating':'Seating plan: pets in seats 0-5 (answer) | demands, in the order shown.','chewed':'Chewed word: word | clue | letters eaten.'}
for n,x in(('lineup',L),('walk',K),('seating',B),('chewed',words)):
    assert len(x)==N; open('../../assets/games/'+n+'.txt','w').write('# '+desc[n]+'\n'+HEAD+'\n'.join(x)+'\n')
