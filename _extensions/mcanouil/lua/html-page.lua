--- @module "html-page"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Title block, page scripts, chapter header, page footer and end matter of the HTML format
--- @description Writes the `kit-title-block` metadata of the common title
--- block partial: the corner motif of the preset, the kicker, the gilded
--- rule, the logo and the author display of the common `authors` module. A
--- page with `title-block-style: none` gets the plain title block of Pandoc.
--- Adds the common code block and contents card scripts, with the rows of
--- the card from `html/scripts/toc-early.html` in the head, which read the
--- `#kit-labels` element of `a11y.lua`, and the page footer with its three
--- slots. Runs for `mcanouil-html` only, after the preset step. After
--- Quarto's own filters, a full report gets the chapter contents lists of
--- the common `chapter-header` module, and a page that is not part of a
--- website or a book gets the end matter of the common `end-matter` module:
--- the funding and the CRediT table, which Quarto moves into its appendix.

local kit = require('kit')
local document = require('document')
local workshop = require('workshop')
local sections = require('sections')
local ctx = kit.ctx
local slots = kit.loader.common('slots')
local authors = kit.loader.common('authors')
local end_matter = kit.loader.common('end-matter')
local motifs = kit.loader.common('motifs')
local chapter_header = kit.loader.common('chapter-header')
local engine = kit.loader.vendor('engine')

local M = {}

--- Answer whether the format is an HTML page, not a Reveal.js deck.
--- @return boolean
local function is_page()
  return quarto.doc.is_format('html') and not quarto.doc.is_format('revealjs')
end

--- @type table<string, string> Label key of the default kicker of each document type.
M.KICKERS = { report = 'mcanouil-report' }

--- @type table<string, boolean> Document types whose title block shows the
--- logo, as their PDF does. A book or a website carries the logo in its own
--- navigation instead.
M.TITLE_LOGO_TYPES = { report = true, article = true, workshop = true }

--- Answer an SVG as a CSS `url()` value, a data URL.
--- @param svg string SVG markup
--- @return string CSS `url()` value
function M.svg_url(svg)
  local encoded = svg:gsub('[^%w%-%._~:/=,;]', function(char)
    return string.format('%%%02X', char:byte())
  end)
  return 'url("data:image/svg+xml,' .. encoded .. '")'
end

--- Answer a motif as a CSS image for a mask: a data URL of the SVG with every
--- shape in black, since an image cannot read the custom properties of the
--- page. A mask reads only the alpha channel, so the shapes keep their
--- opacity and the page paints them in the colour it chooses.
--- @param name string Motif name, for example `facets`
--- @return string CSS `url()` value
function M.motif_mask(name)
  return M.svg_url(motifs.svg(name, { paint = 'black' }, ctx))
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
    return pandoc.MetaInlines({ pandoc.Str(ctx.label('mcanouil-memo-' .. resolved.kind)) })
  end
  local session = resolved ~= nil and resolved.type == 'workshop' and workshop.session_text(meta)
  if session then
    return pandoc.MetaInlines(pandoc.Inlines(session))
  end
  if meta.kicker ~= nil then
    return meta.kicker
  end
  local key = resolved ~= nil and M.KICKERS[resolved.type]
  return key and pandoc.MetaInlines({ pandoc.Str(ctx.label(key)) }) or nil
end

--- Answer the HTML of some inlines.
--- @param inlines pandoc.Inlines
--- @return string HTML
local function inline_html(inlines)
  return (pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'html'):gsub('%s+$', ''))
end

--- @type table<string, string> Fields that an HTML page footer shows in
--- another way: `rights` shows the version only, as Quarto's appendix shows
--- the copyright and the licence.
M.HTML_FIELDS = { rights = 'version' }

