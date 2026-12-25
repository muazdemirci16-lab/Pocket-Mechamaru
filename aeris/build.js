// Packt das ganze Spiel samt three.js, Texturen und Modellen in eine einzige Datei: ../aeris.html
import { build } from 'esbuild';
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
const ez = { name: 'ez', setup(b) { b.onResolve({ filter: /^\.\/textures$/ }, () => ({ path: resolve('ez-texturen.js') })) } };
const r = await build({ entryPoints: ['spiel.js'], bundle: true, minify: true, write: false, format: 'iife', target: 'safari15', legalComments: 'inline', plugins: [ez], loader: { '.jpg': 'dataurl', '.webp': 'dataurl', '.glb': 'dataurl' } });
const js = r.outputFiles[0].text.replaceAll('</script', '<\\/script');
writeFileSync('../aeris.html', readFileSync('seite.html', 'utf8').replaceAll('/*LOGO*/', 'data:image/png;base64,' + readFileSync('logo.png', 'base64')).replace('/*SPIEL*/', () => js));
console.log('aeris.html', Math.round(js.length / 1024) + ' KB');
