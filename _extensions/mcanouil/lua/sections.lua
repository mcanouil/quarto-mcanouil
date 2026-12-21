--- @module "sections"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Chapters and special sections of a Typst document
--- @description Arranges the special sections of a document that typst-extras
--- does not handle. The references, a level 1 heading with the class
--- `references`, are not numbered and move to the end of a single document;
--- typst-extras, which runs after this filter, then puts the `appendix` and
--- `supplementary` sections after them. In a book project the appendices are
--- the `book.appendices` chapters, kept in place and numbered A.1 here,
--- because typst-extras leaves them to the book.
--- Places the bibliography where the `refs` div is. After typst-extras, marks
--- a level-1 heading inside a callout or a div as nested with the common
--- `chapters` module, so it starts no chapter page and no running header names
--- it. In the full layout of a report, the common module also marks the book
--- parts and the chapters, with the introduction line of each chapter: its
--- `description`, or else the first sentence of its first paragraph.
--- A report, an article, a memo and a workshop handout get the common end
--- matter after the bibliography (funding, CRediT table, citation), then the
--- closing of `extensions.mcanouil.closing`: on the closing page of a full
--- report, in a closing section at the end of the body otherwise.

local kit = require('kit')
local ctx = kit.ctx
local escape = kit.loader.common('escape')
local chapters = kit.loader.common('chapters')
local closing = kit.loader.common('closing')
local end_matter = kit.loader.common('end-matter')

local M = {}

--- @type table<string, boolean> Document types whose Typst output gets the end matter and the closing.
local CLOSING_TYPES = { report = true, article = true, memo = true, workshop = true }

--- @type string[] Special section kinds that a class marks.
M.SPECIAL = { 'references' }

--- @type table<string, string> Heading numbering of each special section kind that starts with Typst code:
--- the appendices of a book.
M.NUMBERING = { appendix = '"A.1"' }

--- @type string Class of the code block that holds the front matter of a book chapter.
local TITLE_BLOCK_CLASS = 'quarto-title-block'

--- @type string Pattern of the marker that Quarto writes before each book item.
local BOOK_MARKER = '^<!%-%- quarto%-file%-metadata: ([^ ]+) %-%->$'

--- Answer the Typst code that starts a special section: the heading counter
--- restarts, the numbering changes, and the `kit-part` state names the kind.
--- @param kind string `appendix`, for the appendices of a book
--- @return string Typst code, at the top level of the document
function M.section_start(kind)
  return table.concat({
    '#counter(heading).update(0)',
    string.format('#kit-part.update("%s")', kind),
    string.format('#set heading(numbering: %s)', M.NUMBERING[kind]),
  }, '\n')
end

--- Answer the special section kind of a block.
--- @param block pandoc.Block
--- @return string|nil Kind, when the block is a level 1 heading with a special class
local function special_kind(block)
  if block.t ~= 'Header' or block.level ~= 1 then
    return nil
  end
  for _, kind in ipairs(M.SPECIAL) do
    if block.classes:includes(kind) then
      return kind
    end
  end
  return nil
end

--- Answer whether a level 1 heading opens the references, and mark the
--- headings of the references unnumbered.
--- @param block pandoc.Block
--- @param in_references boolean Whether the blocks before are in the references
--- @return boolean Whether the block is in the references
local function mark_references(block, in_references)
  if block.t ~= 'Header' then
    return in_references
  end
  if block.level == 1 then
    in_references = special_kind(block) == 'references'
  end
  if in_references and not block.classes:includes('unnumbered') then
    block.classes:insert('unnumbered')
  end
  return in_references
end

--- Move the references of a single document to its end, with their headings
--- unnumbered. The references run from their heading to the next level 1
--- heading. The headings carry the class `unnumbered` rather than a raw block
--- that changes the numbering, because typst-extras then moves the appendix and
--- supplementary sections after them, and would take such a block along with
--- the section before the references.
--- @param blocks pandoc.Blocks|table Document blocks
--- @return pandoc.Blocks Blocks
function M.reorder(blocks)
  local kept = pandoc.Blocks({})
  local moved = pandoc.Blocks({})
  local in_references = false
  for _, block in ipairs(blocks) do
    in_references = mark_references(block, in_references)
    if in_references then
      moved:insert(block)
    else
      kept:insert(block)
    end
  end
  kept:extend(moved)
  return kept
