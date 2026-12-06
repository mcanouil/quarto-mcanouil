--- @module "a11y"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Wire the common accessibility files into mcanouil
--- @description Warns once for each figure or image with no alt text, with
--- the vendored `alt-text.lua`.
--- An HTML page gets the `#kit-labels` element, which
--- `common/html/a11y-document.html` reads.
--- In Typst, each task list becomes a `kit-task-list` call whose boxes give
--- their state as alternative text, with `common/lua/typst-pdfua.lua`, in the
--- size and corner radius of the preset.

local kit = require('kit')
local preset = require('preset')

local ctx = kit.ctx
local typst_pdfua = kit.loader.common('typst-pdfua')
local alt_text = kit.loader.vendor('alt-text')

local M = {}

--- @type string Height of a task box, as a Typst length.
local TASK_SIZE = '0.85em'

--- @type table<string, string> Corner radius of a task box for each preset, as a Typst length.
--- The values are those of the 16-unit box of the earlier drawing at `TASK_SIZE`:
--- 2 units in gold and 3 units in quarto.
M.TASK_RADIUS = { gold = '0.10625em', mono = '0pt', quarto = '0.159375em', terminal = '0pt' }

--- @type table|nil Settings of the task lists, read in the metadata step.
local task_settings = nil

--- Write the labels element of an HTML page, or read the task list settings
--- of a Typst document.
--- @param meta pandoc.Meta
--- @return nil
local function on_meta(meta)
  if quarto.doc.is_format('typst') then
    task_settings = { size = TASK_SIZE, radius = M.TASK_RADIUS[preset.name(meta)] }
  elseif quarto.doc.is_format('html') and not quarto.doc.is_format('revealjs') then
    -- Escape every `<`, so the text cannot open a comment or a tag inside the script.
    local json = quarto.json.encode(kit.labels()):gsub('<', '\\u003c')
    quarto.doc.include_text('in-header', '<script id="kit-labels" type="application/json">' .. json .. '</script>')
  end
  return nil
end

--- Rewrite the task lists of a Typst document.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function on_pandoc(doc)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  doc.blocks = typst_pdfua.task_lists(doc.blocks, task_settings, ctx)
  return doc
end

--- @type table Filter step of the alt text warning.
M.alt_text_filter = alt_text.filter(ctx.name)

--- @type table Filter step of the labels element and the task lists.
M.filter = { Meta = ctx.guard(on_meta), Pandoc = ctx.guard(on_pandoc) }

return M
