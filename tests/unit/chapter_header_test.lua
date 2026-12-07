local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local LABELS = { ['kit-in-this-chapter'] = 'In this chapter' }

--- Answer a heading with the number span that Quarto adds.
--- @param level integer
--- @param number string|nil
--- @param text string
--- @param id string
--- @param classes string[]|nil
--- @return pandoc.Header
local function heading(level, number, text, id, classes)
  local content = pandoc.Inlines({})
  if number then
    content:insert(pandoc.Span({ pandoc.Str(number) }, pandoc.Attr('', { 'header-section-number' })))
    content:insert(pandoc.Space())
  end
  content:insert(pandoc.Str(text))
  return pandoc.Header(level, content, pandoc.Attr(id, classes or {}))
end

local cases = {}

cases['chapter-header-insert-after-chapter'] = function()
  local module = loader.common('chapter-header')
  local blocks = pandoc.Blocks({
    heading(1, '1', 'One', 'one'),
    heading(2, '1.1', 'A', 'a'),
    heading(3, '1.1.1', 'Deep', 'deep'),
    heading(1, '2', 'Two', 'two'),
    pandoc.Para({ pandoc.Str('x') }),
  })
  local result = module.insert(blocks, 1, helpers.ctx(LABELS))
  equal(#result, 6, 'one list added, for the chapter with sections')
  equal(result[2].t, 'RawBlock', 'list right after the chapter heading')
  contains(result[2].text, 'aria-label="In this chapter, 1 One"', 'list named after its chapter')
  contains(result[2].text, 'href="#a"', 'section listed')
  equal(result[2].text:find('#deep', 1, true), nil, 'depth 1 leaves level 3 out')
end

cases['chapter-header-insert-depth-two'] = function()
  local module = loader.common('chapter-header')
  local blocks = pandoc.Blocks({ heading(1, '1', 'One', 'one'), heading(2, '1.1', 'A', 'a'),
    heading(3, '1.1.1', 'Deep', 'deep') })
  local html = module.insert(blocks, 2, helpers.ctx(LABELS))[2].text
  contains(html, '<li class="kit-chapter-contents-level-2"><a href="#deep">', 'level 2 entry')
end

cases['chapter-header-skips-unnumbered'] = function()
  local module = loader.common('chapter-header')
  local blocks = pandoc.Blocks({ heading(1, nil, 'Preface', 'preface'), heading(2, nil, 'A', 'a'),
    heading(1, '1', 'Refs', 'refs', { 'references' }), heading(2, '1.1', 'B', 'b') })
  equal(#module.insert(blocks, 2, helpers.ctx(LABELS)), 4, 'no list for unnumbered or references')
end

cases['chapter-header-bad-depth'] = function()
  local module = loader.common('chapter-header')
  raises(function() module.insert(pandoc.Blocks({}), 0, helpers.ctx(LABELS)) end,
    '[test] the chapter contents depth "0" is not valid', 'depth 0 stops')
  raises(function() module.insert(pandoc.Blocks({}), 1.5, helpers.ctx(LABELS)) end,
    'use a whole number of 1 or more', 'fraction stops')
end

cases['chapter-header-escapes-label'] = function()
  local module = loader.common('chapter-header')
  local html = module.html({ { level = 1, id = 'a', content = pandoc.Inlines({ pandoc.Str('A') }) } },
    'Fish & "chips"', 'x', nil)
  contains(html, 'Fish &amp; &quot;chips&quot;', 'label escaped')
  contains(html, 'aria-labelledby="x"', 'book list named by its title')
end

cases['chapter-header-book-kinds'] = function()
  local module = loader.common('chapter-header')
  local ctx = helpers.ctx(LABELS)
  local chapter = module.book(pandoc.Blocks({ heading(2, '3.1', 'A', 'a') }), 2, ctx)
  equal(chapter.kind, 'chapter', 'numbered sections make a chapter')
  contains(chapter.html, 'id="kit-chapter-contents"', 'title block list')
  equal(module.book(pandoc.Blocks({ heading(2, 'B.1', 'A', 'a') }), 2, ctx).kind, 'appendix', 'lettered sections')
  equal(module.book(pandoc.Blocks({ heading(1, '1', 'One', 'one') }), 2, ctx), nil, 'single document')
  equal(module.book(pandoc.Blocks({ heading(2, nil, 'A', 'a') }), 2, ctx), nil, 'no numbered section')
end

return cases
