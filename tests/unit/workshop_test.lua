--- Unit tests of `common/lua/workshop.lua`.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local workshop = helpers.loader.common('workshop')
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local LABELS = {
  ['kit-duration-minutes'] = '{m} min',
  ['kit-duration-hours'] = '{h} h',
  ['kit-duration-hours-minutes'] = '{h} h {m} min',
  ['kit-ws-objectives'] = 'Objectives',
  ['kit-ws-prerequisites'] = 'Prerequisites',
  ['kit-ws-exercise'] = 'Exercise',
  ['kit-ws-checkpoint'] = 'Checkpoint',
  ['kit-ws-answer'] = 'Answer',
  ['kit-ws-answers'] = 'Answers',
  ['kit-ws-answer-page'] = 'Answer: page {page}',
  ['kit-ws-session'] = 'Session',
  ['kit-ws-session-of'] = 'Session {number} of {total}',
}

local NBSP = '\u{00A0}'

local cases = {}

--- @param classes string[]
--- @param attributes table|nil
--- @param content table|nil
--- @param identifier string|nil
--- @return pandoc.Div
local function div(classes, attributes, content, identifier)
  return pandoc.Div(content or { pandoc.Para('Body') }, pandoc.Attr(identifier or '', classes, attributes or {}))
end

cases['workshop-parse-duration'] = function()
  equal(workshop.parse_duration('25 min'), 25, 'minutes')
  equal(workshop.parse_duration('25min'), 25, 'minutes, no space')
  equal(workshop.parse_duration('40'), 40, 'bare number')
  equal(workshop.parse_duration('1 h'), 60, 'hours')
  equal(workshop.parse_duration(' 1h30min '), 90, 'hours and minutes')
  local minutes, text = workshop.parse_duration(' Half a day ')
  equal(minutes, nil, 'free text')
  equal(text, 'Half a day', 'free text kept')
end

cases['workshop-format-duration'] = function()
  local ctx = helpers.ctx(LABELS)
  equal(workshop.format_duration(25, ctx), '25' .. NBSP .. 'min', 'minutes')
  equal(workshop.format_duration(120, ctx), '2' .. NBSP .. 'h', 'hours')
  equal(workshop.format_duration(90, ctx), '1' .. NBSP .. 'h' .. NBSP .. '30' .. NBSP .. 'min', 'both')
end

cases['workshop-strip-rewrite'] = function()
  equal(workshop.strip_rewrite('../../hide'), 'hide', 'parents')
  equal(workshop.strip_rewrite('./end'), 'end', 'current')
  equal(workshop.strip_rewrite('inline'), 'inline', 'plain')
end

cases['workshop-block-kind'] = function()
  equal(workshop.block_kind({ 'exercise' }), 'exercise', 'exercise')
  equal(workshop.block_kind(pandoc.List({ 'x', 'checkpoint' })), 'checkpoint', 'list')
  equal(workshop.block_kind({ 'exercise', 'answer' }), 'answer', 'answer first')
  equal(workshop.block_kind({ 'objectives' }), 'objectives', 'objectives')
  equal(workshop.block_kind({ 'prerequisites' }), 'prerequisites', 'prerequisites')
  equal(workshop.block_kind({ 'note' }), nil, 'other')
end

cases['workshop-objectives'] = function()
  local ctx = helpers.ctx(LABELS)
  local block = div({ 'objectives' }, { duration = '10 min' }, {
    pandoc.Para('Intro'),
    pandoc.BulletList({ { pandoc.Plain('One') } }),
  })
  local read = workshop.objectives(block, ctx)
  equal(read.title, 'Objectives', 'title')
  equal(read.list, 2, 'list position')
  equal(read.time, '10' .. NBSP .. 'min', 'time')
end

cases['workshop-objectives-no-list-warns'] = function()
  local ctx, warnings = helpers.ctx(LABELS)
  local read = workshop.objectives(div({ 'objectives' }, { title = 'Goals' }), ctx)
  equal(read.list, nil, 'no list')
  equal(read.title, 'Goals', 'own title')
  contains(warnings[1], 'has no bullet list', 'warning')
