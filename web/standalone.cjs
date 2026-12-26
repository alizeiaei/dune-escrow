// Bundle the same client component for local file:// demos using Next's pinned toolchain.
const fs = require('node:fs')
const path = require('node:path')
const { webpack } = require('next/dist/compiled/webpack/webpack')
const babel = require('next/dist/compiled/babel/core')
const react = require('next/dist/compiled/babel/preset-react').default
const output = path.join(__dirname, 'out')
const entry = path.join(__dirname, 'app', '.standalone-entry.js')
const read = file => fs.readFileSync(path.join(__dirname, file), 'utf8')
const source = read('app/page.jsx') + `
  import { createRoot } from 'react-dom/client'
  createRoot(document.getElementById('root')).render(<App />)
`
const {code} = babel.transformSync(source, {
  presets: [[react, {runtime:'automatic'}]], configFile:false, babelrc:false
})
fs.writeFileSync(entry, code, {flag: 'wx'})
process.on('exit', () => fs.rmSync(entry,{force:true}))
webpack({
  entry, mode:'production', devtool:false,
  output:{path:output, filename:'demo.js'},
  optimization:{minimize:false},
  cache:false
}, (error, stats) => {
  if (error) throw error
  if (stats.hasErrors()) throw new Error(stats.toString({all:false, errors:true}))
  const script = read('out/demo.js').replace(/<\/script/gi,'<\\/script')
  const licenses = ['react','react-dom','scheduler','lucide-react']
    .map(name => name + '\n' + read('node_modules/'+name+'/LICENSE')).join('\n')
  const html = `<!doctype html><html lang="en"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Dune Escrow · Interactive demo</title><style>${read('app/style.css')}</style>
    </head><body><div id="root"></div><noscript>Enable JavaScript for the local demo.</noscript>
    <script>${script}</script><!--\n${licenses.replaceAll('--','—')}\n--></body></html>`
  fs.writeFileSync(path.join(output,'Dune-Escrow.html'),html)
  console.log('Built out/Dune-Escrow.html')
})
