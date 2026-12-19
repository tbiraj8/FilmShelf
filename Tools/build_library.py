"""Select article variants, normalize labels, and preserve multi-exposure recipes."""
from catalog import rows,blocks,root,json,re
from gallery import photos
from pathlib import Path
from hashlib import sha256

aliases={'Grain':'Grain Effect','Sharpening':'Sharpness','Sharpeness':'Sharpness',
'Color Chrome Effect Blue':'Color Chrome FX Blue','Color Chrome':'Color Chrome Effect',
'High ISO NR':'Noise Reduction','Monochromatic Color (Toning)':'Toning','Tone':'Toning','B&W Toning':'Toning'}
def parse(text):
    lines=text.splitlines()
    if lines[0].startswith('Exposure '): lines.pop(0)
    result={'Film Simulation':lines.pop(0).removeprefix('Film Simulation: ')}
    for l in lines:
        l=re.sub(r'^(ISO|Dynamic Range) (DR|\d)',r'\1: \2',l)
        k,v=l.split(':',1)
        for label in k.split(' & '):
            key=aliases.get(label,label)
            assert key not in result and v.strip(),l
            result[key]=v.strip().replace(' (typically)','')
    return result

output=[]
def add(row,name,block,second=None):
    item=dict(row,name=name,values=parse(block))
    item["photos"]=photos(row,block,second)
    if second: item['second']=parse(second)
    item['id']=sha256((row['source']+'|'+name+'|'+row['group']).encode()).hexdigest()[:16]
    output.append(item)
assert len(rows)==188 and rows[88]['name']=='Indoor Angouleme' and rows[107]['name']=='Vibrant Arizona'
for i,row in enumerate(rows):
    name=row['name']
    b=blocks(row)
    assert b, row
    assert rows[4]["name"]=="McCurry Kodachrome"
    if i!=4 and name=='McCurry Kodachrome': continue
    if i in (150,161,185):
        assert b[1].startswith('Exposure 2')
        add(row,name,b[0],b[1])
    elif i in (3,25,109,141,156,157):
        names={3:['Kodachrome II','Kodachrome II v2'],25:['KodaNeg VC · Diffusion','KodaNeg NC · Diffusion','KodaNeg VC','KodaNeg NC'],109:['Expired Slide','Expired Slide v2'],141:['Expired Eterna','Expired Eterna · PRO Neg. Std']}.get(i,[name+' · '+s for s in ['Box Speed','Pulled −1','Pulled −2','Pushed +1','Pushed +2','Pushed +3','Pushed +4']])
        assert len(names)==len(b)
        for n,block in zip(names,b): add(row,n,block)
    elif i in (46,88,107,131,140,187):
        add(row,name,b[{46:1,88:3,107:1,131:0,140:0,187:1}[i]])
    else:
        assert len(b)==1
        add(row,name,b[0])
assert len(set(r['id'] for r in output))==len(output)
assert {r['source'] for r in output}=={r['source'] for r in rows}
assert all(len(r['values'])>=7 for r in output)
print(len(output),'recipes from',len(set(r['source'] for r in output)),'articles')
print(sorted({k for r in output for k in r['values']}))
Path('FilmShelf/Catalog.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
