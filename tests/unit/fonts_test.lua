local helpers = require('helpers')
local loader = helpers.loader
local equal, contains = helpers.equal, helpers.contains
local fonts = loader.common('fonts')

local cases = {}

--- Write a fonts folder with a fonts.css, and answer its path with a trailing separator.
local function fonts_dir(css)
  local dir = os.tmpname()
  os.remove(dir)
  pandoc.system.make_directory(dir, true)
  if css ~= nil then
    local file = assert(io.open(dir .. '/fonts.css', 'w'))
    file:write(css)
    file:close()
  end
  return dir .. '/'
end

local CSS = [[
/* Test fonts. */
@font-face { font-family: "Serif Text"; font-style: normal; font-weight: 400; src: url("./Serif-Regular.woff2") format("woff2"); }
@font-face { font-family: "Serif Text"; font-style: italic; font-weight: 400; src: url("./Serif-Italic.woff2") format("woff2"); }
@font-face { font-family: "Serif Text"; font-style: normal; font-weight: 700; src: url("Serif-Bold.woff2") format("woff2"); }
@font-face { font-family: "Mono Var"; font-style: normal; font-weight: 100 800; src: url("./mono-var.woff2") format("woff2"); }
]]

local function names(entries)
  local list = {}
  for i, entry in ipairs(entries) do
    list[i] = entry.name
  end
  return table.concat(list, ',')
end

cases['fonts-css-family'] = function()
  equal(fonts.css_family('Source Serif 4', 'serif'), '"Source Serif 4", serif', 'one family')
  equal(fonts.css_family('"A", B, sans-serif', 'serif'), '"A", B, sans-serif', 'stack kept')
end

cases['fonts-typst-list'] = function()
  equal(table.concat(fonts.typst_list('"A", B, sans-serif', 'C'), '|'), 'A|B|Libertinus Serif', 'stack')
  equal(table.concat(fonts.typst_list('monospace', 'Fira Code', 'monospace'), '|'), 'Fira Code|DejaVu Sans Mono',
    'generic only takes the preset family')
  equal(table.concat(fonts.typst_list('DejaVu Sans Mono', nil, 'monospace'), '|'), 'DejaVu Sans Mono', 'no duplicate')
end

cases['fonts-preload-regular-and-bold'] = function()
  local ctx, warnings = helpers.ctx()
  local dir = fonts_dir(CSS)
  local entries = fonts.preload(dir, { light = { base = 'Serif Text', monospace = 'Mono Var' } }, false, ctx)
  equal(names(entries), 'Serif-Regular.woff2,Serif-Bold.woff2', 'base faces, no mono without code')
  equal(entries[1].path, dir .. 'Serif-Regular.woff2', 'path')
  equal(entries[1].attribs.rel, 'preload', 'rel')
  equal(entries[1].attribs.as, 'font', 'as')
  equal(#warnings, 0, 'no warning')
end

cases['fonts-preload-mono-with-code'] = function()
  local families = {
    light = { base = 'Serif Text', monospace = '"Mono Var", monospace' },
    dark = { base = 'Serif Text', monospace = 'Mono Var' },
  }
  local entries = fonts.preload(fonts_dir(CSS), families, true, helpers.ctx())
  equal(names(entries), 'Serif-Regular.woff2,Serif-Bold.woff2,mono-var.woff2', 'one variable file, once')
end

cases['fonts-preload-mono-regular-without-code'] = function()
  local css = CSS .. '@font-face { font-family: "Mono Static"; font-style: normal; font-weight: 700; src: url("./MonoStatic-Bold.woff2") format("woff2"); }\n'
    .. '@font-face { font-family: "Mono Static"; font-style: normal; font-weight: 400; src: url("./MonoStatic-Regular.woff2") format("woff2"); }\n'
  local dir = fonts_dir(css)
  local families = { light = { base = 'Serif Text', monospace = 'Mono Static' } }
  equal(names(fonts.preload(dir, families, false, helpers.ctx(), { monospace_regular = true })),
    'Serif-Regular.woff2,Serif-Bold.woff2,MonoStatic-Regular.woff2', 'regular monospace face only')
  equal(names(fonts.preload(dir, families, true, helpers.ctx(), { monospace_regular = true })),
    'Serif-Regular.woff2,Serif-Bold.woff2,MonoStatic-Regular.woff2,MonoStatic-Bold.woff2', 'both faces with code')
end

cases['fonts-preload-unknown-family-warns'] = function()
  local ctx, warnings = helpers.ctx()
  local entries = fonts.preload(fonts_dir(CSS), { light = { base = 'Brand Font' }, dark = { base = 'Brand Font' } }, false, ctx)
  equal(#entries, 0, 'nothing preloaded')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], '"Brand Font"', 'family named')
end

cases['fonts-preload-no-css-warns'] = function()
  local ctx, warnings = helpers.ctx()
  equal(#fonts.preload(fonts_dir(nil), { light = { base = 'A' } }, true, ctx), 0, 'nothing preloaded')
  contains(warnings[1], 'no fonts.css', 'warning')
end

return cases
