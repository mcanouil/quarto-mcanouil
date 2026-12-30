require('lua-path')

local document = require('document')
local doc_helpers = require('document_helpers')

local cases = {}

local assert_equal = require('helpers').equal

-- Labels read the document language from Quarto, which the unit runner does
-- not have: run a function with an empty language table, so labels are English.
local function in_english(fn)
  local saved = quarto
  quarto = { doc = { language = {} }, metadata = { get = function() return nil end } }
  local ok, err = pcall(fn)
  quarto = saved
  if not ok then
    error(err, 0)
  end
end

local function options(furniture)
  return { extensions = { mcanouil = furniture } }
end

cases['furniture-report-default'] = function()
  local furniture = document.furniture({})
  assert_equal(furniture.header.left.value, 'title', 'header left')
  assert_equal(furniture.header.centre.kind, 'empty', 'header centre')
  assert_equal(furniture.header.right.value, 'chapter', 'header right')
  assert_equal(furniture.footer.left.value, 'author', 'footer left')
  assert_equal(furniture.footer.centre.value, 'rights', 'footer centre')
  assert_equal(furniture.footer.right.value, 'logo', 'footer right')
end

cases['furniture-resolve-et-al'] = function()
  in_english(function()
    local meta = {
      author = pandoc.MetaList({
        pandoc.MetaInlines({ pandoc.Str('Ana') }),
        pandoc.MetaInlines({ pandoc.Str('Ben') }),
        pandoc.MetaInlines({ pandoc.Str('Cleo') }),
      }),
    }
    local inlines = document.resolve_slot({ kind = 'field', value = 'author' }, meta)
    assert_equal(pandoc.utils.stringify(inlines), 'Ana et al.', 'first author and the et al. label')
  end)
end

cases['furniture-resolve-page'] = function()
  in_english(function()
    local inlines = document.resolve_slot({ kind = 'field', value = 'page' }, {}, 'typst')
    assert_equal(inlines[1].format, 'typst', 'raw Typst')
    assert_equal(inlines[1].text, '#kit-page-number()', 'page number call')
  end)
end

local function type_options(values)
  return { extensions = { mcanouil = values } }
end

local function fails_with(meta, format, expected, what)
  local resolved, message = document.resolve(meta, format)
  assert_equal(resolved, nil, what .. ' result')
  assert_equal(message, expected, what .. ' message')
end

cases['resolve-defaults'] = function()
  local resolved = document.resolve({}, 'mcanouil-typst')
  assert_equal(resolved.type, 'report', 'default type')
  assert_equal(resolved.layout, 'compact', 'default layout')
  assert_equal(resolved.kind, nil, 'default kind')
end

cases['resolve-reads-options'] = function()
  local resolved = document.resolve(type_options({ type = 'report', layout = 'compact' }), 'mcanouil-html')
  assert_equal(resolved.type, 'report', 'type')
  assert_equal(resolved.layout, 'compact', 'layout')
end

cases['resolve-full-layout'] = function()
  local resolved = document.resolve(type_options({ type = 'report', layout = 'full' }), 'mcanouil-typst')
  assert_equal(resolved.layout, 'full', 'full layout')
end

cases['resolve-unknown-type'] = function()
  fails_with(
    type_options({ type = 'poster' }), 'mcanouil-typst', 'unknown type "poster"; use article, invoice, letter, memo, report, workshop.', 'unknown type'
  )
end

cases['resolve-unknown-layout'] = function()
  fails_with(
    type_options({ layout = 'wide' }),
    'mcanouil-typst',
    'unknown layout "wide" for type "report"; use compact, full.',
    'unknown layout'
  )
end

cases['resolve-pdf-only-html'] = function()
  for _, name in ipairs({ 'letter', 'invoice' }) do
    local expected = string.format('type "%s" supports mcanouil-typst only, not mcanouil-html.', name)
    fails_with(type_options({ type = name }), 'mcanouil-html', expected, name)
  end
