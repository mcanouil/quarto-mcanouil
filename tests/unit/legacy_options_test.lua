require('lua-path')

local legacy_options = require('legacy-options')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

cases['legacy-options-none'] = function()
  assert_equal(#legacy_options.messages({ extensions = { mcanouil = { preset = 'gold' } } }), 0, 'no 0.x option')
end

cases['legacy-options-renamed'] = function()
  local messages = legacy_options.messages({
    ['document-type'] = 'report',
    extensions = { mcanouil = { ['code-window'] = { style = 'macos' } } },
  })
  assert_equal(#messages, 2, 'one warning for each 0.x option')
  assert_equal(messages[1], 'mcanouil: the 0.x option "document-type" is gone; use "extensions.mcanouil.type".',
    'top-level option first')
  assert_equal(messages[2], 'mcanouil: the 0.x option "extensions.mcanouil.code-window" is gone; use "extensions.code-window".',
    'extension option')
end

cases['legacy-options-removed'] = function()
  local messages = legacy_options.messages({ extensions = { mcanouil = { ['grid-background'] = true } } })
  assert_equal(messages[1], 'mcanouil: the 0.x option "extensions.mcanouil.grid-background" is gone, with no replacement in 1.0.0.',
    'no replacement')
end

return cases
