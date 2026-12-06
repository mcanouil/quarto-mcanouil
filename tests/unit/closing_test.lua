local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

document.stub()
local closing = loader.common('closing')

local cases = {}

local META = {
  copyright = 'Ana 2026',
  license = 'CC BY 4.0',
  ['by-author'] = {
    { name = { literal = 'Ana' }, email = 'ana@example.org' },
    { name = { literal = 'Bo' } },
  },
}

cases['closing-model-defaults'] = function()
  local ctx = helpers.ctx(document.LABELS)
  equal(closing.model(META, nil, ctx), nil, 'no closing')
  local model = closing.model(META, true, ctx)
  equal(pandoc.utils.stringify(model.title), 'Thank you', 'title label')
  equal(#model.contacts, 1, 'contacts with an email')
  equal(pandoc.utils.stringify(model.rights), 'Ana 2026 CC BY 4.0', 'rights')
end

cases['closing-model-link-inlines'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local link = pandoc.Inlines({ pandoc.Link('Site', 'https://example.org') })
  local model = closing.model(META, { links = link }, ctx)
  equal(#model.links, 1, 'one link from inlines')
  equal(model.links[1][1].t, 'Link', 'the link inline')
end

cases['closing-model-options'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local model = closing.model(META, {
    title = 'Bye', text = 'Some *text*.', links = { '[Site](https://example.org)' }, licence = false, contacts = false,
  }, ctx)
  equal(pandoc.utils.stringify(model.title), 'Bye', 'title')
  equal(model.content[1].t, 'Para', 'content blocks')
  equal(model.links[1][1].t, 'Link', 'link kept')
  equal(model.licence, nil, 'licence off')
  equal(#model.contacts, 0, 'contacts off')
end

cases['closing-model-errors'] = function()
  local ctx = helpers.ctx(document.LABELS)
  raises(function() closing.model(META, { text = 'a', file = 'b' }, ctx) end, '`text` and `file` are both set', 'both')
  raises(function() closing.model(META, { rights = 'yes' }, ctx) end, 'accepts only true or false', 'switch')
  raises(function() closing.model(META, { colour = 'red' }, ctx) end, 'unknown key `colour`', 'key')
  raises(function() closing.model(META, { file = '/nowhere.md' }, ctx) end, 'does not exist', 'file')
end

cases['closing-html-and-deck'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local model = closing.model(META, { links = { 'One' } }, ctx)
  local html = pandoc.write(pandoc.Pandoc({ closing.html(model) }), 'html')
  contains(html, '<ul role="list">', 'list role')
  contains(html, 'kit-closing-copyright', 'copyright part')
  local deck = closing.deck(model, { classes = { 'dark' } })
  equal(deck[1].classes:includes('dark'), true, 'slide class')
end

cases['closing-typst'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local model = closing.model(META, { text = 'Body.' }, ctx)
  local typst = pandoc.write(pandoc.Pandoc(closing.typst(model, ctx)), 'typst')
  contains(typst, '#kit-closing-data.update((title: [Thank you], content: [', 'state update')
  contains(typst, '"email": "ana@example.org"', 'contacts')
  contains(typst, '"contact": "Contact"', 'labels')
end

return cases
