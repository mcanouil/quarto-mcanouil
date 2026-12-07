require('lua-path')

local sections = require('sections')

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
    out[#out + 1] = block.t == 'RawBlock' and ('raw:' .. block.text:match('mc%-part%.update%("(%a+)"%)')) or pandoc.utils.stringify(block)
  end
  return table.concat(out, '|')
end

cases['sections-intro-description'] = function()
  local blocks = { header('Design', {}, { description = 'How it was set up.' }), para('First.') }
  assert_equal(pandoc.utils.stringify(sections.intro(blocks, 1)), 'How it was set up.', 'description wins')
end

cases['sections-intro-paragraph'] = function()
  local blocks = { header('Design'), pandoc.CodeBlock('x'), para('First.'), para('Second.') }
  assert_equal(pandoc.utils.stringify(sections.intro(blocks, 1)), 'First.', 'first paragraph')
end

cases['sections-intro-first-sentence'] = function()
  local first = pandoc.Para({
    pandoc.Str('As'), pandoc.Space(), pandoc.Emph({ pandoc.Str('before') }), pandoc.Space(),
    pandoc.RawInline('typst', '#cite(<a>)'), pandoc.Str('.'), pandoc.Space(), pandoc.Str('Then'), pandoc.Space(), pandoc.Str('more.'),
  })
  local intro = sections.intro({ header('Design'), first }, 1)
  assert_equal(#intro, 6, 'the inlines up to the first full stop')
  assert_equal(intro[3].t, 'Emph', 'emphasis kept')
  assert_equal(intro[5].t, 'RawInline', 'citation kept')
end

cases['sections-intro-typst'] = function()
  local markup = sections.typst_markup(pandoc.Inlines({ pandoc.Str('A'), pandoc.Space(), pandoc.Emph({ pandoc.Str('b') }), pandoc.Str('.') }))
  assert_equal(markup, 'A #emph[b].', 'Typst markup with no trailing space')
end

cases['sections-opens-chapter'] = function()
  assert_equal(sections.opens_chapter(header('Design')), true, 'numbered chapter')
  assert_equal(sections.opens_chapter(header('Preface', { 'unnumbered' })), false, 'unnumbered')
  assert_equal(sections.opens_chapter(header('References', { 'references' })), false, 'references')
  assert_equal(sections.opens_chapter(header('Listings', { 'appendix' })), true, 'appendix')
end

cases['sections-intro-none'] = function()
  local blocks = { header('Design'), pandoc.Header(2, { pandoc.Str('Sub') }), para('Under a section.') }
  assert_equal(sections.intro(blocks, 1), nil, 'no paragraph before the next heading')
end

cases['sections-toc-depth-default'] = function()
  assert_equal(sections.chapter_toc_depth({}), 2, 'default depth')
end

cases['sections-toc-depth-value'] = function()
  local meta = { extensions = { mcanouil = { ['chapter-toc-depth'] = pandoc.MetaString('1') } } }
  assert_equal(sections.chapter_toc_depth(meta), 1, 'user depth')
end

cases['sections-toc-depth-invalid'] = function()
  local meta = { extensions = { mcanouil = { ['chapter-toc-depth'] = pandoc.MetaString('zero') } } }
  local ok, err = pcall(sections.chapter_toc_depth, meta)
  assert_equal(ok, false, 'invalid depth fails')
  assert_equal(tostring(err):find('chapter-toc-depth', 1, true) ~= nil, true, 'message names the option')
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
  cases['sections-intro-abbreviation-' .. abbreviation:gsub('%.', '')] = function()
    local first = pandoc.Para({
      pandoc.Str('See'), pandoc.Space(), pandoc.Str(abbreviation), pandoc.Space(), pandoc.Str('here.'),
      pandoc.Space(), pandoc.Str('Then'), pandoc.Space(), pandoc.Str('more.'),
    })
    local intro = sections.intro({ header('Design'), first }, 1)
    assert_equal(pandoc.utils.stringify(intro), 'See ' .. abbreviation .. ' here.', 'the cut waits for the real full stop')
  end
end

cases['sections-intro-abbreviation-bracket'] = function()
  local first = pandoc.Para({
    pandoc.Str('Some'), pandoc.Space(), pandoc.Str('(e.g.'), pandoc.Space(), pandoc.Str('this)'), pandoc.Space(),
    pandoc.Str('apply.'), pandoc.Space(), pandoc.Str('Then.'),
  })
  local intro = sections.intro({ header('Design'), first }, 1)
  assert_equal(pandoc.utils.stringify(intro), 'Some (e.g. this) apply.', 'a bracket before the abbreviation does not matter')
end

cases['sections-intro-abbreviation-sentence-end'] = function()
  local first = pandoc.Para({ pandoc.Str('It'), pandoc.Space(), pandoc.Str('ended.'), pandoc.Space(), pandoc.Str('Next.') })
  assert_equal(pandoc.utils.stringify(sections.intro({ header('Design'), first }, 1)), 'It ended.', 'an ordinary word still ends the sentence')
end

return cases
