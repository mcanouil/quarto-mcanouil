local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, contains = helpers.equal, helpers.contains

document.stub()
local end_matter = loader.common('end-matter')

local cases = {}

local META = {
  title = pandoc.Inlines('A page'),
  funding = {
    {
      statement = pandoc.Inlines('Funded.'),
      awards = { { id = 'G-1', source = { { text = 'Agency' } }, recipient = { { name = { literal = 'Ana' } } } } },
    },
  },
  ['by-author'] = { { name = { literal = 'Ana Author' }, roles = { { role = 'software' } } } },
  citation = { type = 'report', issued = '2026-03-04' },
}

cases['end-matter-funding'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local blocks = end_matter.funding(META, ctx)
  equal(pandoc.utils.stringify(blocks[1]), 'Funded.', 'statement')
  equal(pandoc.utils.stringify(blocks[2]), 'Agency (G-1), awarded to Ana', 'award')
  equal(end_matter.funding({}, ctx), nil, 'no funding')
end

cases['end-matter-citation-item'] = function()
  local item = end_matter.citation_item(META)
  equal(item.title, 'A page', 'title')
  equal(item.type, 'report', 'type')
  equal(item.issued['date-parts'][1][2], 3, 'date')
  equal(item.author[1].literal, 'Ana Author', 'author')
  equal(end_matter.citation_item({}), nil, 'no citation')
end

cases['end-matter-citation-name-inlines'] = function()
  local item = end_matter.citation_item({ citation = { editor = pandoc.Inlines('Ana Editor') } })
  equal(#item.editor, 1, 'one editor from inlines')
  equal(item.editor[1].family, 'Editor', 'editor family')
end

cases['end-matter-order-by-format'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local html = end_matter.blocks(META, 'html', nil, ctx)
  equal(#html, 2, 'no citation in HTML')
  equal(html[1].classes[2], 'kit-funding', 'funding first')
  equal(html[2].classes[2], 'kit-credit', 'credit second')
  equal(html[1].classes:includes('appendix'), true, 'HTML appendix')
  equal(html[1].content[1].level, 2, 'level 2 in HTML')
  local deck = end_matter.blocks(META, 'revealjs', { funding = false }, ctx)
  equal(deck[1].classes[2], 'kit-credit', 'credit in the deck too')
  equal(deck[2].classes[2], 'kit-citation', 'citation last in the deck')
  contains(pandoc.utils.stringify(deck[2]), 'Ana Author. 2026. A Page.', 'citation entry')
end

cases['end-matter-typst-calls'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local typst = end_matter.blocks(META, 'typst', nil, ctx)
  equal(#typst, 4, 'funding, credit, citation state and section')
  equal(typst[1].content[1].level, 1, 'level 1 in Typst')
  contains(typst[2].text, '#kit-credit-table("Author contributions (CRediT)", ("Role", "Ana Author"), (("Software", "Contributed"),), legend: none, framed: false)', 'credit call')
  equal(typst[3].content[1].text, '#kit-citation-data.update((title: "Citation", label: "Cite as:", body: [', 'citation state')
  contains(pandoc.utils.stringify(typst[3]), 'Ana Author. 2026. A Page.', 'citation entry')
  equal(typst[4].text, '#kit-citation-section()', 'section call')
  local framed = end_matter.blocks(META, 'typst', { funding = false, citation_in_template = true }, ctx)
  equal(#framed, 2, 'no section call when the template makes it')
  framed = end_matter.blocks(META, 'typst', { funding = false, citation = false, framed = true }, ctx)
  contains(framed[1].text, '("Role", "AA"), (("Software", "\u{2022}"),), legend: "\u{2022} Contributed", framed: true)', 'framed is compact')
end

cases['end-matter-place-after-refs'] = function()
  local blocks = pandoc.Blocks({ pandoc.Para('a'), pandoc.Div({}, pandoc.Attr('refs')), pandoc.Para('b') })
  local placed = end_matter.place(blocks, pandoc.Blocks({ pandoc.Para('m') }))
  equal(pandoc.utils.stringify(placed[3]), 'm', 'after refs')
  placed = end_matter.place(pandoc.Blocks({ pandoc.Para('a') }), pandoc.Blocks({ pandoc.Para('m') }))
  equal(pandoc.utils.stringify(placed[2]), 'm', 'at the end')
end

return cases
