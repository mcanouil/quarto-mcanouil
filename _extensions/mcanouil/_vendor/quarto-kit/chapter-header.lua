--- @module "chapter-header"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief "In this chapter" list of an HTML report
--- @description An HTML report shows, after each numbered level-1 heading,
--- the list of the sections of its chapter, to a depth under the chapter
--- (label `kit-in-this-chapter`). In a book, each chapter is a page whose title
--- Quarto moves to the title block, so `book` answers the list of the page for
--- the title block instead. Run it after the Quarto filters, when the headings
--- carry their numbers.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local str = loader.vendor('string')

local M = {}

--- @type string Class of the span that holds the number of a heading.
local NUMBER_CLASS = 'header-section-number'

--- @class KitChapterEntry
--- @field level integer Level under the chapter, 1 for the first.
--- @field id string Identifier of the heading.
--- @field content pandoc.Inlines Text of the heading.

--- Answer the number of a heading, from the span that Quarto adds.
--- @param block pandoc.Block
--- @return string|nil Number, for example `1.2` or `A.1`
local function number_of(block)
  if block.t ~= 'Header' then
    return nil
  end
  for _, inline in ipairs(block.content) do
    if inline.t == 'Span' and inline.classes:includes(NUMBER_CLASS) then
      return pandoc.utils.stringify(inline)
    end
  end
  return nil
end

--- Answer whether a block opens a numbered chapter.
--- @param block pandoc.Block
--- @return boolean
local function opens_chapter(block)
  return block.t == 'Header' and block.level == 1
    and not block.classes:includes('unnumbered')
    and not block.classes:includes('references')
    and number_of(block) ~= nil
end

--- Answer the HTML of some inlines.
--- @param inlines pandoc.Inlines
--- @return string HTML
local function inline_html(inlines)
  return (pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), 'html'):gsub('%s+$', ''))
end

--- Check a depth.
--- @param depth any
--- @param ctx KitContext
local function check_depth(depth, ctx)
  if type(depth) ~= 'number' or depth < 1 or depth ~= math.floor(depth) then
    ctx.stop(string.format('the chapter contents depth "%s" is not valid; use a whole number of 1 or more.',
      tostring(depth)))
  end
end

