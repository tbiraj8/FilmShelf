from catalog import blocks,clean,root,html,re
from functools import lru_cache
@lru_cache(None)
def groups(source):
    row=dict(source=source)
    path=root/(source.rstrip('/').split('/')[-1]+'.html')
    page=path.read_text().split('class="entry-content">')[-1].split('class="sharedaddy')[0].split('<!-- .entry-content')[0]
    bs=blocks(row)
    groups=[[]]
    for piece in re.split(r'(<p\b[^>]*>.*?</p>)',page,flags=re.S):
        if piece.startswith('<p') and clean(piece) in bs: groups.append([])
        for tag in re.findall(r'<img [^>]+>',piece):
            attr=dict(re.findall(r'\s([\w-]+)="([^"]*)"',tag))
            url=html.unescape(attr.get('src',''))
            if not re.match(r'https://(?:i[0-9]\.wp\.com/)?(?:fujixweekly\.com/wp-content/uploads/|live\.staticflickr\.com/)',url):continue
            if not re.search(r'\.(jpg|jpeg|webp)(?:\?|$)',url,re.I):continue
            if re.search(r'img_5106.jpg|50557680816_8cb5645e93|donate|app-store|logo|paypal|follow-me',url,re.I):continue
            if any(int(attr.get(k,'900') or '900')<240 for k in ['width','height'] if attr.get(k,'900').isdigit()):continue
            groups[-1].append(url)
    assert len(groups)==len(bs)+1
    return groups
def photos(row,block,second):
    parts=groups(row['source'])
    index=blocks(row).index(second or block)+1
    main=parts[index]
    if len(parts)==2 or second: main=main+parts[0]
    if not main and "expired-eterna" in row["source"]: main=parts[1]
    unique={url.split('?')[0]:url for url in main}
    return list(unique.values())
