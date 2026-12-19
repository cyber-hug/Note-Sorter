import os,sys,json,re,hashlib,html
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote,urlsplit

class Reader(HTMLParser):
    def __init__(self):
        super().__init__()
        self.skip=None
        self.lines=[]
        self.line=''
        self.title=''
        self.heading=''
        self.h=False
        self.assets=[]
        self.alternates={}
        self.picture=None
        self.link=None
        self.listing=[]
    def flush(self):
        if self.line.strip(): self.lines.append(self.line.strip())
        self.line=''
    def asset(self,src,label):
        self.flush()
        self.assets.append([src,label,len(self.lines)])
        self.lines.append('〔'+label+'〕')
    def handle_starttag(self,t,attrs):
        if self.skip:return
        a={k:v or '' for k,v in attrs}
        if t in ('style','script','title','noscript','iframe','template','svg'):
            self.skip=t
            return
        if t in 'div p br h1 h2 h3 h4 tr li ul ol blockquote section article pre hr'.split():self.flush()
        if t=='h1' and not self.heading:self.h=True
        if t in ('ol','ul'):self.listing.append(0 if t=='ol' else -1)
        if t=='li':
            if self.listing and self.listing[-1]>=0:
                self.listing[-1]+=1
                self.line=str(self.listing[-1])+'. '
            else:self.line='• '
        if t=='input' and a.get('type')=='checkbox':self.line+='☑ ' if 'checked' in a else '☐ '
        if t in ('td','th') and self.line:self.line+='  |  '
        if t=='a':self.link=a.get('href','')
        if t=='picture':self.picture=[]
        if t in ('img','audio','video','object','embed','source'):
            src=a.get('src') or a.get('data','')
            srcset=a.get('srcset','').strip()
            if srcset:
                srcset=re.split(r'\s+\d+(?:\.\d+)?[wx](?:,|$)',srcset,1)[0]
                if not srcset.startswith('data:'):srcset=srcset.split(',')[0]
            if t=='source' and self.picture is not None:
                if srcset or src:self.picture.append(srcset or src)
                return
            if t=='object' and not src:return
            alternatives=list(self.picture or []) if t=='img' else []
            if t=='img' and self.picture is not None:self.picture=[]
            if srcset:alternatives.append(srcset)
            if not src and alternatives:src=alternatives.pop(0)
            if alternatives:self.alternates[len(self.assets)]=alternatives
            self.asset(src,a.get('alt') or ('Image' if t=='img' else 'Attachment'))
    def handle_endtag(self,t):
        if self.skip:
            if self.skip==t:self.skip=None
            return
        if t=='picture':
            if self.picture:
                self.alternates[len(self.assets)]=self.picture[1:]
                self.asset(self.picture[0],'Image')
            self.picture=None
        if t=='h1':self.h=False
        if t in ('ul','ol') and self.listing:self.listing.pop()
        if t=='a' and self.link:
            if self.link.startswith(('http://','https://','mailto:','tel:')):
                if self.link not in self.line:self.line+=' ('+self.link+')'
            elif not self.link.startswith('#'):self.asset(self.link,'Linked file')
            self.link=None
        if t in 'div p h1 h2 h3 h4 tr li ul ol blockquote section article pre'.split():self.flush()
    def handle_data(self,s):
        if self.skip=='title':self.title+=s
        if self.skip:return
        if self.h:self.heading+=s
        self.line+=re.sub(r'\s+',' ',s)

import base64

IMAGE_TYPES = {'.png','.jpg','.jpeg','.gif','.webp','.heic','.heif','.tif','.tiff','.bmp','.avif'}
MEDIA_TYPES = IMAGE_TYPES | {'.pdf','.mp3','.m4a','.mov','.wav','.mp4'}

def resolve_asset(root, note, url):
    """Return a supported local file or an inline raster payload. Never fetch URLs."""
    url = url.strip()
    if url.lower().startswith('data:'):
        header, _, payload = url.partition(',')
        kind = header.lower().split(';')
        ext = '.' + kind[0][11:]
        if kind[0].startswith('data:image/') and ext in IMAGE_TYPES and 'base64' in kind and payload:
            return ext, None, payload
        return None
    u = urlsplit(url)
    if u.netloc or u.scheme not in ('','file') or not u.path:
        return None
    candidate = Path(os.path.abspath(note.parent / unquote(u.path)))
    ext = candidate.suffix.lower()
    if ext not in MEDIA_TYPES or not inside(candidate, root):
        return None
    for parent in candidate.relative_to(root).parts:
        if parent.startswith('.'):
            return None
    current = root
    for part in candidate.relative_to(root).parts:
        current = current / part
        if current.is_symlink():
            return None
    if candidate.is_file():
        return ext,candidate,None

def candidates(root,p,r,index):
    for url in [r.assets[index][0]] + r.alternates.get(index,[]):
        try:
            resolved=resolve_asset(root,p,url)
            if resolved:yield resolved
        except (ValueError,OSError,RuntimeError):continue

def content_of(asset):
    ext,path,payload = asset
    if path:return path.read_bytes()
    return base64.b64decode(re.sub(r'\s+','',unquote(payload)),validate=True)

