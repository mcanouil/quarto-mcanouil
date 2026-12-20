--- Unit tests of the bundled switch cases: each switchable bundled extension
--- is off in exactly one of the two halves of each format that lists it.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local equal = helpers.equal

local here = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'
local extension = here .. '../../_extensions/mcanouil/'
local cases_dir = here .. '../bundled-switch/'

local FORMATS = { 'html', 'typst', 'revealjs' }

--- Extensions with no case in a format, keyed `<extension>/<format>`, each
--- with the reason. An exempt pair is skipped by `bundled-switch-halves`.
local EXEMPT = {}

local cases = {}

--- Answer the text of a file.
--- @param path string
--- @return string
local function read(path)
  local file = assert(io.open(path, 'r'))
  local text = file:read('a')
  file:close()
  return text
end

--- Parse YAML text into Pandoc metadata.
--- @param yaml string
--- @return table meta
local function parse(yaml)
  return pandoc.read('---\n' .. yaml .. '\n---\n', 'markdown').meta
end

--- Answer the metadata of a YAML file.
--- @param path string
--- @return table
local function yaml_file(path)
  return parse(read(path))
end

--- Answer the metadata of the front matter of a case file.
--- @param path string
--- @return table
local function front_matter(path)
  local text = read(path)
  local yaml = text:match('^%-%-%-\n(.-)\n%-%-%-\n')
  assert(yaml, path .. ': no front matter')
  return parse(yaml)
end

--- Answer the names of the directories in a directory, sorted.
--- @param dir string
--- @return string[]
local function directories(dir)
  local names = {}
  for _, name in ipairs(pandoc.system.list_directory(dir)) do
    if pandoc.path.filename(name) == name and not name:match('^%.') then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  return names
end

--- Answer a value of a metadata tree by a dotted path.
--- @param meta table
--- @param path string Dotted key
--- @return any|nil
local function get(meta, path)
  local node = meta
  for key in path:gmatch('[^.]+') do
    if type(node) ~= 'table' then
      return nil
    end
    node = node[key]
  end
  return node
end

--- Answer the bundled extensions whose schema declares `enabled`, with the
--- dotted key of their switch.
--- @return table<string, string> Switch key by extension name
local function switchable()
  local root = extension .. '_extensions/mcanouil/'
  local found = {}
  for _, name in ipairs(directories(root)) do
    local schema = yaml_file(root .. name .. '/_schema.yml')
    if get(schema, 'options.enabled') ~= nil then
      local key = schema.optionsKey and pandoc.utils.stringify(schema.optionsKey) or ('extensions.' .. name)
      found[name] = key .. '.enabled'
    end
  end
  return found
end

--- Answer the extension that each wrapper in `bundled/` runs.
--- @return table<string, string> Extension name by wrapper file name
local function wrappers()
  local found = {}
  for _, file in ipairs(pandoc.system.list_directory(extension .. 'bundled')) do
    local base = file:match('^(.*)%.lua$')
    if base then
      local name = read(extension .. 'bundled/' .. file):match("embedded%.load%('([^']+)'")
      assert(name, file .. ': no embedded.load call')
      found[base] = name
    end
  end
  return found
end

--- Answer the formats that list each extension.
--- @return table<string, table<string, boolean>> Set of formats by extension
local function listed()
  local manifest = yaml_file(extension .. '_extension.yml').contributes.formats
  local by_wrapper = wrappers()
  local found = {}
  local function add(name, format)
    found[name] = found[name] or {}
    found[name][format] = true
  end
  local function filters(section, targets)
    for _, item in ipairs(manifest[section].filters or {}) do
      local path = type(item) == 'table' and item.path or item
      local base = pandoc.utils.stringify(path):match('^bundled/(.*)%.lua$')
      if base then
        assert(by_wrapper[base], 'no wrapper bundled/' .. base .. '.lua')
        for _, format in ipairs(targets) do
          add(by_wrapper[base], format)
        end
      end
    end
  end
  filters('common', FORMATS)
  for _, format in ipairs(FORMATS) do
    filters(format, { format })
  end
  for _, plugin in ipairs(manifest.revealjs['revealjs-plugins']) do
    add(pandoc.utils.stringify(plugin), 'revealjs')
  end
  return found
end

--- Answer the extensions that a case set to `enabled: false`.
--- @param meta table Front matter of the case
--- @param switches table<string, string> Switch key by extension name
--- @return table<string, boolean> Set of extension names
local function switched_off(meta, switches)
  local off = {}
  for name, key in pairs(switches) do
    if get(meta, key) == false then
      off[name] = true
    end
  end
  return off
end

local switches = switchable()
local formats_of = listed()

cases['bundled-switch-schema'] = function()
  local names = {}
  for name in pairs(switches) do
    names[#names + 1] = name
  end
  table.sort(names)
  local expected = directories(extension .. '_extensions/mcanouil/')
  equal(table.concat(names, ','), table.concat(expected, ','), 'switchable extensions')
end

cases['bundled-switch-formats'] = function()
  for name in pairs(switches) do
    local formats = formats_of[name]
    equal(formats ~= nil, true, name .. ' is listed by a format')
  end
  for name in pairs(formats_of) do
    equal(switches[name] ~= nil, true, name .. ' is switchable')
  end
end

cases['bundled-switch-halves'] = function()
  for _, format in ipairs(FORMATS) do
    local half = {
      a = switched_off(front_matter(cases_dir .. 'half-a-' .. format .. '.qmd'), switches),
      b = switched_off(front_matter(cases_dir .. 'half-b-' .. format .. '.qmd'), switches),
    }
    for name in pairs(switches) do
      local pair = name .. '/' .. format
      local listed_here = formats_of[name] ~= nil and formats_of[name][format] == true
      if not EXEMPT[pair] then
        if listed_here then
          equal(
            (half.a[name] and 1 or 0) + (half.b[name] and 1 or 0),
            1,
            name .. ' is off in exactly one half of ' .. format
          )
        else
          equal(
            half.a[name] or half.b[name] or false,
            false,
            name .. ' is off in ' .. format .. ', which does not list it'
          )
        end
      end
    end
  end
end

return cases