end

cases['resolve-pdf-only-revealjs'] = function()
  fails_with(
    type_options({ type = 'invoice' }),
    'mcanouil-revealjs',
    'type "invoice" supports mcanouil-typst only, not mcanouil-revealjs.',
    'invoice on revealjs'
  )
end

cases['resolve-revealjs-deck'] = function()
  assert_equal(document.resolve({}, 'mcanouil-revealjs').type, 'deck', 'no type')
  assert_equal(document.resolve(type_options({ type = 'report' }), 'mcanouil-revealjs').type, 'deck', 'report type')
  assert_equal(document.resolve(type_options({ type = 'poster' }), 'mcanouil-revealjs').type, 'deck', 'unknown type')
end

cases['resolve-revealjs-workshop'] = function()
  assert_equal(document.resolve(type_options({ type = 'workshop' }), 'mcanouil-revealjs').type, 'workshop', 'workshop')
end

cases['furniture-deck-default'] = function()
  local furniture = document.furniture({}, 'deck')
  assert_equal(furniture.header.left.kind, 'empty', 'header left')
  assert_equal(furniture.footer.left.value, 'title', 'footer left')
  assert_equal(furniture.footer.centre.value, 'speaker', 'footer centre')
  assert_equal(table.concat(furniture.footer.right.value, ','), 'rights,logo,page', 'footer right')
end

cases['slot-speaker-event'] = function()
  in_english(function()
    local meta = {
      author = pandoc.MetaInlines({ pandoc.Str('Ada') }),
      extensions = { mcanouil = { event = pandoc.MetaInlines({ pandoc.Str('useR!'), pandoc.Space(), pandoc.Str('2026') }) } },
    }
    local text = pandoc.utils.stringify(document.resolve_slot({ kind = 'field', value = 'speaker' }, meta))
    assert_equal(text, 'Ada · useR! 2026', 'speaker and event')
    meta.extensions = nil
    assert_equal(pandoc.utils.stringify(document.resolve_slot({ kind = 'field', value = 'speaker' }, meta)), 'Ada', 'speaker only')
  end)
end

cases['resolve-memo-default-kind'] = function()
  local resolved = document.resolve(type_options({ type = 'memo' }), 'mcanouil-typst')
  assert_equal(resolved.type, 'memo', 'memo type')
  assert_equal(resolved.kind, 'note', 'default memo kind')
end

cases['resolve-memo-kind'] = function()
  local resolved = document.resolve(type_options({ type = 'memo', kind = 'minutes' }), 'mcanouil-typst')
  assert_equal(resolved.kind, 'minutes', 'memo kind')
end

cases['resolve-memo-unknown-kind'] = function()
  fails_with(
    type_options({ type = 'memo', kind = 'poster' }),
    'mcanouil-typst',
    'unknown kind "poster" for type "memo"; use agenda, brief, minutes, note.',
    'unknown memo kind'
  )
end

local function memo_meta(fields)
  local memo = {}
  for key, value in pairs(fields) do
    memo[key] = pandoc.MetaInlines({ pandoc.Str(value) })
  end
  return { extensions = { mcanouil = { type = 'memo', memo = memo } } }
end

