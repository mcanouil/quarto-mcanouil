--- @module "html-page"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Title block data and page footer of the HTML format
--- @description Delivers to the title block partial the corner motif of the
--- preset, the kicker and the author display, and adds the page footer with
--- its three slots. Runs for `mcanouil-html` only, after the preset step.

local fail = require('lib.fail')
local labels = require('lib.labels')
local motif = require('lib.motif')
local authors = require('authors')
local document = require('document')
local workshop = require('workshop')
local logo = require('logo')

local M = {}

--- @type table<string, string> Label key of the default kicker of each document type.
M.KICKERS = { report = 'mcanouil-report' }

--- @type table<string, boolean> Document types whose title block shows the
--- logo, as their PDF does. A book or a website carries the logo in its own
--- navigation instead.
M.TITLE_LOGO_TYPES = { report = true, article = true, workshop = true }

--- Answer a motif as a CSS image for a mask: a data URL of the SVG with the
--- custom properties removed, since an image cannot read the custom properties
--- of the page. A mask reads only the alpha channel, so the shapes keep their
--- opacity and the page paints them in the colour it chooses.
--- @param name string Motif name, for example `facets`
--- @return string CSS `url()` value
function M.motif_mask(name)
  local svg = motif.svg(name)
    :gsub('var%(%-%-[%w%-]+,%s*([^)]+)%)', '%1')
    :gsub('currentColor', 'black')
    :gsub('%s+', ' ')
  local encoded = svg:gsub('[^%w%-%._~:/=,;]', function(char)
    return string.format('%%%02X', char:byte())
  end)
  return 'url("data:image/svg+xml,' .. encoded .. '")'
end

--- Answer the kicker of a document: the label of the memo kind in a memo, as
--- in the Typst banner, the session in a workshop, else the `kicker`
--- metadata, or the label of the document type when the type has one, as in
--- the Typst title block.
--- @param meta table Document metadata
--- @param resolved table|nil Type, layout and kind of the document, see `document.resolve`
--- @return any|nil Kicker inlines, or nil
local function kicker(meta, resolved)
  if resolved ~= nil and resolved.type == 'memo' then
    return pandoc.MetaInlines({ pandoc.Str(labels.get('mcanouil-memo-' .. resolved.kind)) })
  end
  local session = resolved ~= nil and resolved.type == 'workshop' and workshop.session_text(meta)
  if session then
    return pandoc.MetaInlines(pandoc.Inlines(session))
  end
  if meta.kicker ~= nil then
    return meta.kicker
  end
  local options = meta.extensions and meta.extensions.mcanouil or {}
  local doc_type = options.type and pandoc.utils.stringify(options.type) or document.DEFAULT_TYPE
  local key = M.KICKERS[doc_type]
  return key and pandoc.MetaInlines({ pandoc.Str(labels.get(key)) }) or nil
end

--- Answer the HTML of some inlines.
--- @param inlines pandoc.Inlines
--- @return string HTML
local function inline_html(inlines)
  return (pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'html'):gsub('%s+$', ''))
end

--- @type table<string, string|false> Fields that an HTML page footer shows in
--- another way: `rights` shows the version only, as Quarto's appendix shows the
--- copyright and the licence, and `logo` shows nothing, as the title block
--- shows the logo.
M.HTML_FIELDS = { rights = 'version', logo = false }

--- Answer the field that an HTML page footer shows for a field, or nil.
--- @param name string Field name
--- @return string|nil
local function html_field(name)
  local mapped = M.HTML_FIELDS[name]
  if mapped == nil then
    return name
  end
  return mapped or nil
end

