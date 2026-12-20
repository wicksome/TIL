// Render diagram blocks ([plantuml], [puml], [ditaa], [mermaid], and the
// common [plnatuml] typo) as SVG images served by Kroki. The diagram source
// is deflate-compressed and base64url-encoded into the image URL at build
// time, so no diagram tooling is needed in CI and no client-side JavaScript
// is required to view the result.
//
// Ditaa note: Kroki's plantuml endpoint returns an empty SVG for
// "@startuml\nditaa\n..." sources, so ditaa content (whether written as a
// [ditaa] block or inside @startuml) is sent to Kroki's ditaa endpoint with
// the @startuml/ditaa/@enduml wrapper stripped.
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

// Returns { type, source } ready for Kroki.
function normalize (type, source) {
  const ditaaWrapper = source.match(/^@start\w*[^\n]*\n\s*ditaa[^\n]*\n([\s\S]*?)\n?\s*@end\w*\s*$/)
  if (type === 'ditaa' || ditaaWrapper) {
    return { type: 'ditaa', source: ditaaWrapper ? ditaaWrapper[1] : source }
  }
  if (type === 'plantuml' && !source.includes('@start')) {
    source = `@startuml\n${source}\n@enduml`
  }
  return { type, source }
}

function registerDiagram (registry, name, type) {
  registry.block(name, function () {
    const self = this
    self.onContext(['literal', 'listing', 'paragraph'])
    self.process(function (parent, reader, attrs) {
      const raw = reader.getLines().join('\n').trim()
      const { type: krokiType, source } = normalize(type, raw)
      const title = attrs.title ? `<div class="title">${escapeHtml(attrs.title)}</div>` : ''
      const html = `<div class="diagramblock ${krokiType}">${title}<div class="content">` +
        `<img src="${krokiUrl(krokiType, source)}" alt="${krokiType} diagram" loading="lazy">` +
        `</div></div>`
      return self.createPassBlock(parent, html, attrs)
    })
  })
}

module.exports.register = function (registry) {
  registerDiagram(registry, 'plantuml', 'plantuml')
  registerDiagram(registry, 'puml', 'plantuml')
  registerDiagram(registry, 'plnatuml', 'plantuml')
  registerDiagram(registry, 'ditaa', 'ditaa')
  registerDiagram(registry, 'mermaid', 'mermaid')
}
