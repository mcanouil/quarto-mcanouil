--- @module "kit"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief The common modules and the one context of mcanouil
--- @description Loads the common loader once and builds the context that
--- every module shares: each message reads `[mcanouil] ...`, `ctx.stop`
--- stops the render inside a step that `ctx.guard` wraps, and `ctx.label`
--- answers a label in the document language. A label of Quarto's language
--- table wins, so a document can replace a `kit-*` label as it replaces a
--- Quarto label; the other labels come from `_vendor/quarto-kit/`, then from the
--- `_language*.yml` files of the extension, with an English fallback.
--- Typst gets every label as the `kit-labels` dictionary, where the abstract
--- and keywords labels follow Quarto's labels of the document.

--- @type string Directory of the extension, the parent of `lua/`.
local EXTENSION_DIR = debug.getinfo(1, 'S').source:match('^@(.*)[/\\]lua[/\\][^/\\]+$')

local loader = dofile(EXTENSION_DIR .. '/_vendor/quarto-kit/loader.lua')
local escape = loader.common('escape')

local M = { loader = loader, dir = EXTENSION_DIR }

local labels = loader.common('labels').lazy({ loader.common_dir(), EXTENSION_DIR })

--- @type KitContext The context of mcanouil.
M.ctx = loader.common('context').new({
  name = 'mcanouil',
  labels = labels,
})

--- @type KitLabels Labels in the document language.
M.labels = labels

--- Answer the options of the extension, `extensions.mcanouil`.
--- @param meta table Document metadata
--- @return table Options, empty when none is set
function M.options(meta)
  return meta.extensions and meta.extensions.mcanouil or {}
end

--- Answer the parts of the `extensions.mcanouil.closing` option for the
--- common `closing.model`: the title, the text or the file, and the links as
--- plain text, and the options themselves.
--- @param value any Closing options, or `true`
--- @return table Parts: `title`, `text`, `file` and `links`
--- @return table Options, empty for `true`
function M.closing_parts(value)
  local settings = pandoc.utils.type(value) == 'table' and value or {}
  local links = {}
  for _, link in ipairs(settings.links or {}) do
    links[#links + 1] = pandoc.Inlines(pandoc.utils.stringify(link))
  end
  return { title = settings.title, text = settings.text, file = settings.file, links = links }, settings
end

--- Deliver every label to Typst as the `kit-labels` dictionary, which the
--- template defines before the common partials.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver_labels(meta)
  if not quarto.doc.is_format('typst') then
    return meta
  end
  meta['kit-labels'] = pandoc.RawInline('typst', escape.typst_literal(loader.common('labels').typst(labels, meta)))
  return meta
end

--- @type table Filter step of the entry filter.
M.labels_filter = { Meta = M.ctx.guard(deliver_labels) }

return M
