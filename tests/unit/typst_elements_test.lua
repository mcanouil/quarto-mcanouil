require('lua-path')

local typst_elements = require('typst-elements')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

cases['typst-elements-callout-marker'] = function()
  assert_equal(
    typst_elements.callout_marker('warning', 'simple', true),
    '#metadata((mc-callout: "warning", appearance: "simple", titled: true))',
    'marker of a titled simple warning'
  )
  assert_equal(
    typst_elements.callout_marker('tip', nil, false),
    '#metadata((mc-callout: "tip", appearance: "default", titled: false))',
    'marker with the default appearance'
  )
end

return cases