local function keys(fields)
  local found = {}
  for _, field in ipairs(fields) do
    found[#found + 1] = field.key
  end
  return table.concat(found, ',')
end

cases['memo-fields-note'] = function()
  local fields = document.memo_fields(memo_meta({ to = 'Team', from = 'Ana', date = 'Today' }), 'note')
  assert_equal(keys(fields), 'to,from,date', 'note fields in order')
  assert_equal(pandoc.utils.stringify(fields[2].value), 'Ana', 'from value')
end

cases['memo-fields-missing-left-out'] = function()
  local fields = document.memo_fields(memo_meta({ to = 'Team', date = 'Today' }), 'note')
  assert_equal(keys(fields), 'to,date', 'no empty row for from')
end

cases['memo-fields-ignores-other-kinds'] = function()
  local fields = document.memo_fields(memo_meta({ to = 'Team', place = 'Room 4', present = 'AA' }), 'agenda')
  assert_equal(keys(fields), 'place', 'agenda fields only')
end

cases['memo-fields-date-time-falls-back-to-date'] = function()
  local fields = document.memo_fields(memo_meta({ date = '11 Nov', present = 'AA' }), 'minutes')
  assert_equal(keys(fields), 'date-time,present', 'date-time from date')
  assert_equal(pandoc.utils.stringify(fields[1].value), '11 Nov', 'date-time value')
end

cases['memo-fields-top-level-date'] = function()
  local meta = memo_meta({ to = 'Team' })
  meta.date = pandoc.MetaInlines({ pandoc.Str('2026') })
  assert_equal(keys(document.memo_fields(meta, 'note')), 'to,date', 'document date fills the date field')
end

cases['memo-fields-empty-value-left-out'] = function()
  assert_equal(keys(document.memo_fields(memo_meta({ to = '', from = 'Ana' }), 'note')), 'from', 'empty value')
end

cases['resolve-letter-layout'] = function()
  local resolved = document.resolve(type_options({ type = 'letter' }), 'mcanouil-typst')
  assert_equal(resolved.type, 'letter', 'type')
  assert_equal(resolved.layout, 'standard', 'layout')
end

cases['resolve-invoice-layout'] = function()
  local resolved = document.resolve(type_options({ type = 'invoice' }), 'mcanouil-typst')
  assert_equal(resolved.type, 'invoice', 'type')
  assert_equal(resolved.layout, 'standard', 'layout')
end

local function letter_meta(lang, standard)
  local meta = { extensions = { mcanouil = { type = 'letter', ['letter-standard'] = standard } } }
  meta.lang = lang
  return meta
end

cases['letter-standard-by-language'] = function()
  assert_equal(document.letter_standard(letter_meta('fr')), 'nf', 'fr')
  assert_equal(document.letter_standard(letter_meta('de')), 'din', 'de')
  assert_equal(document.letter_standard(letter_meta('de-AT')), 'din', 'de-AT')
  assert_equal(document.letter_standard(letter_meta('en')), 'nf', 'en')
  assert_equal(document.letter_standard(letter_meta(nil)), 'nf', 'no language')
end

cases['letter-standard-override'] = function()
  assert_equal(document.letter_standard(letter_meta('fr', 'din')), 'din', 'fr with din')
  assert_equal(document.letter_standard(letter_meta('de', 'nf')), 'nf', 'de with nf')
end

cases['letter-standard-unknown'] = function()
  local standard, message = document.letter_standard(letter_meta('fr', 'iso'))
  assert_equal(standard, nil, 'result')
  assert_equal(message, 'unknown letter-standard "iso"; use din, nf.', 'message')
end

cases['furniture-workshop-default'] = function()
  local furniture = document.furniture(options({ type = 'workshop' }))
  assert_equal(furniture.header.left.kind, 'empty', 'header left')
  assert_equal(furniture.footer.left.value, 'event', 'footer left')
  assert_equal(furniture.footer.centre.value, 'session', 'footer centre')
  assert_equal(table.concat(furniture.footer.right.value, ','), 'page,logo', 'footer right: page, then the logo')
end

cases['slot-event-session'] = function()
  in_english(function()
    local meta = options({
      event = pandoc.MetaInlines({ pandoc.Str('Mastering'), pandoc.Space(), pandoc.Str('Quarto') }),
      session = { number = pandoc.MetaString('2'), total = pandoc.MetaString('7') },
    })
    assert_equal(pandoc.utils.stringify(document.resolve_slot({ kind = 'field', value = 'event' }, meta)), 'Mastering Quarto', 'event')
    assert_equal(pandoc.utils.stringify(document.resolve_slot({ kind = 'field', value = 'session' }, meta)), 'Session 2', 'session')
    assert_equal(pandoc.utils.stringify(document.resolve_slot({ kind = 'field', value = 'session' }, {})), '', 'no session')
  end)
end

cases['resolve-workshop-every-format'] = function()
  for _, format in ipairs({ 'mcanouil-html', 'mcanouil-typst', 'mcanouil-revealjs' }) do
    assert_equal(document.resolve(type_options({ type = 'workshop' }), format).type, 'workshop', format)
  end
end

cases['fallback-title'] = function()
  in_english(function()
    assert_equal(document.fallback_title({ subject = 'Training proposal' }, 'letter'), 'Training proposal', 'letter subject')
    assert_equal(document.fallback_title({}, 'letter'), nil, 'letter with no subject')
    assert_equal(document.fallback_title({ invoice = { number = '2026-014' } }, 'invoice'), 'Invoice 2026-014', 'invoice number')
    assert_equal(document.fallback_title({}, 'invoice'), 'Invoice', 'invoice with no number')
    assert_equal(document.fallback_title({ subject = 'A subject' }, 'article'), nil, 'article')
  end)
end

cases['deliver-strings-escaped'] = function()
  local function literal(value)
    return value[1].text
  end
  local letter = { ['signature-image'] = pandoc.Inlines('sig"n\\a.svg') }
  document.deliver_strings(letter, 'letter')
  assert_equal(literal(letter['mcanouil-letter-strings']['signature-image']), '"sig\\"n\\\\a.svg"', 'letter signature-image')
  local invoice = {
    sender = { email = pandoc.Inlines('a"b@example.org') },
    invoice = { penalty = pandoc.Inlines('40 "flat"'), items = { { description = pandoc.Inlines('Book'), vat = pandoc.Inlines('5\\5') } } },
  }
  document.deliver_strings(invoice, 'invoice')
  local strings = invoice['mcanouil-invoice-strings']
  assert_equal(literal(strings.email), '"a\\"b@example.org"', 'invoice email')
  assert_equal(literal(strings.penalty), '"40 \\"flat\\""', 'invoice penalty')
  assert_equal(literal(strings.issued), '""', 'invoice issued, unset')
  local item = invoice['mcanouil-invoice-items'][1]
  assert_equal(literal(item.vat), '"5\\\\5"', 'invoice item vat')
  assert_equal(item.quantity, nil, 'invoice item quantity, unset')
  assert_equal(pandoc.utils.stringify(item.description), 'Book', 'invoice item description')
end

local function str(text)
  return pandoc.MetaInlines({ pandoc.Str(text) })
end

cases['furniture-slot-list'] = function()
  local list = pandoc.MetaList({ str('page'), str('logo') })
  local furniture = document.furniture(options({ footer = { right = list } }))
  assert_equal(furniture.footer.right.kind, 'fields', 'a list is a list of fields')
  assert_equal(table.concat(furniture.footer.right.value, ','), 'page,logo', 'fields in order')
end

cases['resolve-slot-fields'] = function()
  in_english(function()
    local inlines = document.resolve_slot({ kind = 'fields', value = { 'page', 'logo' } }, {}, 'typst')
    assert_equal(#inlines, 3, 'two calls and a space')
    assert_equal(inlines[1].text, '#kit-page-number()', 'page first')
    assert_equal(inlines[3].text, '#h(0.75em, weak: true)#box((mc-logo)(height: 12pt))#h(0.75em, weak: true)', 'logo last')
  end)
end

cases['resolve-slot-fields-drops-empty'] = function()
  in_english(function()
    local inlines = document.resolve_slot({ kind = 'fields', value = { 'rights', 'page' } }, {}, 'typst')
    assert_equal(#inlines, 1, 'empty rights leaves no space')
  end)
end

cases['resolve-slot-rights'] = function()
  in_english(function()
    local inlines = document.resolve_slot({ kind = 'field', value = 'rights' }, { license = str('CC0') })
    assert_equal(pandoc.utils.stringify(inlines), 'CC0', 'rights field')
  end)
end

local function has(text, part, what)
  if not text:find(part, 1, true) then
    error(string.format('%s: expected "%s" in "%s"', what, part, text), 2)
  end
end

cases['typst-authors-title-block-shape'] = function()
  in_english(function()
    local lab = { name = 'Lab', address = '1 Rue Test', city = 'Lille', postal_code = '59000', number = 1 }
    local code = document.typst_authors({
      {
        name = 'Ana', degrees = 'PhD', orcid = '0000-0001', email = 'a@example.org', affiliations = { lab },
        marks = { corresponding = true, equal = false, deceased = false }, roles = { { term = 'software', degree = 'lead' } },
      },
      { name = 'Bo', affiliations = { lab }, marks = { corresponding = false, equal = true, deceased = false }, roles = {} },
    })
    has(code, '"affiliations": (("name": "Lab, 1 Rue Test, Lille, 59000", "department": none, "city": none, "country": none, "url": none, "number": 1),)', 'affiliation line with the postal address as its name')
    has(code, '"degrees": "PhD"', 'degrees')
    has(code, '"name": "Bo", "orcid": none, "email": none', 'no ORCID, no email')
    has(code, '"marks": ("corresponding": none, "equal": "Equal contribution", "deceased": none)', 'equal mark')
    has(code, '"roles": (("term": "software", "degree": "lead"),)', 'roles with their degree')
    assert_equal(lab.name, 'Lab', 'the affiliation of the author is left as it is')
  end)
end

cases['typst-authors-affiliation-url'] = function()
  in_english(function()
    local lab = { name = 'Lab', url = 'https://lab.example.org', number = 1 }
    local code = document.typst_authors({
      { name = 'Ana', affiliations = { lab }, marks = {}, roles = {} },
    })
    has(code, '"url": "https://lab.example.org", "number": 1', 'the link of the affiliation')
  end)
end

cases['deliver-logo-url'] = function()
  in_english(function()
    local warnings = {}
    quarto.doc.is_format = function(name) return name == 'typst' end
    quarto.project = {}
    quarto.log = { warning = function(...) warnings[#warnings + 1] = table.concat({ ... }, ' ') end }
    quarto.brand = { get_logo = function() return nil end }
    local meta = document.filter.Meta({
      title = str('T'),
      ['kit-scheme'] = str('light'),
      logo = str('https://example.org/logo.svg'),
    })
    assert_equal(meta['mcanouil-logo'], nil, 'no logo metadata for a URL')
    has(table.concat(warnings, ' '), 'which Typst cannot read', 'the warning names the cause')
  end)
end

cases['logo-html-classes'] = function()
  doc_helpers.stub()
  local light = doc_helpers.file('l.svg', '<svg/>')
  local dark = doc_helpers.file('d.svg', '<svg/>')
  local both = document.logo_html({ light = light, dark = dark, alt = 'Mark' }, { 'light', 'dark' })
  has(both, '<img class="mc-logo-light" src="data:image/svg+xml;base64,', 'light image')
  has(both, '<img class="mc-logo-dark" src="data:image/svg+xml;base64,', 'dark image')
  local ground = document.logo_html({ light = light, dark = dark, alt = 'Mark' }, { 'dark' })
  assert_equal(select(2, ground:gsub('<img', '')), 1, 'one image on the dark ground')
  has(ground, '<img class="mc-logo" ', 'one mc-logo image')
  local same = document.logo_html({ light = light, dark = light, alt = 'Mark' }, { 'light', 'dark' })
  assert_equal(select(2, same:gsub('<img', '')), 1, 'one image for one file')
  has(same, 'class="mc-logo" ', 'one mc-logo image for one file')
end

return cases
