--- @module "document"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Document type, page furniture, authors and logo
--- @description Reads `extensions.mcanouil.type`, `layout` and `kind`, stops the
--- render for a type that the format cannot render, and delivers the choice to
--- Typst. Fills the header and footer slots with the common `slots` module, from
--- `extensions.mcanouil.header` and `footer` and the defaults of the document
--- type. Resolves the logo with the common `logo` module, with the preset logo
--- as the fallback, and delivers to Typst the slots, the authors of the common
--- `authors` module and the logo.

local kit = require('kit')
local preset = require('preset')
local ctx = kit.ctx
local slots = kit.loader.common('slots')
local authors = kit.loader.common('authors')
local logo = kit.loader.common('logo')
local escape = kit.loader.common('escape')
local typst_pdfua = kit.loader.common('typst-pdfua')

local M = {}

--- @type string Document type used when `extensions.mcanouil.type` is not set.
M.DEFAULT_TYPE = 'report'

--- @type table<string, string[]> The document types that Typst renders, with the layouts of each.
M.TYPES = {
  report = { 'compact', 'full' },
  article = { 'standard' },
  memo = { 'standard' },
  letter = { 'standard' },
  invoice = { 'standard' },
  workshop = { 'standard' },
}

--- @type table<string, string[]> The kinds of the types that vary by kind, the default kind first.
M.KINDS = {
  memo = { 'note', 'minutes', 'agenda', 'brief' },
}

--- @type table<string, string[]> The banner fields of each memo kind, in order. A key names the
--- metadata `extensions.mcanouil.memo.<key>` and the label `mcanouil-memo-<key>`.
M.MEMO_FIELDS = {
  note = { 'to', 'from', 'date' },
  minutes = { 'date-time', 'present', 'absent' },
  agenda = { 'date-time', 'place', 'participants' },
  brief = { 'date', 'audience', 'purpose' },
}

--- @type table<string, table<string, string>> Margin note columns of the types that set one, as the
--- `margin-geometry` metadata of Quarto: the distance to the page edge, the width and the separation
--- from the text, for the inner (left) and outer (right) margin.
M.MARGIN_GEOMETRY = {
  article = {
    inner = { far = '12mm', width = '0mm', separation = '8mm' },
    outer = { far = '8mm', width = '42mm', separation = '8mm' },
    clearance = '12pt',
  },
}

--- @type table<string, table<string, string>> Page margin above and below the text of the types that set a margin note column.
M.MARGIN_VERTICAL = { article = { top = '25mm', bottom = '25mm' } }

--- @type string[] Document types that only `mcanouil-typst` renders.
M.PDF_ONLY = { 'letter', 'invoice' }

--- @type string The only format that renders a PDF-only type.
local PDF_FORMAT = 'mcanouil-typst'

--- @type table<string, string> Format name of each Quarto output format.
local FORMAT_NAMES = { typst = 'mcanouil-typst', revealjs = 'mcanouil-revealjs', html = 'mcanouil-html' }

--- @type table<string, table> Default slots of each document type, one row
--- per type. A value is a field name, a list of field names, or `''` for an
--- empty slot.
M.DEFAULTS = {
  report = {
    header = { left = 'title', centre = '', right = 'chapter' },
    footer = { left = 'author', centre = 'rights', right = 'logo' },
  },
  article = {
    header = { left = 'title', centre = '', right = '' },
    footer = { left = 'author', centre = 'rights', right = 'logo' },
  },
  deck = {
    header = { left = '', centre = '', right = '' },
    footer = { left = 'title', centre = 'speaker', right = { 'rights', 'logo', 'page' } },
  },
  memo = {
    header = { left = '', centre = '', right = '' },
    footer = { left = 'author', centre = 'version', right = 'page' },
  },
  letter = {
    header = { left = '', centre = '', right = '' },
    footer = { left = '', centre = '', right = 'page' },
  },
  invoice = {
    header = { left = '', centre = '', right = '' },
    footer = { left = '', centre = '', right = 'page' },
  },
  workshop = {
    header = { left = '', centre = '', right = '' },
    footer = { left = 'event', centre = 'session', right = { 'page', 'logo' } },
  },
}

