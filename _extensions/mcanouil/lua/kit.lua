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
--- Typst gets every label as the `kit-labels` dictionary, where the abstract
--- and keywords labels follow Quarto's labels of the document.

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

--- @type table<string, { field: string, language: string }> Common labels that
--- take Quarto's label: the `labels` metadata, which follows `abstract-title`
--- and `keywords-title`, then the key of Quarto's language table.
local QUARTO_LABELS = {
  ['kit-abstract'] = { field = 'abstract', language = 'section-title-abstract' },
  ['kit-keywords'] = { field = 'keywords', language = 'title-block-keywords' },
}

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

--- Answer every label for Typst. A label of Quarto's language table wins, as
--- in `ctx.label`; otherwise the abstract and keywords labels are Quarto's
--- labels, so a language that Quarto translates and the common labels lack
--- keeps its own text.
--- @param meta table Document metadata
--- @return table<string, string>
local function typst_labels(meta)
  local all = M.labels()
  local language = quarto.doc.language or {}
  local quarto_labels = meta.labels or {}
  for key, source in pairs(QUARTO_LABELS) do
    if type(language[key]) ~= 'string' then
      local value = quarto_labels[source.field]
      if value ~= nil then
        all[key] = pandoc.utils.stringify(value)
      elseif type(language[source.language]) == 'string' then
        all[key] = language[source.language]
      end
    end
  end
  return all
end

--- Deliver every label to Typst as the `kit-labels` dictionary, which the
--- template defines before the common partials.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver_labels(meta)
  if not quarto.doc.is_format('typst') then
    return meta
  end
  meta['kit-labels'] = pandoc.RawInline('typst', escape.typst_literal(typst_labels(meta)))
  return meta
end

--- @type table Filter step of the entry filter.
M.labels_filter = { Meta = M.ctx.guard(deliver_labels) }

return M