end

cases['workshop-number-exercises'] = function()
  local ctx = helpers.ctx(LABELS)
  local blocks = pandoc.Blocks({
    div({ 'answer' }, nil, nil, 'ans-early'),
    div({ 'exercise' }, { title = 'Add a page', format = 'pairs', duration = '15 min' }, {
      div({ 'answer' }, { name = 'Worked' }, nil, 'sol-a'),
    }),
    div({ 'exercise' }),
    div({ 'answer' }, { title = 'Answer' }, nil, 'ans-b'),
  })
  workshop.number_exercises(blocks, { session = '2' })
  equal(blocks[1].attributes['kit-number'], nil, 'answer before any exercise')
  equal(blocks[2].attributes['kit-number'], '2.1', 'first exercise')
  equal(blocks[2].content[1].attributes['kit-number'], '2.1', 'nested answer')
  equal(blocks[4].attributes['kit-number'], '2.2', 'answer after exercise')
  local head = workshop.head(blocks[2], 'exercise', ctx)
  equal(head.title, 'Exercise 2.1 · Add a page · pairs', 'exercise title')
  equal(head.time, '15' .. NBSP .. 'min', 'exercise time')
  equal(workshop.head(blocks[2].content[1], 'answer', ctx).title, 'Answer 2.1 · Worked', 'answer title')
  equal(workshop.head(blocks[4], 'answer', ctx).title, 'Answer 2.2', 'title equal to label dropped')
  equal(workshop.head(blocks[1], 'answer', ctx).title, 'Answer', 'unnumbered answer')
end

cases['workshop-number-several-answers'] = function()
  local ctx = helpers.ctx(LABELS)
  local blocks = pandoc.Blocks({
    div({ 'exercise' }, nil, {
      div({ 'answer' }, { title = 'Hint' }),
    }),
    div({ 'answer' }),
    div({ 'answer' }, { title = 'Other way' }),
    div({ 'exercise' }),
    div({ 'answer' }),
  })
  workshop.number_exercises(blocks, { session = '3' })
  equal(blocks[1].content[1].attributes['kit-number'], '3.1.1', 'first of three answers')
  equal(blocks[2].attributes['kit-number'], '3.1.2', 'second answer')
  equal(blocks[3].attributes['kit-number'], '3.1.3', 'third answer')
  equal(blocks[5].attributes['kit-number'], '3.2', 'only answer keeps the exercise number')
  equal(workshop.head(blocks[1].content[1], 'answer', ctx).title, 'Answer 3.1.1 · Hint', 'first title')
  equal(workshop.head(blocks[3], 'answer', ctx).title, 'Answer 3.1.3 · Other way', 'third title')
end