--- @type { light: string, dark: string, alt: string } Logo of every preset, relative to the extension directory.
M.PRESET_LOGO = { light = 'logos/logo-dark-path.svg', dark = 'logos/logo-light-path.svg', alt = 'Mickaël Canouil logo' }

--- Answer the header and footer slots of a document: the user value of each
--- slot, or the default of the document type.
--- @param meta table Document metadata
--- @param doc_type string|nil Document type; nil reads `extensions.mcanouil.type`
--- @return table `header` and `footer`, each with `left`, `centre` and `right` slots
function M.furniture(meta, doc_type)
  local options = kit.options(meta)
  doc_type = doc_type or (options.type and pandoc.utils.stringify(options.type)) or M.DEFAULT_TYPE
  local defaults = M.DEFAULTS[doc_type] or M.DEFAULTS[M.DEFAULT_TYPE]
  return slots.furniture({ header = options.header, footer = options.footer }, defaults, ctx)
end

--- Answer the number of the session of a workshop, `extensions.mcanouil.session.number`.
--- @param meta table Document metadata
--- @return string|nil Number, or nil when it is not set
function M.session_number(meta)
  local session = kit.options(meta).session
  if type(session) ~= 'table' or session.number == nil then
    return nil
  end
  local number = pandoc.utils.stringify(session.number)
  return number ~= '' and number or nil
end

--- Answer the content of a slot with the common `slots` module. A field with
--- no value gives empty inlines. In Typst, `chapter`, `page` and `logo` are
--- calls, and other formats leave them empty; `event` reads
--- `extensions.mcanouil.event`, and `session` the session label and
--- `extensions.mcanouil.session.number`, for example "Session 2".
--- @param slot KitSlot Slot from `M.furniture`
--- @param meta table Document metadata
--- @param format string `typst`, `html` or `revealjs`
--- @return pandoc.Inlines Content
function M.resolve_slot(slot, meta, format)
  local number = M.session_number(meta)
  return slots.resolve(slot, meta, {
    format = format,
    logo = 'mc-logo',
    et_al = ctx.label('kit-et-al'),
    event = kit.options(meta).event,
    session = number and (ctx.label('kit-ws-session') .. ' ' .. number) or nil,
  })
end

--- Resolve the logo of a document: the front matter `logo`, else the logo
--- of the user brand, else the logo of the preset. A dark only preset paints
--- both schemes dark, so both sides take the dark logo.
--- @param meta table Document metadata
--- @return KitLogo|nil Nil for `logo: false`
function M.logo(meta)
  return logo.resolve(meta, {
    fallback = {
      light = kit.dir .. '/' .. M.PRESET_LOGO.light,
      dark = kit.dir .. '/' .. M.PRESET_LOGO.dark,
      alt = M.PRESET_LOGO.alt,
    },
    dark_only = preset.dark_only(preset.read(preset.name(meta))),
  }, ctx)
end

--- Answer the images of a logo as HTML: one `<class>` image when one scheme
--- shows it or both sides are the same file, else a `<class>-light` and a
--- `<class>-dark` image that the page swaps with its scheme.
--- @param resolved KitLogo Logo from `M.logo`
--- @param schemes string[] Schemes that show the logo: `{ 'light', 'dark' }`, or `{ 'dark' }` for a dark ground
--- @param class string|nil Class of the images, `mc-logo` by default
--- @return string HTML
function M.logo_html(resolved, schemes, class)
  class = class or 'mc-logo'
  if #schemes == 1 or resolved.light == resolved.dark then
    local side = resolved[schemes[1]]
    return logo.images_html({ light = side, dark = side, alt = resolved.alt, width = resolved.width }, class)
  end
  return logo.images_html(resolved, { light = class .. '-light', dark = class .. '-dark' })
end

--- Answer the one line description of an affiliation, with its postal
--- address: name, department, address, city, region, postal code and country.
--- @param affiliation KitAffiliation
--- @return string Line, for example `Inserm U1283, Department of Genomics, Lille, France`
function M.affiliation_line(affiliation)
  return authors.affiliation_line(affiliation, authors.ADDRESS_FIELDS)
