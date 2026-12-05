--- @module "legacy-options"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Warnings for the options of mcanouil 0.x
--- @description Version 1.0.0 reads none of the 0.x options, so a 0.x
--- document would render with its options ignored. Each 0.x option that the
--- document sets gets one warning, with the 1.0.0 option to use when there is
--- one.

local M = {}

--- @type table<string, string> 0.x top-level options, with the 1.0.0 option to use.
M.RENAMED = {
  ['document-type'] = 'extensions.mcanouil.type',
  ['list-of'] = 'extensions.typst-extras.list-of',
  ['show-logo'] = 'logo',
}

--- @type table<string, string|false> 0.x `extensions.mcanouil` options, with the
--- 1.0.0 option to use, or false when 1.0.0 has none.
M.EXTENSION = {
  ['code-annotation-fragments'] = false,
  ['code-window'] = 'extensions.code-window',
  ['date-superscript'] = false,
  ['debug-borders'] = false,
  ['favicon-from-logo'] = false,
  ['grid-background'] = false,
  ['hide-navbar-title'] = false,
  ['hide-title-slide-chrome'] = false,
  ['section-outline'] = false,
}

--- Answer the keys of a map, sorted, so the warnings come in a fixed order.
--- @param map table
--- @return string[]
local function sorted_keys(map)
  local keys = {}
  for key in pairs(map) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  return keys
end

--- Answer the warning for one 0.x option.
--- @param name string 0.x option, as the document writes it
--- @param replacement string|false 1.0.0 option, or false when there is none
--- @return string Warning
function M.message(name, replacement)
  if replacement then
    return string.format('mcanouil: the 0.x option "%s" is gone; use "%s".', name, replacement)
  end
  return string.format('mcanouil: the 0.x option "%s" is gone, with no replacement in 1.0.0.', name)
end

--- Answer the warnings for the 0.x options that a document sets.
--- @param meta table Document metadata
--- @return string[] Warnings, top-level options first, each list sorted
function M.messages(meta)
  local found = {}
  for _, name in ipairs(sorted_keys(M.RENAMED)) do
    if meta[name] ~= nil then
      found[#found + 1] = M.message(name, M.RENAMED[name])
    end
  end
  local options = meta.extensions and meta.extensions.mcanouil
  if type(options) == 'table' then
    for _, name in ipairs(sorted_keys(M.EXTENSION)) do
      if options[name] ~= nil then
        found[#found + 1] = M.message('extensions.mcanouil.' .. name, M.EXTENSION[name])
      end
    end
  end
  return found
end

--- @type table Filter step: warn for each 0.x option of the document.
M.filter = {
  Meta = function(meta)
    for _, message in ipairs(M.messages(meta)) do
      quarto.log.warning(message)
    end
  end,
}

return M
