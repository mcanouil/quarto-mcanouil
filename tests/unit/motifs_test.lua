local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises
local motifs = loader.common('motifs')

local cases = {}

cases['motifs-names'] = function()
  equal(table.concat(motifs.names(), ','), 'dots,facets,quadrants,ribbon,steps', 'names')
end

cases['motifs-shapes'] = function()
  equal(#motifs.shapes('steps'), 10, 'steps')
  equal(#motifs.shapes('quadrants'), 10, 'quadrants')
  equal(#motifs.shapes('facets'), 5, 'facets')
  equal(#motifs.shapes('ribbon'), 3, 'ribbon')
  local first = motifs.shapes('dots')[1]
  equal(first.x .. ',' .. first.y .. ',' .. first.r .. ',' .. first.opacity, '96,4,1.3,0.75', 'dots corner')
  local step = motifs.shapes('steps')[1]
  equal(step.x .. ',' .. step.y .. ',' .. step.size .. ',' .. step.opacity, '88,0,12,0.75', 'steps corner')
end

cases['motifs-unknown-stops'] = function()
  raises(function() motifs.shapes('waves', helpers.ctx()) end, '[test] unknown motif "waves"; use one of', 'with ctx')
  raises(function() motifs.shapes('waves') end, 'unknown motif "waves"', 'without ctx')
end

cases['motifs-svg-tokens'] = function()
  local svg = motifs.svg('facets')
  contains(svg, 'aria-hidden="true"', 'hidden')
  contains(svg, 'class="kit-motif kit-motif-facets"', 'class')
  contains(svg, 'id="kit-motif-facets-fill"', 'gradient')
  contains(svg, 'var(--kit-accent-low)', 'gradient stop')
  contains(svg, '<path d="M100 0 L38 0 L100 62 Z" fill="url(#kit-motif-facets-fill)" opacity="0.18"/>', 'first facet')
  contains(motifs.svg('steps'), 'style="fill: var(--kit-accent)"', 'steps paint')
  contains(motifs.svg('dots'), 'style="fill: var(--kit-accent-high)"', 'dots paint')
end

cases['motifs-svg-suffix-and-paint'] = function()
  local svg = motifs.svg('ribbon', { suffix = 's2', class = 'extra' })
  contains(svg, 'id="kit-motif-ribbon-fill-s2"', 'id suffix')
  contains(svg, 'url(#kit-motif-ribbon-fill-s2)', 'reference suffix')
  contains(svg, 'kit-motif-ribbon extra"', 'class')
  local mask = motifs.svg('ribbon', { paint = '#000' })
  equal(mask:find('linearGradient', 1, true), nil, 'no gradient with a paint')
  contains(mask, 'fill="#000"', 'paint')
  contains(motifs.svg('quadrants', { paint = '#000' }), '<path d="M88 12V0A12 12 0 0 1 100 12Z"', 'quarter path')
end

cases['motifs-typst'] = function()
  local code = motifs.typst('steps')
  contains(code, '((kind: "rect", x: 88, y: 0, size: 12, opacity: 0.75), ', 'first shape')
  equal(code:sub(-2), ',)', 'array literal')
  contains(motifs.typst('facets'), 'points: (100, 0, 38, 0, 100, 62)', 'polygon points')
end

cases['motifs-clearance'] = function()
  local free = motifs.clearance('steps', { { top = 0, bottom = 5 }, { top = 40, bottom = 50 }, { top = 60, bottom = 70 } })
  equal(free[1], 49, 'first row reaches column 4')
  equal(free[2], 88, 'fourth row')
  equal(free[3], 100, 'below the motif')
  local facets = motifs.clearance('facets', { { top = 0, bottom = 1 }, { top = 31, bottom = 31 } })
  equal(facets[1], 38, 'top band of facets')
  equal(facets[2], 69, 'diagonal edge of the widest facet')
  local dots = motifs.clearance('dots', { { top = 3, bottom = 3 } })
  equal(dots[1], 39.17, 'chord of the last dot of the top row')
end

return cases
