const fs = require('node:fs');
const vm = require('node:vm');

const htmlPath = 'assets/vero/vero-basic-radio.html';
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

const formatterStart = html.indexOf('function fmt(n){');
const formatterEnd = html.indexOf('\\nfunction updateRadio', formatterStart);
if (formatterStart < 0 || formatterEnd < 0) {
  throw new Error('Could not locate the VERO frequency formatter');
}
const formatterSource = html.slice(formatterStart, formatterEnd);
const formatFrequency = vm.runInNewContext('(' + formatterSource + ')');
const frequencyCases = [
  [146.00625, '146.00625'],
  [146.006, '146.006'],
  [146.01, '146.010'],
  [146, '146.000'],
];
for (const [input, expected] of frequencyCases) {
  const actual = formatFrequency(input);
  if (actual !== expected) {
    throw new Error(
      'Frequency formatting mismatch for ' + input +
      ': expected ' + expected + ', got ' + actual,
    );
  }
}

console.log(
  'Validated JavaScript syntax in ' + scripts.length +
  ' inline VERO Plus script blocks and 6.25 kHz frequency precision.',
);
