local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local cases = {}

cases['loader-common-shares-instance'] = function()
  equal(loader.common('escape'), loader.common('escape'), 'same instance')
end

cases['loader-common-missing'] = function()
  raises(function() loader.common('nothing') end, 'common module "nothing" is missing', 'missing module')
end

cases['loader-vendor-colour'] = function()
  equal(type(loader.vendor('colour').contrast_ratio), 'function', 'vendored colour has contrast_ratio')
end

cases['loader-vendor-missing'] = function()
  raises(function() loader.vendor('nothing') end, 'run vendor.sh', 'missing vendored module')
end

cases['context-stop-prefixes-name'] = function()
  local ctx = helpers.ctx()
  raises(function() ctx.stop('broken') end, '[test] broken', 'stop prefix')
end

cases['context-stop-prefix-once'] = function()
  local ctx = helpers.ctx()
  local ok, err = pcall(ctx.stop, '[test] broken')
  equal(ok, false, 'stop raises')
  local _, count = tostring(err):gsub('%[test%]', '')
  equal(count, 1, 'prefix once')
end

cases['context-label'] = function()
  local ctx = helpers.ctx({ ['kit-x'] = 'X' })
  equal(ctx.label('kit-x'), 'X', 'label')
end

cases['context-new-needs-name'] = function()
  raises(function() loader.common('context').new({}) end, 'give the extension name', 'no name')
end

cases['labels-fallback-and-override'] = function()
  local dir = os.tmpname()
  os.remove(dir)
  pandoc.system.make_directory(dir .. '/a', true)
  pandoc.system.make_directory(dir .. '/b', true)
  local function write(path, text)
    local file = assert(io.open(path, 'w'))
    file:write(text)
    file:close()
  end
  write(dir .. '/a/_language.yml', 'kit-one: One\nkit-two: Two\n')
  write(dir .. '/a/_language-fr.yml', 'kit-one: Un\n')
  write(dir .. '/b/_language.yml', 'kit-two: Deux local\n')
  local labels = loader.common('labels').load({ dir .. '/a', dir .. '/b' }, 'fr-FR')
  equal(labels.get('kit-one'), 'Un', 'French label')
  equal(labels.get('kit-two'), 'Deux local', 'English fallback, local wins')
  raises(function() labels.get('kit-none') end, 'unknown label "kit-none"', 'unknown key')
  equal(labels.all()['kit-one'], 'Un', 'all() in the document language')
  pandoc.system.remove_directory(dir, true)
end

cases['labels-common-files-same-keys'] = function()
  local labels = loader.common('labels')
  local dir = loader.common_dir() .. 'labels/'
  local english = labels.read(dir .. '_language.yml') or {}
  for _, name in ipairs({ '_language-fr.yml', '_language-de.yml', '_language-es.yml' }) do
    local other = labels.read(dir .. name) or {}
    for key in pairs(english) do
      if other[key] == nil then error('missing in ' .. name .. ': ' .. key) end
    end
    for key in pairs(other) do
      if english[key] == nil then error('missing in _language.yml: ' .. key) end
    end
  end
end

cases['labels-common-keys-prefixed'] = function()
  local english = loader.common('labels').read(loader.common_dir() .. 'labels/_language.yml') or {}
  for key in pairs(english) do
    if key:sub(1, 4) ~= 'kit-' then error('common label without the kit- prefix: ' .. key) end
  end
end

cases['escape-typst-string'] = function()
  local escape = loader.common('escape')
  equal(escape.typst_string('a "b" \\ c\nd'), '"a \\"b\\" \\\\ c\\nd"', 'escaped')
end

cases['escape-typst-literal'] = function()
  local escape = loader.common('escape')
  equal(escape.typst_literal({ 1, 'a', true }), '(1, "a", true)', 'array')
  equal(escape.typst_literal({ 'one' }), '("one",)', 'one item array keeps the comma')
  equal(escape.typst_literal({ b = 2, a = 0.5 }), '("a": 0.5, "b": 2)', 'dictionary, sorted keys')
  equal(escape.typst_literal(nil), 'none', 'nil')
  raises(function() escape.typst_literal(function() end) end, 'cannot write a function', 'function value')
end

cases['data-uri-kind'] = function()
  local data_uri = loader.common('data-uri')
  equal(data_uri.kind('a/logo.SVG', 'logo').mime, 'image/svg+xml', 'svg kind')
  raises(function() data_uri.kind('logo.bmp', 'logo') end, 'must be an svg', 'unknown kind')
end

return cases