--- Answer the sections of a chapter: the headings after a block, down to a
--- depth under the chapter, until the next heading of the chapter level.
--- @param blocks pandoc.Blocks Document blocks
--- @param from integer Index of the first block after the chapter heading
--- @param chapter_level integer Heading level of the chapter
--- @param depth integer Heading levels under the chapter to list
--- @return KitChapterEntry[]
function M.entries(blocks, from, chapter_level, depth)
  local entries = {}
  for index = from, #blocks do
    local block = blocks[index]
    if block.t == 'Header' then
      if block.level <= chapter_level then
        break
      end
      local level = block.level - chapter_level
      if level <= depth and block.identifier ~= '' then
        entries[#entries + 1] = { level = level, id = block.identifier, content = block.content }
      end
    end
  end
  return entries
end

--- Answer the list of the sections of a chapter, or nil when it has none.
--- In a book page the list is named by its title; after a chapter heading of
--- a single document, by its title and the chapter name, so each list has its
--- own name.
--- @param entries KitChapterEntry[]
--- @param label string Title of the list
--- @param id string Identifier of the title
--- @param chapter_name string|nil Number and title of the chapter, as text
--- @return string|nil HTML
function M.html(entries, label, id, chapter_name)
  if #entries == 0 then
    return nil
  end
  local items = {}
  for _, entry in ipairs(entries) do
    items[#items + 1] = string.format('<li class="kit-chapter-contents-level-%d"><a href="#%s">%s</a></li>',
      entry.level, str.escape_html(entry.id), inline_html(entry.content))
  end
  local name = chapter_name
    and string.format('aria-label="%s"', str.escape_html(label .. ', ' .. chapter_name))
    or string.format('aria-labelledby="%s"', str.escape_html(id))
  return table.concat({
    string.format('<nav class="kit-chapter-contents" %s>', name),
    string.format('<p class="kit-chapter-contents-title" id="%s">%s</p>', str.escape_html(id), str.escape_html(label)),
    '<ol>', table.concat(items), '</ol>',
    '</nav>',
  })
end

--- Answer the heading of a section wrapper of Quarto 2: a Div with the class
--- `section`, which starts with its heading and holds the identifier of it.
--- Engine status: workaround (q2).
--- Reason: after its filters, Quarto 2 wraps each section in a Div and moves the identifier of the heading to it.
--- Upstream: not filed
--- Remove when: q2 gives filters the headings as Quarto 1 does.
--- @param block pandoc.Block
--- @return pandoc.Header|nil Copy of the heading, with the identifier
local function section_heading(block)
  local heading = block.t == 'Div' and block.classes:includes('section') and block.content[1]
  if not heading or heading.t ~= 'Header' then
    return nil
  end
  heading = heading:clone()
  if heading.identifier == '' then
    heading.identifier = block.identifier
  end
  return heading
end

--- Open the section wrappers, so the headings are as Quarto 1 gives them.
--- @param blocks pandoc.Blocks|pandoc.Block[]
--- @param from integer|nil Index of the first block to read, 1 by default
--- @param result pandoc.Blocks|nil Blocks answered so far
--- @return pandoc.Blocks Blocks with each section heading before its content
local function open_sections(blocks, from, result)
  result = result or pandoc.Blocks({})
  for index = from or 1, #blocks do
    local block = blocks[index]
    local heading = section_heading(block)
    if heading then
      result:insert(heading)
      open_sections(block.content, 2, result)
    else
      result:insert(block)
    end
  end
  return result
end

--- Insert the list of its sections after each numbered level-1 heading of a
--- single document, when the chapter has sections to list. The list of a
--- chapter in a section wrapper goes into the wrapper.
--- @param blocks pandoc.Blocks Document blocks
--- @param depth integer Heading levels under the chapter to list
--- @param ctx KitContext
--- @return pandoc.Blocks Blocks
function M.insert(blocks, depth, ctx)
  check_depth(depth, ctx)
  local label = ctx.label('kit-in-this-chapter')
  local function list_of(chapter, following, from)
    local html = M.html(M.entries(following, from, 1, depth), label,
      'kit-chapter-contents-' .. chapter.identifier, pandoc.utils.stringify(chapter.content))
    return html and pandoc.RawBlock('html', html)
  end
  local result = pandoc.Blocks({})
  for index, block in ipairs(blocks) do
    local wrapped = section_heading(block)
    if wrapped and opens_chapter(wrapped) then
      local list = list_of(wrapped, open_sections(block.content, 2), 1)
      if list then
        block = block:clone()
        block.content:insert(2, list)
      end
      result:insert(block)
    else
      result:insert(block)
      local list = opens_chapter(block) and list_of(block, blocks, index + 1)
      if list then
        result:insert(list)
      end
    end
  end
  return result
end

--- Answer the kind of a book page: `chapter` when its sections are numbered,
--- `appendix` when they are lettered, nil for a page with numbered level-1
--- headings of its own (a single document) or with no numbered section.
--- @param blocks pandoc.Blocks Document blocks
--- @return 'chapter'|'appendix'|nil
function M.page_kind(blocks)
  for _, block in ipairs(blocks) do
    if block.t == 'Header' and block.level == 1 and number_of(block) ~= nil then
      return nil
    end
  end
  for _, block in ipairs(blocks) do
    local number = number_of(block)
    if number ~= nil then
      return number:match('^%a') and 'appendix' or 'chapter'
    end
  end
  return nil
end

--- Answer the list of a book page for the title block, and the kind of the
--- page, or nil when the page is not a chapter or an appendix.
--- @param blocks pandoc.Blocks Document blocks
--- @param depth integer Heading levels under the chapter to list
--- @param ctx KitContext
--- @return { kind: 'chapter'|'appendix', html: string|nil }|nil
function M.book(blocks, depth, ctx)
  check_depth(depth, ctx)
  blocks = open_sections(blocks)
  local kind = M.page_kind(blocks)
  if kind == nil then
    return nil
  end
  return {
    kind = kind,
    html = M.html(M.entries(blocks, 1, 1, depth), ctx.label('kit-in-this-chapter'), 'kit-chapter-contents'),
  }
end

return M