end

--- Answer the authors as the Typst array of the common `authors.typst`, which
--- the title block, the closing page and the CRediT table read. The common
--- title block shows the name, department, city and country of an
--- affiliation; mcanouil shows its postal address too, so each affiliation
--- carries its whole line as its name.
--- @param list KitAuthor[] Authors from `authors.collect`
--- @return string Typst array
function M.typst_authors(list)
  local people = {}
  for index, author in ipairs(list) do
    local person = setmetatable({ affiliations = {} }, { __index = author })
    for position, affiliation in ipairs(author.affiliations) do
      person.affiliations[position] = {
        name = M.affiliation_line(affiliation),
        url = affiliation.url,
        number = affiliation.number,
      }
    end
    people[index] = person
  end
  return authors.typst(people, ctx)
end

--- Read a string option of the extension.
--- @param options table `extensions.mcanouil`
--- @param key string Option name
--- @return string|nil Value, or nil when the option is not set
local function option(options, key)
  local value = options[key]
  if value == nil then
    return nil
  end
  local text = pandoc.utils.stringify(value)
  return text ~= '' and text or nil
end

--- @param list string[]
--- @param value string
--- @return boolean
local function contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end

--- @param map table<string, any>
--- @return string[] Sorted keys
local function sorted_keys(map)
  local keys = {}
  for key in pairs(map) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  return keys
end

--- Answer the document type, layout and kind of a document for a format.
--- Quarto replaces the global `error` with a logger that returns, so a failure
--- is returned and the caller stops the render.
--- @param meta table Document metadata
--- @param format string `mcanouil-typst`, `mcanouil-html` or `mcanouil-revealjs`
--- @return table|nil `type`, `layout` and `kind`; `layout` and `kind` are nil when unset or unused
--- @return string|nil Message, when the format cannot render the type or the type or layout is not known
function M.resolve(meta, format)
  local options = kit.options(meta)
  local doc_type = option(options, 'type')
  if doc_type and format ~= PDF_FORMAT and contains(M.PDF_ONLY, doc_type) then
    return nil, string.format('type "%s" supports %s only, not %s.', doc_type, PDF_FORMAT, format)
  end
  if format == 'mcanouil-revealjs' then
    return { type = doc_type == 'workshop' and 'workshop' or 'deck' }
  end
  doc_type = doc_type or M.DEFAULT_TYPE
  local layouts = M.TYPES[doc_type]
  if not layouts then
    return nil, string.format('unknown type "%s"; use %s.', doc_type, table.concat(sorted_keys(M.TYPES), ', '))
  end
  local layout = option(options, 'layout') or layouts[1]
  if not contains(layouts, layout) then
    return nil, string.format(
      'unknown layout "%s" for type "%s"; use %s.', layout, doc_type, table.concat(layouts, ', ')
    )
  end
  local kind = option(options, 'kind')
  local kinds = M.KINDS[doc_type]
  if kinds then
    kind = kind or kinds[1]
    if not contains(kinds, kind) then
      local sorted = { table.unpack(kinds) }
      table.sort(sorted)
      return nil, string.format(
        'unknown kind "%s" for type "%s"; use %s.', kind, doc_type, table.concat(sorted, ', ')
      )
    end
  end
  return { type = doc_type, layout = layout, kind = kind }
end

