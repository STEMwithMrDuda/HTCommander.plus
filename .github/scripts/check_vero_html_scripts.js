const fs = require('node:fs');
const vm = require('node:vm');

const htmlPath = 'src/assets/vero/vero-basic-radio.html';
const html = fs.readFileSync(htmlPath, 'utf8');
const scripts = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)];

if (scripts.length === 0) {
  throw new Error('No inline scripts found in ' + htmlPath);
}

for (let index = 0; index < scripts.length; index++) {
  const source = scripts[index][1];
  if (!source.trim()) continue;
  new vm.Script(source, {
    filename: htmlPath + '#inline-script-' + (index + 1),
  });
}

console.log(
  'Validated JavaScript syntax in ' + scripts.length +
  ' inline VERO Plus script blocks.',
);
