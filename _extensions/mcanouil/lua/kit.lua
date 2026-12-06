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
--- Quarto label; the other labels come from `common/labels/`, then from the
--- `_language*.yml` files of the extension, with an English fallback.
--- Typst gets every label as the `mcanouil-labels` dictionary.

--- @type string Directory of the extension, the parent of `lua/`.
local EXTENSION_DIR = debug.getinfo(1, 'S').source:match('^@(.*)[/\\]lua[/\\][^/\\]+$')

local loader = dofile(EXTENSION_DIR .. '/common/lua/loader.lua')
local escape = loader.common('escape')

local M = { loader = loader, dir = EXTENSION_DIR }

--- @type KitLabels|nil Labels of the document language, read on first use.
local loaded = nil

--- Answer the labels of the document language. The language is read on
--- first use, inside a filter function, where `quarto.metadata` holds it.
--- @return KitLabels
local function labels()
  if loaded == nil then
    local lang = quarto.metadata.get('lang')
    loaded = loader.common('labels').load(
      { EXTENSION_DIR .. '/common/labels', EXTENSION_DIR },
      lang ~= nil and pandoc.utils.stringify(lang) or nil
    )
  end
  return loaded
end

--- @type KitContext The context of mcanouil.
M.ctx = loader.common('context').new({
  name = 'mcanouil',
  labels = {
    get = function(key)
      local value = (quarto.doc.language or {})[key]
      if type(value) == 'string' then
        return value
      end
      return labels().get(key)
    end,
  },
})

--- Answer every label in the document language, where a value of Quarto's
--- language table wins as in `ctx.label`.
--- @return table<string, string>
function M.labels()
  local all = {}
  for key in pairs(labels().all()) do
    all[key] = M.ctx.label(key)
  end
  return all
end

--- Answer the options of the extension, `extensions.mcanouil`.
--- @param meta table Document metadata
--- @return table Options, empty when none is set
function M.options(meta)
  return meta.extensions and meta.extensions.mcanouil or {}
end

--- Deliver every label to Typst as the `mcanouil-labels` dictionary.
--- Each value is a Typst string literal, so the template can use it as text.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver_labels(meta)
  if not quarto.doc.is_format('typst') then
    return meta
  end
  local delivered = {}
  for key, value in pairs(M.labels()) do
    delivered[key] = pandoc.MetaInlines({ pandoc.RawInline('typst', escape.typst_string(value)) })
  end
  meta['mcanouil-labels'] = delivered
  return meta
end

--- @type table Filter step of the entry filter.
M.labels_filter = { Meta = M.ctx.guard(deliver_labels) }

return M
