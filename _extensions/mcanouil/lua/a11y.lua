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
--- their state as alternative text, with `common/lua/typst-pdfua.lua`.

local kit = require('kit')

local ctx = kit.ctx
local typst_pdfua = kit.loader.common('typst-pdfua')
local alt_text = kit.loader.vendor('alt-text')

local M = {}

--- Write the labels element of an HTML page.
--- @return nil
local function on_meta()
  if quarto.doc.is_format('html') and not quarto.doc.is_format('revealjs') then
    -- Escape every `<`, so the text cannot open a comment or a tag inside the script.
    local json = quarto.json.encode(kit.labels()):gsub('<', '\\u003c')
    quarto.doc.include_text('in-header', '<script id="kit-labels" type="application/json">' .. json .. '</script>')
  end
  return nil
end

--- Rewrite a task list of a Typst document. The size and corner radius of
--- the boxes come from `mc-task-box` in `typst/lib/styles.typ`.
--- @param list pandoc.BulletList
--- @return pandoc.Blocks|nil
local function on_bullet_list(list)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  return typst_pdfua.task_lists({ list }, nil, ctx)
end

--- @type table Filter step of the alt text warning.
M.alt_text_filter = alt_text.filter(ctx.name)

--- @type table Filter step of the labels element and the task lists.
M.filter = { Meta = ctx.guard(on_meta), BulletList = ctx.guard(on_bullet_list) }

return M
