--- @module "workshop"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Workshop blocks, solutions and terminal blocks
--- @description Gives the blocks of a workshop session (`.objectives`,
--- `.prerequisites`, `.exercise`, `.checkpoint` and `.solution`) to the
--- common `workshop.lua`, which numbers the exercises and their solutions,
--- resolves `@sol-` citations and writes the blocks in the mcanouil look: a
--- small label line, a square mark, and `mc-ws-theme` of
--- `typst/types/workshop-handout.typ` in Typst. Quarto reads a solution as a
--- `Proof` node; the common `from_proof` turns it into an answer. A solution
--- is a `<details>` disclosure in HTML, a block of the veil group `solutions`
--- in Reveal.js, and in Typst, after `extensions.mcanouil.solutions`:
--- collected at the end behind a "Solution: page n" link (`end`, the
--- default), in its exercise (`inline`), or left out (`hide`).
--- The common `terminal.lua` writes each `.terminal` code block of any
--- document type, with a prompt before each command line.

local kit = require('kit')
local ctx = kit.ctx
local workshop = kit.loader.common('workshop')
local terminal = kit.loader.common('terminal')
local document = require('document')
local preset = require('preset')

local M = {}

--- @type string Veil group of the solutions of a deck.
M.GROUP = 'solutions'

--- @type string Typst dictionary of the look of the workshop blocks.
local TYPST_THEME = 'mc-ws-theme'

--- @type 'html'|'revealjs'|'typst'|nil Output format, set by the detect step.
local format = nil

--- @type boolean True when the document is a workshop, set by the detect step.
local is_workshop = false

--- @type integer Number of terminal blocks so far.
local terminals = 0

--- @type string[] Style of the prompts of the terminal blocks, for the page head.
local terminal_css = {}

--- Read the session of a workshop with the common `workshop.session`.
--- @param meta table Document metadata
--- @return table Session: `text` ("Session 2 of 7") and `duration`, each when it is set
local function session(meta)
  local options = kit.options(meta)
  local value = options.session
  local settings = {
    duration = options.duration ~= nil and pandoc.utils.stringify(options.duration) or nil,
  }
  if type(value) == 'table' then
    settings.session = {
      number = document.session_number(meta),
      total = value.total ~= nil and pandoc.utils.stringify(value.total) or nil,
    }
  end
  return workshop.session(settings, ctx)
end

--- Answer the session of a workshop as text: "Session 2 of 7", or "Session 2"
--- when the total is not set.
--- @param meta table Document metadata
--- @return string|nil Text, or nil when the session number is not set
function M.session_text(meta)
  return session(meta).text
end

--- Answer the duration of a session for the title block partials of HTML and
--- Reveal.js, as a `label` and a `value`.
--- @param meta table Document metadata
--- @return table|nil Duration, or nil when it is not set
function M.duration_field(meta)
  local duration = session(meta).duration
  if duration == nil then
    return nil
  end
  return {
    label = pandoc.MetaInlines(pandoc.Inlines(ctx.label('kit-ws-duration'))),
    value = pandoc.MetaInlines(pandoc.Inlines(duration)),
  }
end

--- Answer how the PDF shows the solutions, `extensions.mcanouil.solutions`.
--- An unknown value stops the render.
--- @param meta table Document metadata
--- @return 'end'|'inline'|'hide'
local function solutions_mode(meta)
  local value = kit.options(meta).solutions
  local text = workshop.strip_rewrite(value ~= nil and pandoc.utils.stringify(value) or '')
  if text ~= '' and not pandoc.List(workshop.MODES):includes(text) then
    ctx.stop(string.format('unknown solutions "%s"; use %s.', text, table.concat(workshop.MODES, ', ')))
  end
  return workshop.answers_mode({ answers = text }, format, ctx)
end

--- Note the output format, and whether the document is a workshop in it.
--- @param meta table Document metadata
local function detect(meta)
  format = quarto.doc.is_format('typst') and 'typst'
    or quarto.doc.is_format('revealjs') and 'revealjs'
    or quarto.doc.is_format('html') and 'html'
    or nil
  local resolved = format and document.resolve(meta, 'mcanouil-' .. format)
  is_workshop = resolved ~= nil and resolved.type == 'workshop'
end

--- Turn the `Proof` node that Quarto makes of a `.solution` block, or of a
--- block with a `sol-` identifier, into an answer, in a workshop only.
--- @param proof table Quarto `Proof` node
--- @return pandoc.Div|nil Answer, or nil to keep the node
local function from_proof(proof)
  if not is_workshop then
    return nil
  end
  return workshop.from_proof(proof, { all = true })
end

--- Write a `.terminal` code block for the format. The block gets the
--- `kit-terminal` label as its code window title, unless it has a
--- `filename` or its own `code-window-auto-label`.
--- @param block pandoc.CodeBlock
--- @return pandoc.Block|pandoc.Blocks|nil
local function code_block(block)
  if format == nil then
    return nil
  end
  local lines = terminal.parse(block, ctx)
  if lines == nil then
    return nil
  end
  local label = ctx.label('kit-terminal')
  if format == 'typst' then
    if (block.attributes['code-window-auto-label'] or '') == '' then
      block.attributes['code-window-auto-label'] = label
    end
    return terminal.typst(lines, { block = block })
  end
  terminals = terminals + 1
  local result = terminal[format](lines, { block = block, index = terminals, label = label })
  if result.css ~= '' then
    terminal_css[#terminal_css + 1] = result.css
  end
  return result.block
end

--- Write the workshop blocks and the solutions of a workshop, and the style
--- of the terminal prompts of any document.
--- @param doc pandoc.Pandoc Document
--- @return pandoc.Pandoc|nil Document
local function arrange(doc)
  if #terminal_css > 0 then
    quarto.doc.include_text('in-header', '<style>\n' .. table.concat(terminal_css, '\n') .. '\n</style>')
  end
  if not is_workshop then
    return nil
  end
  local mode = solutions_mode(doc.meta)
  local writer = workshop.writer(format, {
    look = 'label',
    objectives = 'list',
    mode = mode,
    group = M.GROUP,
    dashed = preset.name(doc.meta) == 'terminal',
    theme = format == 'typst' and TYPST_THEME or nil,
  }, ctx)
  local blocks = workshop.number_exercises(doc.blocks, { session = document.session_number(doc.meta) })
  blocks = workshop.resolve_answer_refs(blocks, { mode = mode }, ctx)
  doc.blocks = writer.blocks(blocks)
  doc.blocks:extend(writer.finish())
  if writer.group_used then
    workshop.veil_group(doc.meta, M.GROUP, ctx.label('kit-ws-answers'))
  end
  if format == 'typst' then
    local current = session(doc.meta)
    doc.meta['mcanouil-session'] = current.text
    doc.meta['mcanouil-duration'] = current.duration
  end
  return doc
end

--- @type table[] Filter steps of the entry filter, in order: note the format
--- and the type, turn Quarto's solution proofs into answers, then write the
--- terminal blocks and the workshop blocks.
M.filters = {
  { Meta = ctx.guard(detect) },
  { Proof = ctx.guard(from_proof) },
  { CodeBlock = ctx.guard(code_block), Pandoc = ctx.guard(arrange) },
}

return M
