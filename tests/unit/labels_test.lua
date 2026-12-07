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

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

cases['labels-files-same-keys'] = function()
  local english, french = labels.read('_language.yml'), labels.read('_language-fr.yml')
  for key in pairs(english) do
    if french[key] == nil then error('missing in _language-fr.yml: ' .. key) end
  end
  for key in pairs(french) do
    if english[key] == nil then error('missing in _language.yml: ' .. key) end
  end
end

cases['labels-files-same-placeholders'] = function()
  local english, french = labels.read('_language.yml'), labels.read('_language-fr.yml')
  for key, value in pairs(english) do
    local function placeholders(text)
      local found = {}
      for name in text:gmatch('{([%w-]+)}') do found[#found + 1] = name end
      table.sort(found)
      return table.concat(found, ',')
    end
    assert_equal(placeholders(french[key]), placeholders(value), 'placeholders of ' .. key)
  end
end

cases['labels-german-letter-terms'] = function()
  local english, german = labels.read('_language.yml'), labels.read('_language-de.yml')
  for key in pairs(german) do
    if english[key] == nil then error('missing in _language.yml: ' .. key) end
    if not key:find('^mcanouil%-letter%-') and not key:find('^kit%-ws%-answer') then
      error('_language-de.yml holds only the letter terms and the solution labels: ' .. key)
    end
  end
end

return cases