def preview(root,item):
    path=Path(os.path.abspath(root/item['path']))
    if not inside(path,root) or path.resolve()!=path or not path.is_file():return []
    note,r=parse(root,path)
    if not r or note['id']!=item['id']:return []
    images=[]
    for asset in candidates(root,path,r,item['index']):
        if asset[0] not in IMAGE_TYPES:continue
        try:
            if asset[1] and asset[1].stat().st_size>64*1024*1024:continue
            if asset[2] and len(asset[2])>90*1024*1024:continue
            images.append(base64.b64encode(content_of(asset)).decode('ascii'))
        except (ValueError,OSError):continue
    return images

def parse(root,p):
    data=p.read_bytes()
    rel=str(p.relative_to(root))
    encoding='utf-16' if data.startswith((b'\xff\xfe',b'\xfe\xff')) else 'utf-8-sig'
    try:s=data.decode(encoding)
    except UnicodeError:s=data.decode('cp1252',errors='replace')
    if p.suffix.lower() in ('.md','.markdown'):
        key=hashlib.sha256(rel.encode()+b'\0'+data).hexdigest()
        return dict(id=key,title=p.stem,path=rel,body=s,media=0),None
    r=Reader()
    r.feed(s);r.close();r.flush()
    title=r.heading.strip() or r.title.strip() or p.stem
    key=hashlib.sha256(rel.encode()+b'\0'+data).hexdigest()
    images=[dict(index=i,line=line) for i,(_,_,line) in enumerate(r.assets)
            if any(a[0] in IMAGE_TYPES for a in candidates(root,p,r,i))]
    return dict(id=key,title=title,path=rel,images=images,body='\n'.join(r.lines),media=len(r.assets)),r

def files(root):
    for base,dirs,names in os.walk(root,onerror=lambda e: errors.append(str(e))):
        dirs[:]=sorted(d for d in dirs if not d.startswith('.') and not (Path(base)/d).is_symlink())
        for name in sorted(names,key=str.casefold):
            p=Path(base)/name
            if not name.startswith('.') and p.suffix.lower() in ('.html','.htm','.xhtml','.md','.markdown') and not p.is_symlink() and p.is_file():yield p

def scan(root):
    notes=[]
    for p in files(root):
        try:notes.append(parse(root,p)[0])
        except Exception:errors.append(str(p.relative_to(root)))
    return dict(notes=notes,errors=errors)

def safe(s):
    return re.sub(r'[\W_]+',' ',s,flags=re.UNICODE).strip()[:42] or 'Note'
def escape(s):
    return re.sub(r'([\\`*_{}\[\]()<>#+.!|~$=^-])',r'\\\1',s.replace('&','&amp;'))
def inside(p,root):return p==root or root in p.parents
def copy(root,dest,items):
    if inside(dest,root) or inside(root,dest):raise ValueError('Choose a separate destination outside the export.')
    import tempfile,base64
    folder=Path(tempfile.mkdtemp(prefix='Apple Notes Picks ',dir=dest))
    done=[];missing=0
    for item in items:
        try:
            p=root/item['path']
            if p.resolve()!=p or not inside(p,root) or not p.is_file():raise ValueError()
            note,r=parse(root,p)
            if note['id']!=item['id']:raise ValueError()
            if r is None:
                target=folder/item['path']
                target.parent.mkdir(parents=True,exist_ok=True)
                raw=p.read_bytes()
                if hashlib.sha256(item['path'].encode()+b'\0'+raw).hexdigest()!=note['id']:raise ValueError()
                with target.open('xb') as f:f.write(raw)
                done.append(note['id'])
                continue
            stem=str(len(done)+1).zfill(3)+' '+safe(note['title'])
            lines=list(map(escape,r.lines))
            for i,(url,label,line) in enumerate(r.assets):
                try:
                    for asset in candidates(root,p,r,i):
                        try:
                            ext=asset[0]
                            content=content_of(asset)
                            break
                        except (ValueError,OSError):continue
                    else:raise ValueError()
                    name=stem+' '+str(i+1)+ext
                    with (folder/name).open('xb') as f:f.write(content)
                    lines[line]='![[%s]]'%name
                except Exception:missing+=1
            if lines and r.lines[0]==note['title'] and not any(a[2]==0 for a in r.assets):lines.pop(0)
            with (folder/(stem+'.md')).open('x',encoding='utf8') as f:
                f.write('# '+escape(note['title'])+'\n\n'+'\n\n'.join(lines)+'\n\n---\nSource · '+escape(note['path'])+'\n')
            done.append(note['id'])
        except Exception:errors.append(item['path'])
    return dict(done=done,missing=missing,folder=str(folder),errors=errors)
errors=[]
if __name__=='__main__':
    try:
        root=Path(sys.argv[1]).resolve(strict=True)
        if sys.argv[2:]==['--preview']:
            print(json.dumps(preview(root,json.load(sys.stdin))))
            sys.exit(0)
        result=scan(root) if len(sys.argv)==2 else copy(root,Path(sys.argv[2]).resolve(strict=True),json.load(sys.stdin))
        print(json.dumps(result,ensure_ascii=False))
    except Exception as e:sys.exit(str(e))
