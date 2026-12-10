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

# ---- Web-App für GitHub Pages (docs/): Vollbild vom Home-Bildschirm, Cover als Symbol, offline ----
from PIL import Image
docs=os.path.join(root,'docs'); os.makedirs(os.path.join(docs,'fonts'),exist_ok=True)
for f in os.listdir(os.path.join(web,'fonts')): shutil.copy(os.path.join(web,'fonts',f),os.path.join(docs,'fonts',f))
shutil.copy(dst,os.path.join(docs,'three.module.js'))
cov=Image.open(os.path.join(root,'inkhead-cover.png')).convert('RGB')
for n in (180,192,512): cov.resize((n,n),Image.LANCZOS).save(os.path.join(docs,'icon-%d.png'%n))
open(os.path.join(docs,'manifest.json'),'w').write('''{"name":"Inkhead: Don't Spill the Ink","short_name":"Inkhead","start_url":"./","scope":"./","display":"fullscreen","orientation":"landscape","background_color":"#000000","theme_color":"#000000",
"icons":[{"src":"icon-192.png","sizes":"192x192","type":"image/png"},{"src":"icon-512.png","sizes":"512x512","type":"image/png"}]}''')
files=['./','index.html','three.module.js','manifest.json','icon-180.png','icon-192.png','icon-512.png']+['fonts/'+f for f in sorted(os.listdir(os.path.join(docs,'fonts')))]
import hashlib
ver=hashlib.md5(s.encode()).hexdigest()[:10]
open(os.path.join(docs,'sw.js'),'w').write('''const C='inkhead-%s',F=%r;
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>c.addAll(F)))});
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==C).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{if(e.request.method!=='GET')return;e.respondWith(fetch(e.request).then(r=>{const c=r.clone();caches.open(C).then(x=>x.put(e.request,c));return r}).catch(()=>caches.match(e.request,{ignoreSearch:true})))});
'''%(ver,files))
head='''<link rel="manifest" href="manifest.json">
<link rel="apple-touch-icon" href="icon-180.png">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="Inkhead: Don't Spill the Ink">
<meta name="theme-color" content="#000000">
<script>if('serviceWorker' in navigator)addEventListener('load',()=>navigator.serviceWorker.register('sw.js').catch(()=>{}))</script>
'''
d=s.replace('<title>',head+'<title>',1)
assert d!=s
open(os.path.join(docs,'index.html'),'w').write(d)
open(os.path.join(docs,'.nojekyll'),'w').write('')
print('Web-App aktualisiert:',docs)