--- Answer the value of a memo banner field, in the document metadata.
--- @param meta table Document metadata
--- @param key string Field key
--- @return any|nil Value, or nil when the field is not set or is empty
local function memo_value(meta, key)
  local options = kit.options(meta)
  local memo = options.memo or {}
  local sources = {}
  local function add(value)
    if value ~= nil then
      sources[#sources + 1] = value
    end
  end
  add(memo[key])
  if key == 'date-time' then
    add(memo.date)
  end
  if key == 'date' or key == 'date-time' then
    add(meta.date)
  end
  for _, value in ipairs(sources) do
    if pandoc.utils.stringify(value) ~= '' then
      return value
    end
  end
  return nil
end

--- Answer the banner fields of a memo that have a value, in the order of the kind.
--- A field with no value is left out, so the banner has no empty row.
--- @param meta table Document metadata
--- @param kind string Memo kind
--- @return table[] Fields, each with `key` and `value` (inlines)
function M.memo_fields(meta, kind)
  local fields = {}
  for _, key in ipairs(M.MEMO_FIELDS[kind] or {}) do
    local value = memo_value(meta, key)
    if value ~= nil then
      local inlines = pandoc.utils.type(value) == 'Inlines' and value or pandoc.Inlines(pandoc.utils.stringify(value))
      fields[#fields + 1] = { key = key, value = inlines }
    end
  end
  return fields
end

--- @type string[] Letter standards: DIN 5008 form B and NF Z 11-001.
M.LETTER_STANDARDS = { 'din', 'nf' }

--- @type table<string, string> Letter standard that each document language selects. Other languages select `nf`.
M.LETTER_STANDARD_BY_LANGUAGE = { de = 'din', fr = 'nf' }

--- @type string Letter standard of the languages that M.LETTER_STANDARD_BY_LANGUAGE does not list.
M.LETTER_STANDARD_DEFAULT = 'nf'

--- Answer the standard of a letter or an invoice: `extensions.mcanouil.letter-standard`, else the one of the document
--- language (`fr` gives `nf`, `de` gives `din`), else `nf`.
--- @param meta table Document metadata
--- @return string|nil Standard, `din` or `nf`
--- @return string|nil Message, when the option names an unknown standard
function M.letter_standard(meta)
  local options = kit.options(meta)
  local chosen = option(options, 'letter-standard')
  if chosen then
    if not contains(M.LETTER_STANDARDS, chosen) then
      return nil, string.format(
        'unknown letter-standard "%s"; use %s.', chosen, table.concat(M.LETTER_STANDARDS, ', ')
      )
    end
    return chosen
  end
  local lang = meta.lang and pandoc.utils.stringify(meta.lang):lower():match('^%a+') or ''
  return M.LETTER_STANDARD_BY_LANGUAGE[lang] or M.LETTER_STANDARD_DEFAULT
end

--- Set the margin note column of a document type that has one, so Quarto sets up the margin
--- layout whether or not the document has a margin note, and mark it as `mcanouil-margin-column`
--- for the Typst template, which shows the margin notes of the other types in the text. The top and bottom margins take the `top`, `y` or `rest`
--- key of the document `margin`, in that order, else the default of the type.
--- @param meta table Document metadata
--- @param doc_type string Document type
local function deliver_margin(meta, doc_type)
  local geometry = M.MARGIN_GEOMETRY[doc_type]
  if geometry == nil then
    return
  end
  meta['margin-geometry'] = geometry
  meta['mcanouil-margin-column'] = true
  local given = meta.margin or {}
  local margin = {}
  for key, value in pairs(given) do
    margin[key] = value
  end
  for side, default in pairs(M.MARGIN_VERTICAL[doc_type]) do
    margin[side] = given[side] or given.y or given.rest or default
  end
  meta.margin = margin
end

--- @type string[] Fields of `invoice` that Typst reads as strings.
M.INVOICE_STRINGS = { 'issued', 'due', 'fee', 'penalty', 'currency' }

--- @type string[] Fields of an invoice item that Typst reads as strings.
M.ITEM_STRINGS = { 'quantity', 'unit-price', 'vat' }

--- Answer a metadata value as a Typst string literal, with the text of raw inlines kept: Pandoc reads a value such
--- as `see \terms` as a raw TeX inline, which `stringify` would drop.
--- @param value any Metadata value
--- @return pandoc.MetaInlines|nil Literal, or nil when the value is unset
function M.typst_literal(value)
  if value == nil then
    return nil
  end
  if pandoc.utils.type(value) == 'Inlines' then
    value = value:walk({ RawInline = function(raw) return pandoc.Str(raw.text) end })
  end
  return pandoc.MetaInlines({ pandoc.RawInline('typst', escape.typst_string(pandoc.utils.stringify(value))) })
end

--- Deliver the metadata that the letter and invoice templates read as strings, as escaped Typst string literals,
--- so a double quote or a backslash in a value cannot break the Typst source: `mcanouil-letter-strings`
--- (`signature-image`), `mcanouil-invoice-strings` (`email` of the sender and the `M.INVOICE_STRINGS` of
--- `invoice`, empty when unset, so the invoice template stops on a missing date with its own message) and
--- `mcanouil-invoice-items` (each item, with its `M.ITEM_STRINGS` as literals).
--- @param meta table Document metadata
--- @param doc_type string `letter` or `invoice`
function M.deliver_strings(meta, doc_type)
  if doc_type == 'letter' then
    meta['mcanouil-letter-strings'] = pandoc.MetaMap({ ['signature-image'] = M.typst_literal(meta['signature-image']) })
    return
  end
  local invoice = type(meta.invoice) == 'table' and meta.invoice or {}
  local sender = type(meta.sender) == 'table' and meta.sender or {}
  local strings = { email = M.typst_literal(sender.email) }
  for _, key in ipairs(M.INVOICE_STRINGS) do
    strings[key] = M.typst_literal(invoice[key] or '')
  end
  meta['mcanouil-invoice-strings'] = pandoc.MetaMap(strings)
  local items = pandoc.List()
  for _, item in ipairs(type(invoice.items) == 'table' and invoice.items or {}) do
    local delivered = { description = item.description, details = item.details }
    for _, key in ipairs(M.ITEM_STRINGS) do
      delivered[key] = M.typst_literal(item[key])
    end
    items:insert(pandoc.MetaMap(delivered))
  end
  meta['mcanouil-invoice-items'] = pandoc.MetaList(items)
end

--- Turn the gitlink filter off for a letter or an invoice, so that a number such as `abcd1234` in its body prints
--- as written instead of becoming a commit badge. A setting of the author stays.
--- @param meta table Document metadata
local function disable_gitlink(meta)
  if type(meta.extensions) ~= 'table' then
    meta.extensions = pandoc.MetaMap({})
  end
  local gitlink = meta.extensions.gitlink
  if gitlink == nil then
    meta.extensions.gitlink = pandoc.MetaMap({ enabled = false })
  elseif type(gitlink) == 'table' and gitlink.enabled == nil then
    gitlink.enabled = false
  end
end

--- Answer the text of a metadata value, or nil when it is unset or empty.
--- @param value any Metadata value
--- @return string|nil Text
local function text_of(value)
  if value == nil then
    return nil
  end
  local text = pandoc.utils.stringify(value)
  return text ~= '' and text or nil
end

--- Answer the title of the PDF of a document that has no `title`: the subject of a letter, the invoice label and
--- number of an invoice. Any other type has no fallback.
--- @param meta table Document metadata
--- @param doc_type string Document type
--- @return string|nil Title
function M.fallback_title(meta, doc_type)
  if doc_type == 'letter' then
    return text_of(meta.subject)
  end
  if doc_type == 'invoice' then
    local label = ctx.label('mcanouil-invoice-title')
    local number = type(meta.invoice) == 'table' and text_of(meta.invoice.number)
    return number and (label .. ' ' .. number) or label
  end
  return nil
end

--- Deliver the title of the PDF as `mcanouil-document-title`, a Typst string, when the document has no `title`.
--- Stops the render when the type has no fallback: the PDF needs a title, and PDF/UA-1 (the format default) needs one too.
--- @param meta table Document metadata
--- @param doc_type string Document type
local function deliver_document_title(meta, doc_type)
  -- Quarto 2 gives a book no document title, so take the title of the book.
  typst_pdfua.fill_title(meta)
  if text_of(meta.title) then
    return
  end
  local title = M.fallback_title(meta, doc_type)
  if title then
    meta['mcanouil-document-title'] = pandoc.MetaInlines({ pandoc.RawInline('typst', escape.typst_string(title)) })
  else
    typst_pdfua.require_title(meta, ctx)
  end
end

--- Deliver the type, the resolved slots, the authors and the logo to Typst as
--- `mcanouil-type`, `mcanouil-layout`, `mcanouil-kind`, `mcanouil-header`,
--- `mcanouil-footer`, `mcanouil-header-empty`, `mcanouil-page-line`, `mcanouil-photos` and
--- `mcanouil-logo`. `mcanouil-header-empty` is true when every header slot is empty: the page then has no header
--- and no header rule.
--- Stops the render, with a message, when the type cannot be rendered.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver(meta)
  local format = quarto.doc.is_format('typst') and FORMAT_NAMES.typst
    or quarto.doc.is_format('revealjs') and FORMAT_NAMES.revealjs
    or FORMAT_NAMES.html
  local resolved, message = M.resolve(meta, format)
  if not resolved then
    ctx.stop(message)
  end
  if format ~= FORMAT_NAMES.typst then
    return meta
  end
  meta['mcanouil-type'] = resolved.type
  meta['mcanouil-layout'] = resolved.layout
  meta['mcanouil-kind'] = resolved.kind
  deliver_margin(meta, resolved.type)
  deliver_document_title(meta, resolved.type)
  if resolved.type == 'memo' then
    local fields = pandoc.List()
    for _, field in ipairs(M.memo_fields(meta, resolved.kind)) do
      fields:insert({ key = pandoc.MetaString(field.key), value = pandoc.MetaInlines(field.value) })
    end
    meta['mcanouil-memo-fields'] = pandoc.MetaList(fields)
  end
  if resolved.type == 'letter' or resolved.type == 'invoice' then
    local standard, standard_message = M.letter_standard(meta)
    if not standard then
      ctx.stop(standard_message)
    end
    meta['mcanouil-' .. resolved.type .. '-standard'] = standard
    M.deliver_strings(meta, resolved.type)
    if resolved.type == 'letter' and meta.signature ~= nil and meta['signature-image'] == nil then
      ctx.warn('`signature` of a letter is ignored; use `signature-image` for the image of the signature.')
    end
    disable_gitlink(meta)
  end
  local furniture = M.furniture(meta)
  for _, part in ipairs(slots.PARTS) do
    local delivered = {}
    local empty = true
    for _, slot in ipairs(slots.SLOTS) do
      local inlines = M.resolve_slot(furniture[part][slot], meta, 'typst')
      empty = empty and #inlines == 0
      delivered[slot] = pandoc.MetaInlines(inlines)
    end
    meta['mcanouil-' .. part] = delivered
    if part == 'header' and empty then
      meta['mcanouil-header-empty'] = true
    end
  end
  meta['mcanouil-page-line'] = slots.page_line(furniture)
  meta['mcanouil-photos'] = kit.options(meta).photos == true
  local rights = slots.rights(meta)
  if #rights > 0 then
    meta['mcanouil-rights'] = pandoc.MetaInlines(rights)
  end
  local copyright, licence = slots.copyright_licence(meta)
  meta['mcanouil-copyright'] = copyright and pandoc.MetaInlines(copyright) or nil
  meta['mcanouil-licence'] = licence and pandoc.MetaInlines(licence) or nil
  local resolved_logo = M.logo(meta)
  if resolved_logo ~= nil then
    local scheme = pandoc.utils.stringify(meta['kit-scheme'])
    local code = logo.typst(resolved_logo, scheme, ctx)
    meta['mcanouil-logo'] = code and pandoc.MetaInlines({ pandoc.RawInline('typst', code) }) or nil
  end
  return meta
end

--- Deliver the authors to Typst as `mcanouil-authors`, after Quarto's own
--- filters: Quarto 2 gives `by-author` from `post-quarto` only.
--- @param meta table Document metadata
--- @return table|nil Metadata
local function deliver_authors(meta)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  local list = authors.collect(meta, ctx)
  if #list == 0 then
    return nil
  end
  meta['mcanouil-authors'] = pandoc.MetaInlines({ pandoc.RawInline('typst', M.typst_authors(list)) })
  return meta
end

--- @type table Filter step of the entry filter.
M.filter = { Meta = ctx.guard(deliver) }

--- @type table Filter step of the Typst authors, after Quarto's own filters.
M.authors_filter = { Meta = ctx.guard(deliver_authors) }

return M