--- Answer a slot with the fields that an HTML page footer shows.
--- @param slot table Slot from `document.furniture`
--- @return table Slot
local function html_slot(slot)
  if slot.kind == 'field' then
    local name = html_field(slot.value)
    return name and { kind = 'field', value = name } or { kind = 'empty' }
  end
  if slot.kind == 'fields' then
    local kept = {}
    for _, field in ipairs(slot.value) do
      kept[#kept + 1] = html_field(field)
    end
    return { kind = 'fields', value = kept }
  end
  return slot
end

--- Answer the page footer: the three footer slots of the document type, or
--- nil when every slot is empty. A slot that only Typst can fill, such as the
--- page number, is empty in HTML. In a memo the footer is the band, on the
--- ground gradient.
--- @param meta table Document metadata
--- @return string|nil HTML
function M.footer(meta)
  local slots = document.furniture(meta).footer
  local parts, filled = {}, false
  for _, slot in ipairs(document.SLOTS) do
    local content = inline_html(document.resolve_slot(html_slot(slots[slot]), meta))
    filled = filled or content ~= ''
    parts[#parts + 1] = '<div class="mc-slot mc-slot-' .. slot .. '">' .. content .. '</div>'
  end
  if not filled then
    return nil
  end
  local resolved = document.resolve(meta, 'mcanouil-html')
  local band = resolved ~= nil and resolved.type == 'memo' and ' mc-memo-band' or ''
  return '<footer class="mc-page-footer' .. band .. ' page-columns page-full"><div class="mc-slots">'
    .. table.concat(parts) .. '</div></footer>'
end

--- Answer the banner fields of a memo for the title block partial: each has a
--- `label` and a `value`, and a field with no value is left out.
--- @param meta table Document metadata
--- @param kind string Memo kind
--- @return pandoc.MetaList Fields
local function memo_fields(meta, kind)
  local fields = pandoc.List()
  for _, field in ipairs(document.memo_fields(meta, kind)) do
    fields:insert({
      label = pandoc.MetaInlines({ pandoc.Str(labels.get('mcanouil-memo-' .. field.key)) }),
      value = pandoc.MetaInlines(field.value),
    })
  end
  return pandoc.MetaList(fields)
end

--- Deliver the title block data and add the page footer.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver(meta)
  if not quarto.doc.is_format('html') or quarto.doc.is_format('revealjs') then
    return meta
  end
  if meta['mcanouil-motif'] ~= nil then
    local svg = motif.svg(pandoc.utils.stringify(meta['mcanouil-motif']))
    meta['mcanouil-motif-svg'] = pandoc.MetaBlocks({ pandoc.RawBlock('html', svg) })
    quarto.doc.include_text('in-header', '<style id="mcanouil-motif-mask">:root { --mc-motif-mask: '
      .. M.motif_mask(pandoc.utils.stringify(meta['mcanouil-motif'])) .. '; }</style>')
  end
  local resolved = document.resolve(meta, 'mcanouil-html')
  meta['mcanouil-kicker'] = kicker(meta, resolved)
  if resolved ~= nil and resolved.type == 'memo' then
    meta['mcanouil-memo'] = true
    meta['mcanouil-memo-fields'] = memo_fields(meta, resolved.kind)
  end
  if resolved ~= nil and resolved.type == 'workshop' then
    meta['mcanouil-duration'] = workshop.duration_field(meta)
  end
  -- A book or a website page has Quarto's header as its banner landmark, so
  -- the title block is not a second banner: its text is a region named by
  -- the title.
  if meta.book ~= nil or meta.website ~= nil then
    meta['mcanouil-site'] = true
  end
  local doc_type = resolved and resolved.type or document.DEFAULT_TYPE
  if meta.title ~= nil and not meta['mcanouil-site'] and M.TITLE_LOGO_TYPES[doc_type] then
    local resolved_logo = logo.resolve(meta)
    meta['mcanouil-title-logo'] = resolved_logo and logo.title_html(resolved_logo, { 'light', 'dark' }) or nil
  end
  local collected = authors.collect(meta)
  if collected ~= nil then
    meta['mcanouil-authors-html'] = pandoc.MetaBlocks({ pandoc.RawBlock('html', authors.html(collected, labels.get)) })
  end
  local footer = M.footer(meta)
  if footer ~= nil then
    quarto.doc.include_text('after-body', footer)
  end
  return meta
end

--- @type table Filter step of the entry filter.
M.filter = { Meta = fail.guard(deliver) }

return M
