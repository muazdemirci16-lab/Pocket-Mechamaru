#!/usr/bin/env python3
"""Baut die iPad-App (Inkhead.swiftpm/Web) aus inkhead3d.html: three.js und Schriften lokal, ohne Internet."""
import re, os, urllib.request, shutil, sys
root=os.path.dirname(os.path.abspath(__file__)); web=os.path.join(root,'Inkhead.swiftpm','Web')
os.makedirs(os.path.join(web,'fonts'),exist_ok=True)
three=sys.argv[1] if len(sys.argv)>1 else None
dst=os.path.join(web,'three.module.js')
if three: shutil.copy(three,dst)
elif not os.path.exists(dst): urllib.request.urlretrieve('https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js',dst)
css_p=os.path.join(web,'fonts','fonts.css')
if not os.path.exists(css_p):
    ua={'User-Agent':'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15'}
    css=urllib.request.urlopen(urllib.request.Request('https://fonts.googleapis.com/css2?family=Limelight&family=Yesteryear&family=Bitter:wght@400;700;800&display=swap',headers=ua)).read().decode()
    for i,u in enumerate(dict.fromkeys(re.findall(r'url\((https://[^)]+\.woff2)\)',css))):
        n='f%d.woff2'%i; urllib.request.urlretrieve(u,os.path.join(web,'fonts',n)); css=css.replace(u,n)
    open(css_p,'w').write(css)
s=open(os.path.join(root,'inkhead3d.html')).read()
s=s.replace('https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js','./three.module.js')
s=re.sub(r'<link[^>]*fonts\.googleapis\.com/css2[^>]*>','<link rel="stylesheet" href="./fonts/fonts.css">',s)
s=re.sub(r'<link[^>]*rel="preconnect"[^>]*>','',s)
assert 'googleapis' not in s and 'jsdelivr' not in s, 'externe Links übrig'
open(os.path.join(web,'index.html'),'w').write(s); print('iPad-App aktualisiert:',web)
