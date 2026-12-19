"""Cache public recipe pages locally. Only the factual catalog is bundled."""
import json, re, html, time, subprocess, concurrent.futures, pathlib, sys
root = pathlib.Path('/private/tmp/filmshelf')
root.mkdir(exist_ok=True)
def fetch(url,path):
    if path.exists() and path.stat().st_size>10000: return
    tmp=path.with_suffix('.partial')
    try:
        subprocess.run(['curl','--compressed','-fsSL','--proto','=https','--retry','2','--max-time','40','-o',str(tmp),url],check=True)
        if 'entry-content' in tmp.read_text(): tmp.replace(path)
        else: print('check',url,flush=True)
    except Exception as e: print(e,flush=True)
    time.sleep(1)
if __name__=='__main__':
    path=root/'iv.html'
    fetch('https://fujixweekly.com/fujifilm-x-trans-iv-recipes/',path)
    catalog=[]
    body=path.read_text().split('class="entry-content">')[1].split('class="sharedaddy')[0]
    for m in re.finditer(r'<p [^>]*has-huge-font-size[^>]*>(.*?)</p>',body,re.S):
        p=m[1]
        title=html.unescape(re.sub('<.*?>','',p)).strip()
        links=re.findall('href="(.*?)"',p)
        if not links: print('no link',title); continue
        url=links[0]
        if not re.match('https://fujixweekly.com/20',url): print('other',title,links);continue
        catalog.append(dict(name=title,source=url,group='X-T3 / X-T30' if 'for X-T3 &amp; X-T30:' in body[:m.start()] else 'X100V series'))
    print(len(catalog),len(set(p['source'] for p in catalog)),flush=True)
    (root/'index.json').write_text(json.dumps(catalog,indent=1))
    if '--pages' in sys.argv:
        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            list(pool.map(lambda r: fetch(r['source'],root/(r['source'].rstrip('/').split('/')[-1]+'.html')),list({r['source']:r for r in catalog}.values())))