--- Answer a slot with the fields that an HTML page footer shows.
--- @param slot table Slot from `document.furniture`
--- @return table Slot
local function html_slot(slot)
  if slot.kind == 'field' then
    return { kind = 'field', value = M.HTML_FIELDS[slot.value] or slot.value }
  end
  if slot.kind == 'fields' then
    local kept = {}
    for _, field in ipairs(slot.value) do
      kept[#kept + 1] = M.HTML_FIELDS[field] or field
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
  local footer = document.furniture(meta).footer
  local parts, filled = {}, false
  for _, slot in ipairs(slots.SLOTS) do
    local content = inline_html(document.resolve_slot(html_slot(footer[slot]), meta, 'html'))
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

--- Answer the HTML of the banner fields of a memo, or nil when it has none: a
--- label and a value for each field, and a field with no value is left out.
--- @param meta table Document metadata
--- @param kind string Memo kind
--- @return string|nil HTML
local function memo_fields_html(meta, kind)
  local items = {}
  for _, field in ipairs(document.memo_fields(meta, kind)) do
    items[#items + 1] = '<div><dt>' .. inline_html({ pandoc.Str(ctx.label('mcanouil-memo-' .. field.key)) })
      .. '</dt><dd>' .. inline_html(field.value) .. '</dd></div>'
  end
  if #items == 0 then
    return nil
  end
  return '<dl class="mc-memo-fields">' .. table.concat(items) .. '</dl>'
end

--- Answer whether a page is part of a website or a book, whose pages share
--- Quarto's header, their authors and their funding. Quarto 1 removes the
--- `website` map from the metadata that filters read, so `engine.project_kind`
--- reads the kind of the project from `QUARTO_EXECUTE_INFO`. The `book` map
--- stays in the metadata, also on a page from the freeze cache. Quarto 1 sets
--- no `QUARTO_EXECUTE_INFO` for a frozen page, so a frozen website page that
--- renders before any page that executes counts as outside the site.
--- @param meta table Document metadata
--- @return boolean
local function in_site(meta)
  return meta.book ~= nil or engine.project_kind(meta) ~= nil
end

--- Answer whether a page turns the title block off with
--- `title-block-style: none` (or `false`).
--- @param meta table Document metadata
--- @return boolean
local function title_block_off(meta)
  local style = meta['title-block-style']
  if style == false then
    return true
  end
  local text = style ~= nil and pandoc.utils.stringify(style) or nil
  return text == 'none' or text == 'false'
end

--- Answer HTML as a metadata value.
--- @param html string
--- @return pandoc.MetaBlocks
local function raw(html)
  return pandoc.MetaBlocks({ pandoc.RawBlock('html', html) })
end

--- Answer the `kit-title-block` metadata that `common/html/title-block.html`
--- reads: the corner motif of the preset, the kicker, the gilded rule, the
--- logo, the authors, and the meta groups (dates, DOI, session duration). A
--- memo shows its banner fields in place of the subtitle, the authors, the
--- dates, the abstract and the keywords, which the partial would write on the
--- ground of the banner, so the memo drops them from the page metadata.
--- @param meta table Document metadata
--- @param resolved table|nil Type, layout and kind of the document, see `document.resolve`
--- @return table Title block metadata
local function title_block(meta, resolved)
  local doc_type = resolved and resolved.type or document.DEFAULT_TYPE
  local block = { rule = 'gilded', kicker = kicker(meta, resolved) }
  if meta['mcanouil-motif'] ~= nil then
    block.motif = raw(motifs.svg(pandoc.utils.stringify(meta['mcanouil-motif']), {}, ctx))
  end
  -- A book or a website page has Quarto's header as its banner landmark, so
  -- the title block is not a second banner: its text is a region named by
  -- the title.
  -- Upstream: https://github.com/quarto-dev/quarto-cli/issues/14375
  -- Remove when: the minimum Quarto version includes the fix.
  block.region = in_site(meta)
  if meta.title ~= nil and not block.region and M.TITLE_LOGO_TYPES[doc_type] then
    local resolved_logo = document.logo(meta)
    if resolved_logo ~= nil then
      block.logo = raw(document.logo_html(resolved_logo, { 'light', 'dark' }))
    end
  end
  if doc_type == 'memo' then
    block.class = 'mc-memo-banner'
    local fields = memo_fields_html(meta, resolved.kind)
    block.contents = fields and raw(fields) or nil
    for _, key in ipairs({ 'subtitle', 'description', 'abstract', 'keywords' }) do
      meta[key] = nil
    end
    return block
  end
  local list = authors.collect(meta, ctx)
  if #list > 0 then
    local photos = kit.options(meta).photos == true
    block.authors = raw(authors.html(list, { photos = photos, marks = true, grouped = false, address = true }, ctx))
    block.photos = photos or nil
  end
  if meta.doi ~= nil then
    block.doi = pandoc.utils.stringify(meta.doi)
  end
  local duration = doc_type == 'workshop' and workshop.duration_field(meta) or nil
  if duration ~= nil then
    block.fields = pandoc.MetaList({ { id = 'duration', label = duration.label, value = duration.value } })
  end
  block['has-meta'] = meta.date ~= nil or meta['date-modified'] ~= nil or block.doi ~= nil or duration ~= nil
  return block
end

--- Write the title block data, add the code block and contents scripts, and
--- add the page footer. The extension sets `title-block-banner: true`, so
--- that Quarto lays the title block out across the page; only a memo keeps
--- the variable, which gives its title block the ground of the banner.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver(meta)
  if not is_page() then
    return meta
  end
  if meta['mcanouil-motif'] ~= nil then
    quarto.doc.include_text('in-header', '<style id="mcanouil-motif-mask">:root { --mc-motif-mask: '
      .. M.motif_mask(pandoc.utils.stringify(meta['mcanouil-motif'])) .. '; }</style>')
  end
  local resolved = document.resolve(meta, 'mcanouil-html')
  local memo = resolved ~= nil and resolved.type == 'memo'
  meta['title-block-banner'] = memo or nil
  if not title_block_off(meta) then
    meta['kit-title-block'] = title_block(meta, resolved)
  end
  quarto.doc.include_file('after-body', kit.dir .. '/common/html/code-blocks.html')
  quarto.doc.include_file('in-header', kit.dir .. '/html/scripts/toc-early.html')
  quarto.doc.include_file('after-body', kit.dir .. '/common/html/toc-card.html')
  local footer = M.footer(meta)
  if footer ~= nil then
    quarto.doc.include_text('after-body', footer)
  end
  return meta
end

--- Answer the line spec of a code block as Code Window reads it:
--- `code-window-lines` first, then `code-line-numbers` when it holds a line
--- spec and not `true` or `false`.
--- @param block pandoc.CodeBlock
--- @return string|nil
local function line_spec(block)
  local spec = block.attributes['code-window-lines']
  if spec ~= nil and spec ~= '' then
    return spec
  end
  spec = block.attributes['code-line-numbers']
  if spec == nil or spec == '' or spec == 'true' or spec == 'false' then
    return nil
  end
  return spec
end

--- Copy the line spec of a code block to `data-kit-highlight`. Quarto
--- highlights lines in Reveal.js only, so `common/html/code-blocks.html`
--- marks them in an HTML page.
--- @param block pandoc.CodeBlock
--- @return pandoc.CodeBlock|nil
local function mark_lines(block)
  if not is_page() then
    return nil
  end
  local spec = line_spec(block)
  if spec == nil then
    return nil
  end
  block.attributes['data-kit-highlight'] = spec
  return block
end

--- Add the chapter contents lists of a full HTML report: after each numbered
--- level 1 heading of a single document, or, in a book, in the title block
--- of a chapter or an appendix page, with the kind of the page as kicker.
--- Runs after Quarto's filters, when the headings carry their numbers.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function chapter_headers(doc)
  if not is_page() then
    return nil
  end
  local meta = doc.meta
  local resolved = document.resolve(meta, 'mcanouil-html')
  if resolved == nil or resolved.type ~= 'report' or resolved.layout ~= 'full' then
    return nil
  end
  local depth = sections.chapter_toc_depth(meta)
  if meta.book == nil then
    doc.blocks = chapter_header.insert(doc.blocks, depth, ctx)
    return doc
  end
  local block = meta['kit-title-block']
  local page = block ~= nil and chapter_header.book(doc.blocks, depth, ctx) or nil
  if page == nil then
    return nil
  end
  if page.html ~= nil then
    block.contents = raw(page.html)
  end
  block.kicker = pandoc.MetaInlines({ pandoc.Str(ctx.label('kit-' .. page.kind)) })
  meta['kit-title-block'] = block
  doc.meta = meta
  return doc
end

--- Add the end matter of a page after its references: the funding, then the
--- CRediT table. A page of a website or a book has none.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function finish(doc)
  if not is_page() or in_site(doc.meta) then
    return nil
  end
  local matter = end_matter.blocks(doc.meta, 'html', nil, ctx)
  if #matter == 0 then
    return nil
  end
  doc.blocks = end_matter.place(doc.blocks, matter)
  return doc
end

--- @type table Filter step of the entry filter.
M.filter = { Meta = ctx.guard(deliver), CodeBlock = mark_lines }

--- @type table Filter step of the chapter header, after Quarto's own filters.
M.chapter_filter = { Pandoc = ctx.guard(chapter_headers) }

--- @type table Filter step of the closing filter, after Quarto's own filters.
M.post_filter = { Pandoc = ctx.guard(finish) }

return M
