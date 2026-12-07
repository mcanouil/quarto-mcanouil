local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises
local palette = loader.common('palette')
local presets = loader.common('presets')

local cases = {}

--- Fail unless a token reaches the goal on each of its backgrounds.
local function holds(tokens, token, goal)
  for _, bg in ipairs(palette.PAIRS[token]) do
    local ratio = palette.ratio(tokens[token], tokens[bg])
    if ratio < goal then
      error(string.format('%s on %s is %.2f:1, under %.1f:1', token, bg, ratio, goal), 2)
    end
  end
end

cases['palette-presets-need-no-lift'] = function()
  for _, name in ipairs(presets.names()) do
    for _, scheme in ipairs({ 'light', 'dark' }) do
      local ctx = helpers.ctx()
      local _, lifted = palette.resolve({ preset = name }, scheme, {}, {}, ctx)
      equal(#lifted, 0, name .. ' ' .. scheme .. ' lifted colours')
    end
  end
end

cases['palette-resolve-gives-every-token'] = function()
  for _, name in ipairs(presets.names()) do
    for _, scheme in ipairs({ 'light', 'dark' }) do
      local tokens = palette.resolve({ preset = name }, scheme, {}, {}, helpers.ctx())
      for _, token in ipairs(palette.TOKENS) do
        if tostring(tokens[token]):match('^#%x%x%x%x%x%x$') == nil then
          error(name .. ' ' .. scheme .. ': ' .. token .. ' is ' .. tostring(tokens[token]))
        end
      end
      for token in pairs(palette.PAIRS) do
        holds(tokens, token, 4.5)
      end
    end
  end
end

cases['palette-preset-values-kept'] = function()
  local tokens = palette.resolve({ preset = 'gold' }, 'light', {}, {}, helpers.ctx())
  equal(tokens.paper, '#fafafa', 'paper')
  equal(tokens['chrome-fg'], '#ffffff', 'chrome-fg from the file')
  equal(tokens['code-bg'], tokens.tint, 'code-bg derived from tint')
  equal(tokens['code-ink'], tokens.ink, 'code-ink derived from ink')
end

cases['palette-override-lifted-and-listed'] = function()
  local tokens, lifted = palette.resolve({ preset = 'gold' }, 'light', { muted = '#cccccc' }, {}, helpers.ctx())
  equal(#lifted, 1, 'one lifted pair')
  equal(lifted[1].token, 'muted', 'token')
  equal(lifted[1].from, '#cccccc', 'from')
  equal(lifted[1].to, tokens.muted, 'to')
  equal(lifted[1].scheme, 'light', 'scheme')
  equal(lifted[1].ratio < 4.5, true, 'ratio under the goal')
  holds(tokens, 'muted', 4.5)
end

cases['palette-override-passing-kept'] = function()
  local tokens, lifted = palette.resolve({ preset = 'gold' }, 'light', { link = 'rgb(0, 0, 128)' }, {}, helpers.ctx())
  equal(#lifted, 0, 'no lift')
  equal(tokens.link, '#000080', 'rgb() read')
end

cases['palette-report-warns-each-lift'] = function()
  local ctx, warnings = helpers.ctx()
  local _, lifted = palette.resolve({ preset = 'gold' }, 'dark', { ink = '#333333', ['code-ink'] = '#222222' }, {}, ctx)
  palette.report(lifted, ctx)
  equal(#warnings, 2, 'two warnings')
  contains(warnings[1], '"ink"', 'token')
  contains(warnings[1], '#333333', 'old colour')
  contains(warnings[1], lifted[1].to, 'new colour')
  contains(warnings[1], 'dark scheme', 'scheme')
  contains(warnings[2], '"code-bg"', 'background')
end

cases['palette-derived-lift-is-silent'] = function()
  local source = { base = { paper = '#ffffff', ink = '#222222', accent = '#ffcc00' } }
  local tokens, lifted = palette.resolve(source, 'light', {}, {}, helpers.ctx())
  equal(#lifted, 0, 'no report for derived tokens')
  holds(tokens, 'accent-text', 4.5)
  holds(tokens, 'link', 4.5)
  equal(tokens.accent, '#ffcc00', 'accent kept')
end

cases['palette-base-hues'] = function()
  local source = { base = { paper = '#fff', ink = '#000', accent = 'navy', hues = { note = '#00ffff' } } }
  local tokens = palette.resolve(source, 'light', {}, {}, helpers.ctx())
  equal(tokens.note, '#00ffff', 'given hue')
  equal(tokens.tip, '#198754', 'default hue')
  equal(tokens.accent, '#000080', 'named colour')
  holds(tokens, 'note-text', 4.5)
end

cases['palette-goal-setting'] = function()
  local tokens = palette.resolve({ preset = 'gold' }, 'light', {}, { goal = 7 }, helpers.ctx())
  holds(tokens, 'muted', 7)
end

cases['palette-dark-only-preset'] = function()
  local light = palette.resolve({ preset = 'terminal' }, 'light', {}, {}, helpers.ctx())
  local dark = palette.resolve({ preset = 'terminal' }, 'dark', {}, {}, helpers.ctx())
  for _, token in ipairs(palette.TOKENS) do
    equal(light[token], dark[token], token)
  end
end

cases['palette-unknown-override-stops'] = function()
  raises(function()
    palette.resolve({ preset = 'gold' }, 'light', { inc = '#000' }, {}, helpers.ctx())
  end, 'unknown colour token "inc"', 'unknown token')
end

cases['palette-bad-colour-stops'] = function()
  raises(function()
    palette.resolve({ preset = 'gold' }, 'light', { ink = 'var(--x)' }, {}, helpers.ctx())
  end, 'cannot read the colour "var(--x)" of the token "ink"', 'bad colour')
end

cases['palette-base-needs-three-colours'] = function()
  raises(function()
    palette.resolve({ base = { paper = '#fff' } }, 'light', {}, {}, helpers.ctx())
  end, 'no ink, accent colour', 'missing base')
end

cases['palette-bad-scheme-stops'] = function()
  raises(function()
    palette.resolve({ preset = 'gold' }, 'sepia', {}, {}, helpers.ctx())
  end, 'must be light or dark', 'scheme')
end

cases['palette-css-default-selectors'] = function()
  local light = palette.resolve({ preset = 'gold' }, 'light', {}, {}, helpers.ctx())
  local dark = palette.resolve({ preset = 'gold' }, 'dark', {}, {}, helpers.ctx())
  local css = palette.css(light, dark)
  contains(css, ':root { --kit-paper: #fafafa;', 'light rule')
  contains(css, 'body.quarto-dark { --kit-paper: #161616;', 'dark rule')
  contains(css, '--kit-caution-text:', 'last token')
end

cases['palette-css-deck-selectors'] = function()
  local dark = palette.resolve({ preset = 'gold' }, 'dark', {}, {}, helpers.ctx())
  local css = palette.css(dark, nil, { light = ':root:root' })
  contains(css, ':root:root { --kit-paper: #161616;', 'deck rule')
  equal(css:find('\n', 1, true), nil, 'one rule')
end

cases['palette-held-style'] = function()
  local held = palette.held_style({ color = '#999999', bold = true }, { '#ffffff', '#f0f0f0' })
  equal(held.bold, true, 'bold kept')
  equal(held.italic, false, 'italic')
  equal(palette.ratio(held.colour, '#f0f0f0') >= 4.5, true, 'held on the second background')
  local kept = palette.held_style({ color = '#000000' }, { '#ffffff' })
  equal(kept.colour, '#000000', 'passing colour kept')
  equal(palette.held_style({}, { '#ffffff' }), nil, 'no colour')
end

cases['palette-lift-direction'] = function()
  equal(palette.is_light('#ffffff'), true, 'white is light')
  equal(palette.is_light('#111827'), false, 'ink is dark')
  local up = palette.lift('#333333', { '#000000' }, 4.5)
  equal(palette.ratio(up, '#000000') >= 4.5, true, 'lifted towards white on black')
end

return cases