end

--- Answer the `description` of the front matter of a book chapter, which
--- Quarto passes as a code block of class `quarto-title-block`.
--- Upstream: none filed (filters have no API for the chapter front matter)
--- Remove when: Quarto gives filters the front matter of a book chapter.
--- @param block pandoc.Block
--- @return string|nil Description
function M.title_block_description(block)
  if block.t ~= 'CodeBlock' or not block.classes:includes(TITLE_BLOCK_CLASS) then
    return nil
  end
  local description = pandoc.read(block.text, 'markdown').meta.description
  return description ~= nil and pandoc.utils.stringify(description) or nil
end

--- Answer the book item that a marker block announces.
--- Upstream: none filed (filters have no API for the type of a book item)
--- Remove when: Quarto gives filters the type of a book item.
--- @param block pandoc.Block
--- @return table|nil Book item, with `bookItemType`, or nil when the block is not a marker
local function book_item(block)
  if block.t ~= 'RawBlock' or block.format ~= 'html' then
    return nil
  end
  local encoded = block.text:match(BOOK_MARKER)
  if encoded == nil then
    return nil
  end
  local item = quarto.json.decode(quarto.base64.decode(encoded))
  return item.bookItemType ~= nil and item or nil
end

--- Answer whether a block holds a book item marker of type appendix: the
--- marker itself, or the part divider that Quarto wraps around it.
--- @param block pandoc.Block
--- @return boolean|nil `true` for an appendix, `false` for another book item, nil for no marker
local function appendix_marker(block)
  local blocks = block.t == 'Div' and block.content or { block }
  for _, inner in ipairs(blocks) do
    local item = book_item(inner)
    if item ~= nil then
      return item.bookItemType == 'appendix'
    end
  end
  return nil
end

--- Start the appendices of a book with the first appendix item, and mark the
--- headings of the references unnumbered. The start goes inside the part
--- divider that Quarto wraps around the marker, when there is one, so that it
--- comes after the blocks that typst-extras puts before the divider to end a
--- supplementary part, which restore the heading counter.
--- @param blocks pandoc.Blocks Document blocks
--- @return pandoc.Blocks|nil Blocks, or nil when the document is not a book
local function number_book(blocks)
  local result = pandoc.Blocks({})
  local is_book, in_appendix, in_references = false, false, false
  for _, block in ipairs(blocks) do
    local appendix = appendix_marker(block)
    if appendix ~= nil then
      is_book = true
      if appendix and not in_appendix then
        in_appendix = true
        local start = pandoc.RawBlock('typst', M.section_start('appendix'))
        if block.t == 'Div' then
          block.content:insert(1, start)
        else
          result:insert(start)
        end
      end
    end
    in_references = mark_references(block, in_references)
    result:insert(block)
  end
  return is_book and result or nil
end

--- Answer the text of a metadata value, with the text of raw inlines kept:
--- Quarto passes paths to Typst as raw Typst inlines.
--- @param value any Metadata value
--- @return string Text
local function raw_text(value)
  if pandoc.utils.type(value) == 'Inlines' then
    value = value:walk({ RawInline = function(raw) return pandoc.Str(raw.text) end })
  end
  return pandoc.utils.stringify(value)
end

