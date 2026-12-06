local helpers = require('helpers')
local loader = helpers.loader
local equal, raises = helpers.equal, helpers.raises
local presets = loader.common('presets')

local cases = {}

cases['presets-names'] = function()
  equal(table.concat(presets.names(), ','), 'gold,mono,quarto,terminal', 'names')
end

cases['presets-read-gold'] = function()
  local data = presets.read('gold', helpers.ctx())
  equal(data.name, 'gold', 'name')
  equal(data.light.paper, '#fafafa', 'light paper')
  equal(data.dark.paper, '#161616', 'dark paper')
  equal(data.fonts.base, 'Source Serif 4', 'base font')
  equal(data.fonts.generic.monospace, 'monospace', 'generic family')
  equal(data.motif, 'facets', 'motif')
  equal(data.scheme, nil, 'both schemes')
end

cases['presets-read-dark-only'] = function()
  local data = presets.read('terminal', helpers.ctx())
  equal(data.scheme, 'dark', 'dark only')
  equal(next(data.light), nil, 'no light colours')
end

cases['presets-motifs-exist'] = function()
  local motifs = loader.common('motifs')
  for _, name in ipairs(presets.names()) do
    local data = presets.read(name, helpers.ctx())
    equal(#motifs.shapes(data.motif) > 0, true, name .. ' motif ' .. tostring(data.motif))
  end
end

cases['presets-unknown-stops-with-names'] = function()
  raises(function() presets.read('sepia', helpers.ctx()) end,
    'unknown preset "sepia"; use one of gold, mono, quarto, terminal.', 'unknown preset')
end

return cases
