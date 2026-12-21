local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local deck = loader.common('deck')

local LABELS = {
  ['kit-author-orcid-profile'] = 'ORCID profile for {name}',
  ['kit-author-corresponding'] = 'Corresponding author',
  ['kit-author-equal'] = 'Equal contribution',
  ['kit-author-deceased'] = 'Deceased',
}

local cases = {}

cases['deck-add-state-once'] = function()
  local attr = pandoc.Attr('', {}, { ['data-state'] = 'one' })
  deck.add_state(attr, 'two one three')
  equal(attr.attributes['data-state'], 'one two three', 'states in order, once each')
end

cases['deck-merge-state'] = function()
  local attr = pandoc.Attr('', {}, { state = 'own', ['data-state'] = 'added' })
  deck.merge_state(attr)
  equal(attr.attributes.state, nil, 'state removed')
  equal(attr.attributes['data-state'], 'own added', 'author state first')
end

cases['deck-merge-state-none'] = function()
  local attr = pandoc.Attr('', {}, { ['data-state'] = 'added' })
  deck.merge_state(attr)
  equal(attr.attributes['data-state'], 'added', 'unchanged')
end

cases['deck-extend-attr-keeps-author-background'] = function()
  local attr = pandoc.Attr('', { 'a' }, { ['background-image'] = 'x.png', state = 'own' })
  deck.extend_attr(attr, { 'a', 'b' }, { ['background-color'] = '#000', ['data-state'] = 'kit-dark', ['data-footer'] = 'false' })
  equal(#attr.classes, 2, 'class added once')
  equal(attr.attributes['background-color'], nil, 'author background wins')
  equal(attr.attributes['data-footer'], 'false', 'other attribute set')
  equal(attr.attributes['data-state'], 'own kit-dark', 'states merged')
end

cases['deck-is-section'] = function()
  equal(deck.is_section(pandoc.Header(1, 'A'), 2), true, 'level 1 with slide level 2')
  equal(deck.is_section(pandoc.Header(1, 'A'), 1), false, 'level 1 with slide level 1')
  equal(deck.is_section(pandoc.Header(2, 'A'), 2), false, 'level 2')
end

cases['deck-section-number'] = function()
  equal(deck.section_number(3), '3', 'decimal default')
  equal(deck.section_number(3, { style = 'padded' }), '03', 'padded')
  equal(deck.section_number(3, { show = false }), nil, 'hidden')
  raises(function() deck.section_number(3, { style = 'roman' }) end, 'unknown section number style "roman"', 'bad style')
end

cases['deck-long-title'] = function()
  equal(deck.long_title(string.rep('a', 48)), nil, 'title at the limit')
  equal(deck.long_title(string.rep('a', 49)), deck.LONG_CLASS, 'long title')
  equal(deck.long_title(pandoc.Inlines(string.rep('é', 33)), { kind = 'section' }), deck.LONG_CLASS, 'section counts characters')
  equal(deck.long_title(string.rep('a', 20), { limit = 10 }), deck.LONG_CLASS, 'own limit')
  equal(deck.long_title(nil), nil, 'no title')
end

cases['deck-section-slide-ground'] = function()
  local header = pandoc.Header(1, 'Part', { id = 'part', state = 'own' })
  local blocks = deck.section_slide(header, 2, { background = 'ground', number = { style = 'padded' } })
  equal(#blocks, 2, 'heading and number')
  local classes = table.concat(header.classes, ' ')
  contains(classes, 'kit-section', 'section class')
  contains(classes, 'kit-ground', 'ground class')
  contains(classes, 'has-dark-background', 'dark background')
  equal(header.attributes['data-state'], 'own kit-dark', 'state')
  equal(pandoc.utils.stringify(blocks[2]), '02', 'number')
end

cases['deck-section-slide-flat-unnumbered'] = function()
  local header = pandoc.Header(1, 'Part', { class = 'unnumbered' })
  local blocks = deck.section_slide(header, 1, {})
  equal(#blocks, 1, 'no number')
  equal(header.classes:includes('kit-flat'), true, 'flat default')
  equal(header.classes:includes('has-dark-background'), false, 'light flat')
end

cases['deck-dark-slide'] = function()
  local attr = pandoc.Attr('', { 'dark' }, {})
  deck.dark_slide(attr, { paper = '#111111' })
  equal(attr.classes:includes('has-dark-background'), true, 'dark background class')
  equal(attr.attributes['background-color'], '#111111', 'paper')
  equal(attr.attributes['data-state'], 'kit-dark', 'state')
end

cases['deck-extend-attr-order'] = function()
  local attr = pandoc.Attr('', {}, {})
  deck.extend_attr(attr, {}, { ['data-state'] = 'one', ['data-b'] = 'b', ['background-color'] = '#111111', ['data-a'] = 'a' })
  local keys = {}
  for key in pairs(attr.attributes) do
    keys[#keys + 1] = key
  end
  equal(table.concat(keys, ' '), 'background-color data-a data-b data-state', 'attributes in name order')
end

local function render(inlines)
  return pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'html', { wrap_text = 'none' })
end

cases['deck-footer-slots'] = function()
  local furniture = { footer = {
    left = { kind = 'field', value = 'title' },
    centre = { kind = 'empty' },
    right = { kind = 'fields', value = { 'rights', 'page', 'logo' } },
  } }
  local resolve = function(slot) return pandoc.Inlines(slot.value == 'title' and 'Deck' or 'CC BY') end
  local inlines, page = deck.footer(furniture, '<img class="kit-logo-light">', { resolve = resolve })
  local html = render(inlines)
  equal(page, true, 'right slot names page')
  contains(html, '<span class="kit-slot kit-slot-left">Deck</span>', 'left')
  contains(html, '<span class="kit-slot kit-slot-centre"></span>', 'empty centre')
  contains(html, 'class="kit-slot kit-slot-right kit-slot-split kit-slot-page"><span class="kit-slot-text">CC BY</span> <span class="kit-footer-logo"><img', 'right with page room, the text apart from the logo')
end

cases['deck-footer-own-text-number-off'] = function()
  local furniture = { footer = {
    left = { kind = 'empty' },
    centre = { kind = 'text', value = pandoc.Inlines('Default') },
    right = { kind = 'field', value = 'page' },
  } }
  local inlines = deck.footer(furniture, nil, {
    resolve = function() return pandoc.Inlines({}) end,
    own = pandoc.Inlines('Own'),
    number = false,
  })
  local html = render(inlines)
  contains(html, '<span class="kit-slot kit-slot-centre">Own</span>', 'own text in the centre')
  contains(html, '<span class="kit-slot kit-slot-right"></span>', 'no page room when the number is off')
end

cases['deck-footer-needs-resolve'] = function()
  raises(function() deck.footer({ footer = {} }, nil, {}) end, 'give settings.resolve', 'no resolver')
end

cases['deck-title-slide-ground-compact'] = function()
  local ctx = helpers.ctx(LABELS)
  local meta = { title = pandoc.MetaInlines(pandoc.Inlines(string.rep('Long title ', 6))) }
  deck.title_slide(meta, {
    background = 'ground',
    authors = 'compact',
    kicker = 'Event',
    rights = pandoc.Inlines('CC BY'),
    people = { {
      name = 'Ana', orcid = '0000-0002-0000-0000', degrees = 'PhD',
      affiliations = { { name = 'One' }, { name = 'Two' } }, marks = { corresponding = true },
    } },
  }, ctx)
  local data = meta['kit-title-slide']
  equal(data.ground, true, 'ground switch')
  equal(data.full, false, 'compact switch')
  equal(data.long, true, 'long title')
  equal(pandoc.utils.stringify(data.kicker), 'Event', 'kicker')
  equal(#data.people[1].affiliations, 1, 'first affiliation only')
  equal(data.people[1].orcid, nil, 'no ORCID in compact')
  equal(meta['title-slide-attributes']['data-state'], 'kit-bare kit-dark', 'bare and dark state')
  equal(meta['title-slide-attributes']['data-footer'], 'false', 'no footer')
end

cases['deck-title-slide-flat-full'] = function()
  local ctx = helpers.ctx(LABELS)
  local meta = {
    title = pandoc.MetaInlines(pandoc.Inlines('Short')),
    ['title-slide-attributes'] = { ['data-state'] = pandoc.MetaString('own') },
  }
  deck.title_slide(meta, {
    people = { {
      name = 'Ana', orcid = '0000-0002-0000-0000', email = 'a@b.c',
      affiliations = { { name = 'One', url = 'https://one.example' }, { name = 'Two' } }, marks = { corresponding = true, equal = true },
    } },
  }, ctx)
  local data = meta['kit-title-slide']
  equal(pandoc.utils.stringify(data.background), 'flat', 'flat default')
  equal(data.full, true, 'full default')
  equal(data.long, false, 'short title')
  equal(#data.people[1].affiliations, 2, 'every affiliation')
  equal(pandoc.utils.stringify(data.people[1].affiliations[1].name), 'One', 'affiliation name')
  equal(pandoc.write(pandoc.Pandoc({ pandoc.Plain(data.people[1].affiliations[1].url) }), 'html'), 'https://one.example', 'affiliation link')
  equal(data.people[1].affiliations[2].url, nil, 'no link')
  equal(pandoc.write(pandoc.Pandoc({ pandoc.Plain(data.people[1]['orcid-label']) }), 'html'), 'ORCID profile for Ana', 'ORCID label')
  equal(#data.people[1].marks, 2, 'marks')
  equal(meta['title-slide-attributes']['data-state'], 'own kit-bare', 'author state kept, no dark state')
end

cases['deck-title-slide-attributes-escaped'] = function()
  local ctx = helpers.ctx(LABELS)
  local meta = { title = pandoc.MetaInlines(pandoc.Inlines('Short')) }
  deck.title_slide(meta, {
    people = { {
      name = 'Ana "Nan"', photo = 'a.png', photo_alt = 'x" onerror="alert(1)', orcid = '0000-0002-0000-0000',
      url = 'https://a.example/?q="x"', email = 'a@b.c',
      affiliations = { { name = 'One', url = 'https://one.example/"' } },
    } },
  }, ctx)
  local person = meta['kit-title-slide'].people[1]
  local function html_of(value)
    return pandoc.write(pandoc.Pandoc({ pandoc.Plain(value) }), 'html')
  end
  equal(html_of(person['photo-alt']), 'x&quot; onerror=&quot;alert(1)', 'photo alt escaped')
  equal(html_of(person.url), 'https://a.example/?q=&quot;x&quot;', 'author link escaped')
  equal(html_of(person.affiliations[1].url), 'https://one.example/&quot;', 'affiliation link escaped')
  equal(html_of(person['orcid-label']), 'ORCID profile for Ana &quot;Nan&quot;', 'ORCID label escaped')
end

cases['deck-title-slide-bad-background'] = function()
  local ctx = helpers.ctx(LABELS)
  raises(function() deck.title_slide({}, { background = 'stripes' }, ctx) end,
    '[test] unknown title slide background "stripes"; use flat, ground.', 'bad background')
end

return cases
