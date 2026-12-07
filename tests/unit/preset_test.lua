require('lua-path')

local helpers = require('helpers')
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises
local preset = require('preset')
local fonts = helpers.loader.common('fonts')
local presets = helpers.loader.common('presets')

local cases = {}

--- Run a function with a `quarto` global whose brand gives the colours of `colours`, by scheme and role.
local function with_brand(colours, fn)
  local saved = quarto
  quarto = {
    brand = {
      get_color_css = function(scheme, role) return (colours[scheme] or {})[role] end,
      get_typography = function() return nil end,
    },
    log = { warning = function() end },
  }
  local ok, err = pcall(fn)
  quarto = saved
  if not ok then
    error(err, 0)
  end
end

cases['preset-name-default-and-key-path'] = function()
  equal(preset.name({}), 'gold', 'default preset')
  equal(preset.name({ extensions = { mcanouil = { preset = 'mono' } } }), 'mono', 'extensions key')
  equal(preset.name({ mcanouil = { preset = 'mono' } }), 'gold', 'old top-level key ignored')
end

cases['preset-unknown-stops-with-key-path'] = function()
  raises(function() preset.name({ extensions = { mcanouil = { preset = 'neon' } } }) end,
    'unknown preset "neon" in extensions.mcanouil.preset; use one of gold, mono, quarto, terminal.', 'unknown preset')
end

cases['preset-overrides-from-brand-roles'] = function()
  local user = {
    light = { primary = '#ff0000', background = '#ffffff', foreground = 'black', ['ground-1'] = '#123' },
  }
  local overrides = preset.overrides('light', function(scheme, role) return user[scheme][role] end)
  equal(overrides.accent, '#ff0000', 'accent from primary')
  equal(overrides.paper, '#ffffff', 'paper from background')
  equal(overrides.ink, 'black', 'ink from foreground')
  equal(overrides['ground-1'], '#123', 'ground-1 from its token name')
  equal(overrides['accent-text'], nil, 'accent-text left to the preset')
end

cases['preset-user-colour-lifted-not-stopped'] = function()
  with_brand({ light = { ['accent-text'] = '#cccccc' } }, function()
    local tokens = preset.tokens({})
    equal(tokens.light['accent-text'] ~= '#cccccc', true, 'light accent-text lifted')
    equal(tokens.dark['accent-text'], presets.read('gold', helpers.ctx()).dark['accent-text'], 'dark accent-text kept')
  end)
end

cases['preset-dark-only-paints-both-schemes-dark'] = function()
  with_brand({}, function()
    local tokens = preset.tokens({ extensions = { mcanouil = { preset = 'terminal' } } })
    equal(tokens.light, tokens.dark, 'light tokens are the dark tokens')
    equal(preset.dark_only(preset.read('terminal')), true, 'terminal is dark only')
    equal(preset.dark_only(preset.read('gold')), false, 'gold has both schemes')
  end)
end

--- Non-text pairs that the layouts draw, which the palette does not lift:
--- focus rings, rules, edges, callout marks and the large numbers on the grounds.
--- WCAG 2.2 criteria 1.4.11 (non-text) and 1.4.3 (large text) ask for 3:1.
local NON_TEXT = {
  { 'link', { 'paper', 'tint', 'card' } },
  { 'accent', { 'paper' } },
  { 'muted', { 'paper' } },
  { 'note', { 'paper' } },
  { 'tip', { 'paper' } },
  { 'warning', { 'paper' } },
  { 'important', { 'paper' } },
  { 'caution', { 'paper' } },
  { 'on-ground-text', { 'ground-1', 'ground-2' } },
  { 'on-ground-accent', { 'ground-1', 'ground-2' } },
  { 'accent-high', { 'ground-1', 'ground-2' } },
}

cases['preset-non-text-pairs-reach-3'] = function()
  local palette = helpers.loader.common('palette')
  for _, name in ipairs(presets.names()) do
    for _, scheme in ipairs({ 'light', 'dark' }) do
      local tokens = palette.resolve({ preset = name }, scheme, {}, {}, helpers.ctx())
      for _, pair in ipairs(NON_TEXT) do
        for _, bg in ipairs(pair[2]) do
          local ratio = palette.ratio(tokens[pair[1]], tokens[bg])
          if ratio < 3 then
            error(string.format('%s %s: %s on %s is %.2f:1, under 3:1', name, scheme, pair[1], bg, ratio))
          end
        end
      end
    end
  end
end

cases['preset-fonts-have-faces'] = function()
  local dir = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') .. '../../_extensions/mcanouil/fonts/'
  for _, name in ipairs(presets.names()) do
    local data = preset.read(name)
    local ctx, warnings = helpers.ctx()
    local entries = fonts.preload(dir, { light = { base = data.fonts.base, monospace = data.fonts.monospace } }, true, ctx)
    equal(#warnings, 0, name .. ' warnings')
    local files = data.fonts.base == data.fonts.monospace and 2 or 4
    equal(#entries, files, name .. ' regular and bold of base and monospace')
    contains(entries[1].path, dir, name .. ' preload path')
  end
end

return cases
