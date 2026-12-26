"""Read single files out of the 100STYLE zip on Zenodo with HTTP range requests (the zip is 1.5 GB).

usage: python fetch_100style_zip.py list <outfile>
       python fetch_100style_zip.py <outdir> 100STYLE/Neutral/Neutral_FR.bvh [...]
"""
URL = "https://zenodo.org/api/records/8127870/files/100STYLE.zip/content"
import sys, io, zipfile, urllib.request
class R(io.RawIOBase):
    def __init__(s,u):
        s.u=u; s.p=0
        rq=urllib.request.Request(u,method='HEAD'); 
        s.n=int(urllib.request.urlopen(rq).headers['Content-Length'])
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.p
    def seek(s,o,w=0):
        s.p = o if w==0 else (s.p+o if w==1 else s.n+o); return s.p
    def readinto(s,b):
        if s.p>=s.n: return 0
        e=min(s.n,s.p+len(b))-1
        rq=urllib.request.Request(s.u,headers={'Range':f'bytes={s.p}-{e}'})
        d=urllib.request.urlopen(rq).read(); b[:len(d)]=d; s.p+=len(d); return len(d)
z=zipfile.ZipFile(io.BufferedReader(R(URL),buffer_size=1<<20))
if sys.argv[1]=='list':
    open(sys.argv[2],'w').write('\n'.join(f'{i.filename} {i.file_size}' for i in z.infolist()))
else:
    for name in sys.argv[2:]:
        z.extract(name,sys.argv[1]); print('ok',name)
