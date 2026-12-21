local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, raises = helpers.equal, helpers.raises

document.stub()
local slots = loader.common('slots')

local cases = {}

local DEFAULTS = {
  header = { left = 'title', centre = '', right = 'chapter' },
  footer = { left = 'author', centre = 'rights', right = { 'page', 'logo' } },
}

cases['slots-furniture-defaults-and-user'] = function()
  local ctx = helpers.ctx()
  local furniture = slots.furniture({ footer = { center = 'Draft', right = '' } }, DEFAULTS, ctx)
  equal(furniture.header.left.kind, 'field', 'default field')
  equal(furniture.footer.centre.kind, 'text', 'center alias, text')
  equal(furniture.footer.right.kind, 'empty', 'user empties a slot')
  equal(slots.page_line(furniture), true, 'page on its own line')
end

cases['slots-furniture-errors'] = function()
  local ctx = helpers.ctx()
  raises(function() slots.furniture({ footer = { middle = 'x' } }, DEFAULTS, ctx) end, 'unknown slot "footer.middle"', 'slot')
  raises(function() slots.furniture({ footer = { centre = 'a', center = 'b' } }, DEFAULTS, ctx) end, 'keep one', 'alias twice')
  raises(function() slots.furniture({ header = { left = { 'title', 'nope' } } }, DEFAULTS, ctx) end,
    'unknown field "nope" in the slot list header.left', 'field')
end

cases['slots-resolve-fields'] = function()
  local meta = {
    title = pandoc.Inlines('Report'),
    ['by-author'] = { { name = { literal = 'Ana' } }, { name = { literal = 'Bo' } }, { name = { literal = 'Cy' } } },
    version = '1.0',
    copyright = { holder = 'Ana', year = '2026' },
    license = 'CC BY 4.0',
  }
  local function text(value, settings)
    return pandoc.utils.stringify(slots.resolve({ kind = 'field', value = value }, meta, settings))
  end
  equal(text('title'), 'Report', 'title')
  equal(text('author', { et_al = 'et al.' }), 'Ana et al.', 'et al.')
  equal(text('rights'), '1.0 · © 2026 Ana · CC BY 4.0', 'rights')
  equal(text('speaker', { event = 'Conf' }), 'Ana et al. · Conf', 'speaker')
  equal(text('session', { session = 'Session 2' }), 'Session 2', 'session')
  equal(text('chapter', { format = 'html' }), '', 'chapter outside Typst')
  local page = slots.resolve({ kind = 'field', value = 'page' }, meta, { format = 'typst' })
  equal(page[1].text, '#kit-page-number()', 'page in Typst')
  local logo = slots.resolve({ kind = 'field', value = 'logo' }, meta, { format = 'typst', logo = '(..args) => none' })
  equal(
    logo[1].text,
    '#h(0.75em, weak: true)#box(((..args) => none)(height: 12pt))#h(0.75em, weak: true)',
    'logo in Typst, with a gap on each side'
  )
  local joined = slots.resolve({ kind = 'fields', value = { 'title', 'date' } }, meta, {})
  equal(pandoc.utils.stringify(joined), 'Report', 'empty field skipped')
end

cases['slots-copyright-licence'] = function()
  local copyright, licence = slots.copyright_licence({ copyright = { statement = 'Mine' }, license = { type = 'MIT' } })
  equal(pandoc.utils.stringify(copyright), 'Mine', 'statement')
  equal(pandoc.utils.stringify(licence), 'MIT', 'type')
  equal(#slots.rights({}), 0, 'no rights')
end

return cases
