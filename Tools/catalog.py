from collect import root, json, re, html
import collections

def clean(p):
    p=re.sub('<br[^>]*>', '\n',p,flags=re.I)
    return '\n'.join(' '.join(l.split()) for l in html.unescape(re.sub('<[^>]*>','',p)).replace('−','-').splitlines() if l.strip())

def blocks(row):
    path=root/(row['source'].rstrip('/').split('/')[-1]+'.html')
    if not path.exists(): return []
    page=path.read_text().split('class="entry-content">')[-1].split('class="sharedaddy')[0].split('<!-- .entry-content')[0]
    paras=[clean(p) for p in re.findall(r'<p\b[^>]*>(.*?)</p>',page,re.S)]
    return [p for p in paras if p.count('\n')>=4 and re.search('highlight|dynamic range|shadow|white balance|grain effect',p,re.I)]

rows=json.loads((root/'index.json').read_text())
if __name__=='__main__':
    group=collections.Counter()
    for i,row in enumerate(rows):
        bs=blocks(row)
        if len(bs)!=1: print(i,row['name'],len(bs), [p[:36] for p in bs])
        for b in bs:
            group.update(l.split(':')[0] for l in b.splitlines()[1:])
    print(group)
