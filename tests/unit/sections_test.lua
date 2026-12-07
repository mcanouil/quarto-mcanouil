require('lua-path')

local sections = require('sections')
local chapters = require('kit').loader.common('chapters')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

local function header(text, classes, attributes)
  return pandoc.Header(1, { pandoc.Str(text) }, pandoc.Attr('', classes or {}, attributes or {}))
end

local function para(text)
  return pandoc.Para({ pandoc.Str(text) })
end

local function texts(blocks)
  local out = {}
  for _, block in ipairs(blocks) do
    out[#out + 1] = block.t == 'RawBlock' and ('raw:' .. block.text:match('kit%-part%.update%("(%a+)"%)')) or pandoc.utils.stringify(block)
  end
  return table.concat(out, '|')
end

cases['sections-opens-chapter'] = function()
  assert_equal(sections.opens_chapter(header('Design')), true, 'numbered chapter')
  assert_equal(sections.opens_chapter(header('Preface', { 'unnumbered' })), false, 'unnumbered')
  assert_equal(sections.opens_chapter(header('References', { 'references' })), false, 'references')
  assert_equal(sections.opens_chapter(header('Listings', { 'appendix' })), true, 'appendix')
end

cases['sections-reorder'] = function()
  local blocks = {
    header('Intro'), para('a'),
    header('Listings', { 'appendix' }), para('b'),
    header('References', { 'references' }),
    header('Methods'), para('c'),
    header('Extra', { 'supplementary' }), para('d'),
  }
  assert_equal(
    texts(sections.reorder(blocks)),
    'Intro|a|Listings|b|Methods|c|Extra|d|References',
    'the references at the end; appendix and supplementary sections are left to typst-extras'
  )
  assert_equal(blocks[5].classes:includes('unnumbered'), true, 'the references heading is unnumbered')
  assert_equal(blocks[1].classes:includes('unnumbered'), false, 'a body heading stays numbered')
end

cases['sections-reorder-keeps-plain'] = function()
  local blocks = { header('Intro'), para('a') }
  assert_equal(texts(sections.reorder(blocks)), 'Intro|a', 'no special section')
end

cases['sections-start-numbering'] = function()
  assert_equal(sections.section_start('appendix'):find('numbering: "A.1"', 1, true) ~= nil, true, 'appendix A.1')
  assert_equal(sections.NUMBERING.supplementary, nil, 'supplementary numbering is left to typst-extras')
end

cases['sections-title-block-description'] = function()
  local block = pandoc.CodeBlock('---\ntitle: Design\ndescription: How it was set up.\n---\n', pandoc.Attr('', { 'quarto-title-block' }))
  assert_equal(sections.title_block_description(block), 'How it was set up.', 'description of the chapter front matter')
  assert_equal(sections.title_block_description(pandoc.CodeBlock('x')), nil, 'other code block')
end

local ABBREVIATIONS = { 'e.g.', 'i.e.', 'Dr.', 'etc.', 'Fig.' }

for _, abbreviation in ipairs(ABBREVIATIONS) do
  cases['chapters-intro-abbreviation-' .. abbreviation:gsub('%.', '')] = function()
    local first = pandoc.Para({
      pandoc.Str('See'), pandoc.Space(), pandoc.Str(abbreviation), pandoc.Space(), pandoc.Str('here.'),
      pandoc.Space(), pandoc.Str('Then'), pandoc.Space(), pandoc.Str('more.'),
    })
    local intro = chapters.intro({ header('Design'), first }, 1)
    assert_equal(pandoc.utils.stringify(intro), 'See ' .. abbreviation .. ' here.', 'the cut waits for the real full stop')
  end
end

cases['chapters-intro-abbreviation-bracket'] = function()
  local first = pandoc.Para({
    pandoc.Str('Some'), pandoc.Space(), pandoc.Str('(e.g.'), pandoc.Space(), pandoc.Str('this)'), pandoc.Space(),
    pandoc.Str('apply.'), pandoc.Space(), pandoc.Str('Then.'),
  })
  local intro = chapters.intro({ header('Design'), first }, 1)
  assert_equal(pandoc.utils.stringify(intro), 'Some (e.g. this) apply.', 'a bracket before the abbreviation does not matter')
end

cases['chapters-intro-abbreviation-sentence-end'] = function()
  local first = pandoc.Para({ pandoc.Str('It'), pandoc.Space(), pandoc.Str('ended.'), pandoc.Space(), pandoc.Str('Next.') })
  assert_equal(pandoc.utils.stringify(chapters.intro({ header('Design'), first }, 1)), 'It ended.', 'an ordinary word still ends the sentence')
end

return cases
