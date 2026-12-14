local helpers = require('helpers')

local common_labels = helpers.loader.common('labels')

--- @type string Directory of the extension, with its local language files.
local EXTENSION_DIR = (debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. '../../_extensions/mcanouil/'

local labels = {}

--- Read a local language file of the extension.
--- @param filename string File name, for example `_language.yml`
--- @return table<string, string>
function labels.read(filename)
  return assert(common_labels.read(EXTENSION_DIR .. filename), 'cannot open ' .. filename)
end

local cases = {}

local assert_equal = helpers.equal

--- @type string[] Languages that have a full translation of the local labels.
local LANGUAGES = { 'fr', 'de', 'es' }

--- List the placeholder names of a label, sorted.
--- @param text string Label text, for example `Solution: page {page}`
--- @return string Comma-separated names
local function placeholders(text)
  local found = {}
  for name in text:gmatch('{([%w-]+)}') do found[#found + 1] = name end
  table.sort(found)
  return table.concat(found, ',')
end

cases['labels-files-same-keys'] = function()
  local english = labels.read('_language.yml')
  for _, lang in ipairs(LANGUAGES) do
    local name = '_language-' .. lang .. '.yml'
    local other = labels.read(name)
    for key in pairs(english) do
      if other[key] == nil then error('missing in ' .. name .. ': ' .. key) end
    end
    for key in pairs(other) do
      if english[key] == nil then error('missing in _language.yml: ' .. key .. ' (from ' .. name .. ')') end
    end
  end
end

cases['labels-files-same-placeholders'] = function()
  local english = labels.read('_language.yml')
  for _, lang in ipairs(LANGUAGES) do
    local name = '_language-' .. lang .. '.yml'
    local other = labels.read(name)
    for key, value in pairs(english) do
      assert_equal(placeholders(other[key] or ''), placeholders(value), 'placeholders of ' .. key .. ' in ' .. name)
    end
  end
end

cases['labels-common-files-same-placeholders'] = function()
  local dir = helpers.loader.common_dir() .. 'labels/'
  local english = assert(common_labels.read(dir .. '_language.yml'), 'cannot open common _language.yml')
  for _, lang in ipairs(LANGUAGES) do
    local name = '_language-' .. lang .. '.yml'
    local other = assert(common_labels.read(dir .. name), 'cannot open common ' .. name)
    for key, value in pairs(english) do
      assert_equal(placeholders(other[key] or ''), placeholders(value), 'placeholders of ' .. key .. ' in common ' .. name)
    end
  end
end

return cases
