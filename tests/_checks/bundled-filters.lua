--- @module "bundled-filters"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Compare the filters of the embedded tools with the filters the formats run
--- @description Takes the extension directory as its only argument. Each filter
--- that an embedded tool contributes must have a wrapper in `bundled/`, a format
--- must name that wrapper, and each format entry must use the `at:` position of
--- the tool manifest. Prints one `fail <reason>` line per problem and exits
--- non-zero when there is one. An update of the embedded tools can add or move a
--- filter, and without this check the formats would skip it with no message.

--- Filters that the formats skip on purpose, as `<tool>/<file>`.
--- code-window: its post-render filter rewrites HTML classes that the styles
--- of the formats do not use.
local SKIPPED = {
  ['code-window/post-render.lua'] = true,
}

local ext_dir = arg[1]
if not ext_dir then
  io.stderr:write('usage: bundled-filters.lua <extension directory>\n')
  os.exit(2)
end

local failures = {}

--- Record a problem.
--- @param message string
local function fail(message)
  table.insert(failures, message)
end

--- Read a whole file.
--- @param path string
--- @return string|nil
local function read_file(path)
  local file = io.open(path, 'r')
  if not file then
    return nil
  end
  local text = file:read('a')
  file:close()
  return text
end

--- Read the metadata of a YAML file.
--- @param path string
--- @return table|nil
local function read_yaml(path)
  local text = read_file(path)
  if not text then
    fail(path .. ': cannot open the file')
    return nil
  end
  local loaded, result = pcall(pandoc.read, '---\n' .. text .. '\n---\n', 'markdown')
  if not loaded then
    fail(path .. ': ' .. tostring(result):gsub('\n', ' '))
    return nil
  end
  return result.meta
end

--- Read one entry of a `filters:` list as its path and its position.
--- A filter with no `at:` runs at the default position, written `default`.
--- @param entry any
--- @return string path
--- @return string at
local function filter_entry(entry)
  if pandoc.utils.type(entry) == 'table' and entry.path ~= nil then
    local at = entry.at and pandoc.utils.stringify(entry.at) or 'default'
    return pandoc.utils.stringify(entry.path), at
  end
  return pandoc.utils.stringify(entry), 'default'
end

--- Map each embedded filter, as `<tool>/<file>`, to the wrapper that runs it.
--- @type table<string, string>
local wrapper_of = {}
for _, name in ipairs(pandoc.system.list_directory(ext_dir .. '/bundled')) do
  if name:match('%.lua$') then
    local wrapper = 'bundled/' .. name
    local text = read_file(ext_dir .. '/' .. wrapper) or ''
    for target in text:gmatch("'%.%./_extensions/mcanouil/([%w%-]+/[%w%-%.]+%.lua)'") do
      wrapper_of[target] = wrapper
    end
  end
end

--- Map each wrapper to the positions at which the formats run it.
--- @type table<string, table<string, string>>
local positions_of = {}
local manifest = read_yaml(ext_dir .. '/_extension.yml')
local formats = manifest and manifest.contributes and manifest.contributes.formats or {}
for format, config in pairs(formats) do
  for _, entry in ipairs(config.filters or {}) do
    local path, at = filter_entry(entry)
    positions_of[path] = positions_of[path] or {}
    positions_of[path][format] = at
  end
end

--- Check that the formats run one filter of a tool, at its own position.
--- @param target string The filter, as `<tool>/<file>`
--- @param at string The position that the tool manifest gives
local function check_filter(target, at)
  if SKIPPED[target] then
    return
  end
  local wrapper = wrapper_of[target]
  if not wrapper then
    fail(target .. ': no wrapper in bundled/ runs this filter')
    return
  end
  if not positions_of[wrapper] then
    fail(target .. ': no format names ' .. wrapper)
    return
  end
  for format, format_at in pairs(positions_of[wrapper]) do
    if format_at ~= at then
      fail(target .. ': the ' .. format .. ' format runs ' .. wrapper .. ' at ' .. format_at ..
        ', but the tool asks for ' .. at)
    end
  end
end

local tools_dir = ext_dir .. '/_extensions/mcanouil'
local tools = pandoc.system.list_directory(tools_dir)
table.sort(tools)
for _, tool in ipairs(tools) do
  local manifest_path = tools_dir .. '/' .. tool .. '/_extension.yml'
  local tool_manifest = read_file(manifest_path) and read_yaml(manifest_path)
  local contributes = tool_manifest and tool_manifest.contributes or {}
  for _, entry in ipairs(contributes.filters or {}) do
    local path, at = filter_entry(entry)
    check_filter(tool .. '/' .. path, at)
  end
end

table.sort(failures)
for _, message in ipairs(failures) do
  print('fail ' .. message)
end
os.exit(#failures == 0 and 0 or 1)
