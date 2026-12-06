local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, contains = helpers.equal, helpers.contains

document.stub()
local logo = loader.common('logo')

local cases = {}

cases['logo-from-source-shapes'] = function()
  local found = logo.from_source({ light = 'l.svg', dark = { path = 'd.svg', alt = 'Dark' } }, nil)
  equal(found.light, 'l.svg', 'light')
  equal(found.alt, 'Dark', 'alt of either image')
  found = logo.from_source({ dark = 'd.svg' }, 'Outer')
  equal(found.light, 'd.svg', 'one side fills the other')
  equal(found.alt, 'Outer', 'outer alt, as logo-alt')
  equal(logo.from_source(false, nil), nil, 'false')
end

cases['logo-resolve-warns-without-alt'] = function()
  local ctx, warnings = helpers.ctx()
  local path = document.file('mark.svg', '<svg/>')
  local resolved = logo.resolve({ logo = path }, {}, ctx)
  equal(resolved.light, path, 'path')
  equal(resolved.alt, nil, 'no alt')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], 'the logo "mark.svg" has no alt text', 'warning')
end

cases['logo-resolve-off-and-fallback'] = function()
  local ctx, warnings = helpers.ctx()
  equal(logo.resolve({ logo = false }, { fallback = { light = 'x.svg' } }, ctx), nil, 'logo: false')
  local resolved = logo.resolve({}, { fallback = { light = 'l.svg', dark = 'd.svg' }, dark_only = true }, ctx)
  equal(resolved.light, 'd.svg', 'dark only')
  equal(#warnings, 0, 'fallback never warns')
end

cases['logo-resolve-brand'] = function()
  document.stub({ ['light-medium'] = { path = '/abs/brand.png', alt = 'Brand' } })
  local ctx, warnings = helpers.ctx()
  local resolved = logo.resolve({}, {}, ctx)
  equal(resolved.light, '/abs/brand.png', 'brand logo')
  equal(resolved.alt, 'Brand', 'brand alt')
  equal(#warnings, 0, 'no warning')
  equal(logo.resolve({ logo = 'small' }, {}, ctx), nil, 'unknown brand size')
  contains(warnings[1], 'names a size of the brand logo', 'size warning')
  document.stub()
end

cases['logo-images-html'] = function()
  local path = document.file('mark.svg', '<svg/>')
  local html = logo.images_html({ light = path, dark = path, alt = 'A "b"' }, { light = 'l', dark = 'd' })
  equal(select(2, html:gsub('<img ', '')), 1, 'one image for one file')
  equal(html:find('class=', 1, true), nil, 'no scheme class on the shared image')
  contains(html, 'alt="A &quot;b&quot;"', 'escaped alt')
  contains(html, 'data:image/svg+xml;base64,', 'data URI')
end

cases['logo-images-html-two-files'] = function()
  local light = document.file('light.svg', '<svg/>')
  local dark = document.file('dark.svg', '<svg/>')
  local html = logo.images_html({ light = light, dark = dark, alt = 'Mark' }, { light = 'l', dark = 'd' })
  equal(select(2, html:gsub('<img ', '')), 2, 'one image per scheme')
  contains(html, '<img class="l" ', 'light class')
  contains(html, '<img class="d" ', 'dark class')
end

cases['logo-typst-artefact'] = function()
  local path = document.file('mark.svg', 'AB')
  local code = logo.typst({ light = path, dark = path })
  contains(code, 'pdf.artifact(image(bytes((65,66,)), format: "svg", alt: none, ..args))', 'artefact without alt')
  equal(logo.typst({ light = path, dark = path, alt = 'Mark' }):find('pdf.artifact', 1, true), nil, 'no artefact with alt')
end

return cases
