// Packt das ganze Spiel samt three.js in eine einzige Datei: ../aeris.html
import { build } from 'esbuild';
import { readFileSync, writeFileSync } from 'node:fs';
const r = await build({ entryPoints: ['spiel.js'], bundle: true, minify: true, write: false, format: 'iife', target: 'safari15', legalComments: 'inline' });
const js = r.outputFiles[0].text.replaceAll('</script', '<\\/script');
writeFileSync('../aeris.html', readFileSync('seite.html', 'utf8').replace('/*SPIEL*/', () => js));
console.log('aeris.html', Math.round(js.length / 1024) + ' KB');
