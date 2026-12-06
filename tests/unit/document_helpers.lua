--- Shared helpers of the document group unit tests: a `quarto` stub for
--- the parts of the API that the modules read outside a render, temporary
--- image files, author metadata and the labels of the group.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local M = {}

local ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

--- Encode bytes as base64.
--- @param data string
--- @return string
local function base64(data)
  local out = {}
  for index = 1, #data, 3 do
    local a, b, c = data:byte(index, index + 2)
    local value = a * 65536 + (b or 0) * 256 + (c or 0)
    for position = 1, 4 do
      local shift = (4 - position) * 6
      local digit = (value // (2 ^ shift)) % 64
      out[#out + 1] = ALPHABET:sub(digit + 1, digit + 1)
    end
    if c == nil then
      out[#out] = '='
    end
    if b == nil then
      out[#out - 1] = '='
    end
  end
  return table.concat(out)
end

--- Install a `quarto` stub when the tests run outside a render.
--- @param brand table<string, table>|nil Brand logos by `<mode>-<size>`
function M.stub(brand)
  quarto = quarto or {}
  quarto.doc = { input_file = nil }
  quarto.project = { directory = nil }
  quarto.base64 = { encode = base64 }
  quarto.log = { warning = function() end }
  quarto.brand = {
    get_logo = function(mode, size)
      return (brand or {})[mode .. '-' .. size]
    end,
  }
end

--- Write a file in a new temporary directory.
--- @param name string File name, for example `photo.png`
--- @param content string|nil Bytes, default a few bytes
--- @return string Path
function M.file(name, content)
  local dir = os.tmpname()
  os.remove(dir)
  pandoc.system.make_directory(dir, true)
  local path = dir .. '/' .. name
  local handle = assert(io.open(path, 'wb'))
  handle:write(content or 'PNG')
  handle:close()
  return path
end

--- Answer an author of Quarto's `by-author`, as plain Lua values.
--- @param fields table
--- @return table
function M.author(fields)
  fields.name = fields.name and { literal = fields.name } or nil
  return fields
end

--- @type table<string, string> Labels of the document group, in English.
M.LABELS = {
  ['kit-author-corresponding'] = 'Corresponding author',
  ['kit-author-equal'] = 'Equal contribution',
  ['kit-author-deceased'] = 'Deceased',
  ['kit-author-orcid-profile'] = 'ORCID profile for {name}',
  ['kit-et-al'] = 'et al.',
  ['kit-credit-title'] = 'Author contributions (CRediT)',
  ['kit-credit-role'] = 'Role',
  ['kit-credit-lead'] = 'Lead',
  ['kit-credit-equal'] = 'Equal',
  ['kit-credit-supporting'] = 'Supporting',
  ['kit-credit-contributed'] = 'Contributed',
  ['kit-funding-title'] = 'Funding',
  ['kit-funding-recipient'] = 'awarded to {names}',
  ['kit-citation-title'] = 'Citation',
  ['kit-citation-cite-as'] = 'Cite as:',
  ['kit-closing-thanks'] = 'Thank you',
  ['kit-closing-contact'] = 'Contact',
  ['kit-closing-licence'] = 'Licence',
  ['kit-closing-colophon'] = 'Colophon',
  ['kit-closing-typeset'] = 'Typeset.',
  ['kit-closing-fonts'] = 'Fonts',
}

return M
