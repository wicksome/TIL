// Render [plantuml] and [mermaid] blocks as SVG images served by Kroki.
// The diagram source is deflate-compressed and base64url-encoded into the
// image URL at build time, so no diagram tooling is needed in CI and no
// client-side JavaScript is required to view the result.
const zlib = require('node:zlib')

function krokiUrl (type, source) {
  const encoded = zlib.deflateSync(Buffer.from(source, 'utf8'), { level: 9 })
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
  return `https://kroki.io/${type}/svg/${encoded}`
}

function escapeHtml (s) {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
}

function registerDiagram (registry, name, type) {
  registry.block(name, function () {
    const self = this
    self.onContext(['literal', 'listing', 'paragraph'])
    self.process(function (parent, reader, attrs) {
      let source = reader.getLines().join('\n').trim()
      if (type === 'plantuml' && !source.includes('@start')) {
        source = `@startuml\n${source}\n@enduml`
      }
      const title = attrs.title ? `<div class="title">${escapeHtml(attrs.title)}</div>` : ''
      const html = `<div class="diagramblock ${type}">${title}<div class="content">` +
        `<img src="${krokiUrl(type, source)}" alt="${type} diagram" loading="lazy">` +
        `</div></div>`
      return self.createPassBlock(parent, html, attrs)
    })
  })
}

module.exports.register = function (registry) {
  registerDiagram(registry, 'plantuml', 'plantuml')
  registerDiagram(registry, 'puml', 'plantuml')
  registerDiagram(registry, 'mermaid', 'mermaid')
}