--- Format a metadata list of bibliography files as a Typst array of strings.
--- @param value any `bibliography` metadata
--- @return string Typst array
local function bibliography_files(value)
  local files = pandoc.utils.type(value) == 'List' and value or { value }
  local quoted = {}
  for _, file in ipairs(files) do
    quoted[#quoted + 1] = escape.typst_string(raw_text(file))
  end
  return '(' .. table.concat(quoted, ', ') .. ',)'
end

--- Answer whether the document cites a source: a citation in the content or in the metadata, or a `nocite` entry.
--- @param doc pandoc.Pandoc
--- @return boolean
local function cites_something(doc)
  if doc.meta.nocite ~= nil then
    return true
  end
  local found = false
  doc:walk({
    Cite = function()
      found = true
    end,
  })
  return found
end

--- Place the bibliography in the `refs` div, with no title of its own, and
--- clear the `bibliography` metadata so the template does not add a second one.
--- The style is a quoted Typst string, because Quarto escapes the CSL path.
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/8710
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/11552
--- Remove when: the minimum Quarto version includes both fixes.
---
--- A document that cites nothing and has no `nocite` entry gets no bibliography at all: Quarto would write a
--- `#bibliography` call for the file, and Typst would print an empty "Bibliography" heading.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function place_bibliography(doc)
  if doc.meta.bibliography == nil then
    return doc
  end
  if not cites_something(doc) then
    doc.meta.bibliography = nil
    return doc
  end
  local placed = false
  local call = '#bibliography(' .. bibliography_files(doc.meta.bibliography) .. ', title: none'
  if doc.meta.csl ~= nil then
    call = call .. ', style: ' .. escape.typst_string(raw_text(doc.meta.csl))
  end
  call = call .. ')'
  doc.blocks = doc.blocks:walk({
    Div = function(div)
      if div.identifier == 'refs' and not placed then
        placed = true
        return pandoc.RawBlock('typst', call)
      end
    end,
  })
  if placed then
    doc.meta.bibliography = nil
  end
  return doc
end

--- Answer the value of a string metadata key.
--- @param meta table Document metadata
--- @param key string Key
--- @return string Value, empty when unset
local function meta_text(meta, key)
  return meta[key] ~= nil and pandoc.utils.stringify(meta[key]) or ''
end

--- Answer the Typst blocks that store the closing of
--- `extensions.mcanouil.closing` for the closing page or section: the title, the content
--- of `text` or `file`, and the links. A level-1 heading of the content is
--- nested, so it starts no chapter page.
--- @param meta table Document metadata
--- @return pandoc.Blocks Blocks, empty when the document has no closing
local function closing_blocks(meta)
  local value = kit.options(meta).closing
  if value == nil or value == false then
    return pandoc.Blocks({})
  end
  local model = closing.model(meta, kit.closing_parts(value), ctx)
  if model.content ~= nil then
    model.content = model.content:walk({
      Header = function(header)
        if header.level == 1 then
          header.classes:insert(chapters.NESTED_CLASS)
          return header
        end
      end,
    })
  end
  return closing.typst(model, ctx)
end

--- Answer the end matter at the top level: each part div gives way to its
--- heading and content, so a level-1 heading of a part is not nested and, in
--- the full layout of a report, starts a chapter page.
--- @param matter pandoc.Blocks Result of `end_matter.blocks`
--- @return pandoc.Blocks
local function top_level(matter)
  local blocks = pandoc.Blocks({})
  for _, block in ipairs(matter) do
    if block.t == 'Div' and block.classes:includes('kit-end-matter') then
      blocks:extend(block.content)
    else
      blocks:insert(block)
    end
  end
  return blocks
end

--- Add the closing of `extensions.mcanouil.closing` at the end of a Typst
--- document: a full report shows it on its closing page, any other type in a
--- closing section.
--- @param doc pandoc.Pandoc
--- @param full boolean Whether the document is a full report
local function add_closing(doc, full)
  local stored = closing_blocks(doc.meta)
  doc.blocks:extend(stored)
  if #stored > 0 and not full then
    doc.blocks:insert(pandoc.RawBlock('typst', '#context kit-closing-section(kit-closing-data.final())'))
  end
end

--- Add a references section at the end of a document that cites its
--- bibliography and has no `refs` div, so the end matter and the closing
--- section, which come at the end, follow the references.
--- @param doc pandoc.Pandoc
local function add_references(doc)
  if doc.meta.bibliography == nil then
    return
  end
  local cites, refs = false, false
  doc.blocks:walk({
    Cite = function() cites = true end,
    Div = function(div) refs = refs or div.identifier == 'refs' end,
  })
  if cites and not refs then
    doc.blocks:insert(pandoc.Header(1, pandoc.Inlines(ctx.label('section-title-references')),
      pandoc.Attr('', { 'references', 'unnumbered' })))
    doc.blocks:insert(pandoc.Div({}, pandoc.Attr('refs')))
  end
end

--- Arrange a Typst document: the references move to the end with their headings unnumbered, in every type,
--- the end matter of the types of `CLOSING_TYPES` follows them (with a references section added when the
--- document cites a bibliography but has no `refs` div), and the bibliography goes in the `refs` div. A book numbers its appendices instead.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function arrange(doc)
  if not quarto.doc.is_format('typst') then
    return doc
  end
  doc.blocks = number_book(doc.blocks) or M.reorder(doc.blocks)
  if CLOSING_TYPES[meta_text(doc.meta, 'mcanouil-type')] then
    local matter = top_level(end_matter.blocks(doc.meta, 'typst', { framed = true }, ctx))
    local closing_set = kit.options(doc.meta).closing
    if #matter > 0 or (closing_set ~= nil and closing_set ~= false) then
      add_references(doc)
    end
    doc.blocks = end_matter.place(doc.blocks, matter)
  end
  return place_bibliography(doc)
end

--- Answer the depth of the chapter contents of a full report, from
--- `extensions.mcanouil.chapter-toc-depth`.
--- @param meta table Document metadata
--- @return integer Depth
function M.chapter_toc_depth(meta)
  local depth = kit.options(meta)['chapter-toc-depth']
  return chapters.toc_depth({
    ['chapter-toc-depth'] = depth ~= nil and pandoc.utils.stringify(depth) or nil,
  }, ctx)
end

--- Mark the chapters of a Typst document, after typst-extras has moved the appendix and supplementary sections:
--- level-1 headings inside a block are nested. The types of `CLOSING_TYPES` get their closing first.
--- The full layout of a report also gets its parts, its chapters and the depth of its chapter contents as
--- `mcanouil-chapter-toc-depth`.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function mark_chapters(doc)
  if not quarto.doc.is_format('typst') then
    return doc
  end
  local doc_type = meta_text(doc.meta, 'mcanouil-type')
  local full = doc_type == 'report' and meta_text(doc.meta, 'mcanouil-layout') == 'full'
  if CLOSING_TYPES[doc_type] then
    add_closing(doc, full)
  end
  if full then
    doc.meta['mcanouil-chapter-toc-depth'] = tostring(M.chapter_toc_depth(doc.meta))
    doc.blocks = chapters.mark_chapters(chapters.mark_nested(chapters.mark_parts(doc.blocks)))
  else
    doc.blocks = chapters.mark_nested(doc.blocks)
  end
  return doc
end

--- Copy the `description` of the front matter of each book chapter to the
--- attributes of its heading, before Quarto expands the front matter.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc
local function capture_descriptions(doc)
  if not quarto.doc.is_format('typst') then
    return doc
  end
  local chapter = nil
  for _, block in ipairs(doc.blocks) do
    if block.t == 'Header' and block.level == 1 then
      chapter = block
    elseif chapter ~= nil then
      local description = M.title_block_description(block)
      if description ~= nil and chapter.attributes.description == nil then
        chapter.attributes.description = description
      end
      if block.t ~= 'RawBlock' then
        chapter = nil
      end
    end
  end
  return doc
end

--- @type table Filter step of the entry filter, before Quarto's own filters.
M.pre_filter = { Pandoc = ctx.guard(capture_descriptions) }

--- @type table Filter step of the closing filter, after Quarto's own filters.
M.filter = { Pandoc = ctx.guard(arrange) }

--- @type table Filter step of the final filter, after typst-extras.
M.chapters_filter = { Pandoc = ctx.guard(mark_chapters) }

return M
