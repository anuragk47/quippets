import json,os,sys
sys.path.insert(0, os.path.dirname(__file__))
from petdata import CORE,XMAS,HELLO
from petcopy import EXTRA, GREET  # more puns + sound variants, pick-screen hellos and byes
import petfaces  # eyes, mouths and feelings (preview: tools/face_sheet.py)
icons={i['slug']:i for i in json.load(open(os.path.join(os.path.dirname(__file__), 'icons.json')))}
out=os.path.join(os.path.dirname(__file__), '..', 'assets', 'pets')
os.makedirs(out+'/core',exist_ok=True);os.makedirs(out+'/christmas',exist_ok=True)
def write(folder,slug,v):
    name,hab,moves,fx,snd,line,puns,facts=v
    ic=icons[slug]
    assert len(puns)==10 and len(facts)==3,slug
    ex=EXTRA.get(slug,{})
    puns=puns+[p for p in ex.get('puns',[]) if p not in puns]
    d={'id':slug,'name':name,'habitat':hab,'moves':moves,'particles':fx,'sound':snd,'soundLine':line,
       'hello':HELLO[slug],'palette':ic['color']['palette'],'grid':ic['color']['grid'],'puns':puns,'facts':facts}
    if ex.get('sounds'): d['sounds']=[x for x in ex['sounds'] if x!=line]
    hs,bs=GREET.get(slug,([],[]))
    if hs: d['hellos']=[h for h in hs if h!=HELLO[slug]]
    if bs: d['byes']=bs
    d['face']=petfaces.face_for(slug)
    json.dump(d,open(f'{out}/{folder}/{slug}.json','w'),indent=1,ensure_ascii=False)
    return f'{folder}/{slug}.json'
core=[write('core',k,v) for k,v in CORE.items()]
xm=[write('christmas',k,v) for k,v in XMAS.items()]
idx={'collections':[
 {'id':'christmas','name':'Christmas specials','blurb':'Here for the holidays. Adopt one before they head home.','showcase':True,'from':'12-01','to':'01-06','hideOutsideWindow':True,'badge':'Limited','pets':xm,'badgeColor':'#E0533D','badgeIcon':'flake'},
 {'id':'core','name':'Everyone','blurb':'','showcase':False,'pets':core}]}
json.dump(idx,open(out+'/index.json','w'),indent=1)
json.dump(petfaces.table(),open(out+'/faces.json','w'),separators=(',',':'))
print(len(core),len(xm))

# The iOS widget's sprites and pet list come from the same pets.
import export_widget_assets
export_widget_assets.main()