cases['workshop-block-duration-warns'] = function()
  local ctx, warnings = helpers.ctx(LABELS)
  local head = workshop.head(div({ 'checkpoint' }, { duration = 'a while' }), 'checkpoint', ctx)
  equal(head.time, 'a while', 'free text kept')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], 'the duration "a while" of a .checkpoint block is no duration', 'warning')
  workshop.head(div({ 'exercise' }, { duration = '1h30min' }), 'exercise', ctx)
  equal(#warnings, 1, 'a duration that parses does not warn')
  workshop.session({ duration = 'Half a day' }, ctx)
  equal(#warnings, 1, 'a session duration can be free text')
end

cases['workshop-answers-mode'] = function()
  local ctx = helpers.ctx(LABELS)
  equal(workshop.answers_mode({}, 'typst', ctx), 'end', 'default')
  equal(workshop.answers_mode({ answers = '../hide' }, 'typst', ctx), 'hide', 'rewritten path')
  equal(workshop.answers_mode({ answers = 'hide' }, 'html', ctx), 'inline', 'html keeps answers in place')
  raises(function() workshop.answers_mode({ answers = 'later' }, 'typst', ctx) end,
    'unknown answers mode "later"; use end, inline, hide.', 'unknown mode')
end

cases['workshop-resolve-answer-refs'] = function()
  local ctx, warnings = helpers.ctx(LABELS)
  local function cite(...)
    local citations = {}
    for _, id in ipairs({ ... }) do
      citations[#citations + 1] = pandoc.Citation(id, 'NormalCitation')
    end
    return pandoc.Cite({ pandoc.Str('x') }, citations)
  end
  local blocks = pandoc.Blocks({
    div({ 'exercise' }, nil, { div({ 'answer' }, nil, nil, 'sol-a') }),
    div({ 'answer' }, nil, nil, 'ans-b'),
    pandoc.Para({ cite('sol-a'), pandoc.Space(), cite('sol-a', 'ans-b'), pandoc.Space(), cite('sol-a', 'fig-x') }),
  })
  workshop.number_exercises(blocks)
  blocks = workshop.resolve_answer_refs(blocks, {}, ctx)
  local para = blocks[3]
  equal(para.content[1].t, 'Link', 'single citation becomes a link')
  equal(para.content[1].target, '#sol-a', 'target')
  equal(pandoc.utils.stringify(para.content[1]), 'Answer 1.1', 'link text')
  equal(pandoc.utils.stringify(para), 'Answer 1.1 Answer 1.1, Answer 1.2 x', 'list joined, mixed kept')
  equal(#warnings, 1, 'mixed citation warns')
  contains(warnings[1], '[@sol-a; @fig-x]', 'warning names the citation')
  local hidden = workshop.resolve_answer_refs(pandoc.Blocks({
    div({ 'answer' }, nil, nil, 'ans-c'),
    pandoc.Para({ cite('ans-c') }),
  }), { mode = 'hide' }, ctx)
  equal(hidden[2].content[1].t, 'Str', 'hide keeps the label only')
end

cases['workshop-session'] = function()
  local ctx = helpers.ctx(LABELS)
  local full = workshop.session({ session = { number = '2', total = '7' }, duration = '1 h 30 min' }, ctx)
  equal(full.text, 'Session 2 of 7', 'with total')
  equal(full.duration, '1' .. NBSP .. 'h' .. NBSP .. '30' .. NBSP .. 'min', 'parsed duration')
  local short = workshop.session({ session = { number = '3' }, duration = 'Half a day' }, ctx)
  equal(short.text, 'Session 3', 'without total')
  equal(short.duration, 'Half a day', 'free text duration')
  local none = workshop.session({}, ctx)
  equal(none.text, nil, 'no session')
  equal(none.duration, nil, 'no duration')
end

cases['workshop-from-proof'] = function()
  local proof = {
    type = 'Solution',
    identifier = 'sol-a',
    name = pandoc.Inlines('Worked'),
    div = div({ 'solution', 'extra' }, { key = 'v' }),
  }
  equal(workshop.from_proof(proof), nil, 'a .solution stays by default')
  local answer = workshop.from_proof(proof, { all = true })
  equal(answer.identifier, 'sol-a', 'identifier')
  equal(answer.classes[1], 'answer', 'answer class first')
  equal(answer.classes:includes('solution'), false, 'solution class dropped')
  equal(answer.classes:includes('extra'), true, 'other class kept')
  equal(answer.attributes.name, 'Worked', 'name')
  equal(answer.attributes.key, 'v', 'attribute kept')
  local marked = workshop.from_proof({ type = 'Solution', identifier = 'sol-b', div = div({ 'answer' }) })
  equal(marked.classes[1], 'answer', 'an .answer with a sol- id becomes an answer')
  equal(workshop.from_proof({ type = 'Proof', div = div({ 'answer' }) }), nil, 'other proof kept')
end

cases['workshop-veil-group'] = function()
  local meta = {}
  workshop.veil_group(meta, 'answers', 'Answers')
  workshop.veil_group(meta, 'answers', 'Answers')
  equal(#meta.extensions.veil.groups, 1, 'declared once')
  equal(pandoc.utils.stringify(meta.extensions.veil.groups[1].name), 'answers', 'name')
end

cases['workshop-number-tables-and-definitions'] = function()
  local table_block = pandoc.utils.from_simple_table(pandoc.SimpleTable(
    {}, { pandoc.AlignDefault }, { 0 }, { {} }, { { { div({ 'exercise' }) } } }
  ))
  local definitions = pandoc.DefinitionList({ { { pandoc.Str('Term') }, { { div({ 'exercise' }) } } } })
  local blocks = pandoc.Blocks({ table_block, definitions })
  workshop.number_exercises(blocks)
  local found = {}
  blocks:walk({
    Div = function(d)
      found[#found + 1] = d.attributes['kit-number']
    end,
  })
  equal(found[1], '1', 'exercise in a table cell')
  equal(found[2], '2', 'exercise in a definition')
end

cases['workshop-writer-keeps-attributes-of-other-kinds'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('html', {}, ctx)
  local blocks = pandoc.Blocks({
    div({ 'checkpoint' }, { format = 'handout', name = 'n1' }),
    div({ 'exercise' }, { format = 'pairs', name = 'n2' }),
  })
  workshop.number_exercises(blocks)
  local html = pandoc.write(pandoc.Pandoc(writer.blocks(blocks)), 'html', { wrap_text = 'none' })
  contains(html, 'data-format="handout"', 'format kept on a checkpoint')
  contains(html, 'name="n1"', 'name kept on a checkpoint')
  contains(html, 'name="n2"', 'name kept on an exercise')
  equal(html:find('data-format="pairs"', 1, true), nil, 'format of an exercise goes in its head')
end

cases['workshop-writer-html'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('html', { duration = '1 h' }, ctx)
  local blocks = pandoc.Blocks({
    div({ 'objectives' }, nil, { pandoc.BulletList({ { pandoc.Plain('Read') } }) }, 'goals'),
    div({ 'exercise', 'extra' }, { title = 'Try', ['data-x'] = '1' }),
    div({ 'answer' }, nil, nil, 'ans-a'),
  })
  workshop.number_exercises(blocks)
  local html = pandoc.write(pandoc.Pandoc(writer.blocks(blocks)), 'html', { wrap_text = 'none' })
  contains(html, '<div id="goals" class="kit-ws kit-ws-objectives kit-ws-band" role="group" aria-labelledby="kit-ws-label-1">', 'objectives group')
  contains(html, '<span class="kit-ws-time">1 h</span>', 'session duration on objectives')
  contains(html, 'data-kit-objective="o-', 'checkbox')
  contains(html, 'class="kit-ws kit-ws-exercise kit-ws-band extra"', 'exercise classes')
  contains(html, 'data-x="1"', 'author attribute kept')
  contains(html, '<span class="kit-ws-title">Exercise 1 · Try</span>', 'exercise title')
  contains(html, '<details class="kit-ws kit-ws-answer kit-ws-band" id="ans-a">', 'answer disclosure')
  equal(#writer.finish(), 0, 'nothing at the end')
end

cases['workshop-writer-revealjs'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('revealjs', { look = 'label' }, ctx)
  local out = writer.blocks(pandoc.Blocks({
    div({ 'objectives' }, nil, { pandoc.BulletList({ { pandoc.Plain('Read') } }) }),
    div({ 'answer' }),
  }))
  local html = pandoc.write(pandoc.Pandoc(out), 'html', { wrap_text = 'none' })
  contains(html, 'kit-ws-box', 'objective box')
  contains(html, 'class="kit-ws kit-ws-answer kit-ws-label veil" role="group"', 'veil answer')
  contains(html, 'group="answers"', 'veil group')
  equal(writer.group_used, true, 'group used')
end

cases['workshop-writer-body-starts-with-heading'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('revealjs', {}, ctx)
  local blocks = pandoc.Blocks({
    div({ 'exercise' }, nil, { pandoc.Header(3, 'Steps', pandoc.Attr('steps')), pandoc.Para('Body') }),
    div({ 'answer' }, { name = 'Worked' }, { pandoc.Header(3, 'Step by step', pandoc.Attr('step')), pandoc.Para('Text') }),
  })
  workshop.number_exercises(blocks)
  local html = pandoc.write(pandoc.Pandoc(writer.blocks(blocks)), 'revealjs', { slide_level = 2, wrap_text = 'none' })
  local _, sections = html:gsub('<section', '')
  equal(sections, 1, 'one slide, no body turned into a section')
  contains(html, '<h3 id="steps">Steps</h3>', 'exercise heading kept')
  contains(html, '<h3 id="step">Step by step</h3>', 'answer heading kept')
end

cases['workshop-writer-typst-end'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('typst', { mode = 'end' }, ctx)
  local blocks = pandoc.Blocks({
    div({ 'exercise' }, nil, { div({ 'answer' }, nil, nil, 'sol-a') }),
    div({ 'answer' }),
  })
  workshop.number_exercises(blocks)
  local out = pandoc.write(pandoc.Pandoc(writer.blocks(blocks)), 'typst')
  contains(out, '#kit-ws-block("exercise", "Exercise 1", [', 'exercise call')
  contains(out, '#kit-ws-answer-link(<sol-a>, label: "Answer: page {page}")', 'link to answer')
  contains(out, '#kit-ws-answer-link(<kit-answer-2>', 'generated target')
  local tail = pandoc.write(pandoc.Pandoc(writer.finish()), 'typst')
  contains(tail, '#kit-ws-answers-heading("Answers")', 'answers heading')
  contains(tail, '#heading(level: 2, numbering: none, "Answer 1.1") <sol-a>', 'answer heading')
  contains(tail, '#heading(level: 2, numbering: none, "Answer 1.2") <kit-answer-2>', 'second answer heading')
end

cases['workshop-writer-typst-hide'] = function()
  local ctx, warnings = helpers.ctx(LABELS)
  local writer = workshop.writer('typst', { mode = 'hide' }, ctx)
  local out = writer.blocks(pandoc.Blocks({
    div({ 'answer' }, nil, nil, 'ans-a'),
    pandoc.Para({ pandoc.Link('see', '#ans-a') }),
  }))
  equal(#out, 1, 'answer left out')
  equal(out[1].content[1].t, 'Str', 'link unwrapped')
  contains(warnings[1], '"#ans-a" is text only', 'warning')
end

cases['workshop-writer-typst-inline'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('typst', { mode = 'inline', look = 'label' }, ctx)
  local out = pandoc.write(pandoc.Pandoc(writer.blocks(pandoc.Blocks({ div({ 'answer' }, nil, nil, 'ans-a') }))), 'typst')
  contains(out, '], ("dashed": false, "look": "label")) <ans-a>', 'inline answer with label')
end

cases['workshop-writer-typst-theme'] = function()
  local ctx = helpers.ctx(LABELS)
  local writer = workshop.writer('typst', { mode = 'inline', theme = 'my-theme' }, ctx)
  local out = pandoc.write(pandoc.Pandoc(writer.blocks(pandoc.Blocks({
    div({ 'objectives' }, nil, { pandoc.BulletList({ { pandoc.Plain('Read.') } }) }),
    div({ 'answer' }, nil, nil, 'ans-a'),
  }))), 'typst')
  contains(out, '#kit-ws-objectives(theme: my-theme)[', 'objectives theme')
  contains(out, '], ("dashed": false, "look": "band", theme: my-theme)) <ans-a>', 'block theme')
  raises(function() workshop.writer('typst', { theme = 'a b' }, ctx) end, 'no Typst identifier', 'bad theme')
end

return cases
