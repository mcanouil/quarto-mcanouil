require('lua-path')

local logo = require('logo')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

cases['logo-format-of-extension'] = function()
  assert_equal(logo.format_of('a/logo.SVG'), 'svg', 'svg')
  assert_equal(logo.format_of('logo.png'), 'png', 'png')
  assert_equal(logo.format_of('logo.jpeg'), 'jpg', 'jpeg')
  assert_equal(logo.format_of('logo.jpg'), 'jpg', 'jpg')
end

cases['logo-format-unknown-errors'] = function()
  local ok, err = pcall(logo.format_of, 'logo.bmp')
  assert_equal(ok, false, 'unknown format fails')
  assert_equal(tostring(err):find('logo.bmp', 1, true) ~= nil, true, 'message names the file')
end

cases['logo-bytes-literal'] = function()
  assert_equal(logo.bytes_literal('AB'), '(65, 66,)', 'two bytes')
end

cases['logo-locate-prefers-project-directory'] = function()
  assert_equal(logo.locate('a/b.svg', '/proj'), '/proj/a/b.svg', 'project path')
  assert_equal(logo.locate('/abs/b.svg', '/proj'), '/abs/b.svg', 'absolute path')
  assert_equal(logo.locate('b.svg', nil), 'b.svg', 'no project')
end

-- The resolver reads the brand and the input file from Quarto, which the unit
-- runner does not have: run a function with a stub brand that answers the
-- given logos, keyed by mode.
local function with_brand(logos, fn)
  local saved = quarto
  quarto = {
    brand = {
      get_logo = function(mode, size)
        if size == 'medium' then
          return logos[mode]
        end
        return nil
      end,
    },
    doc = { input_file = '/doc/page.qmd' },
    project = { directory = '/proj' },
    log = { warning = function() end },
    base64 = { encode = function() return 'QUJD' end },
  }
  local ok, err = pcall(fn)
  quarto = saved
  if not ok then
    error(err, 0)
  end
end

cases['logo-resolve-false-gives-nil'] = function()
  with_brand({}, function()
    assert_equal(logo.resolve({ logo = false }), nil, 'logo: false')
  end)
end

cases['logo-resolve-front-matter-map'] = function()
  with_brand({}, function()
    local resolved = logo.resolve({ logo = { light = 'a.svg', dark = 'b.svg', alt = 'X' } })
    assert_equal(resolved.light.name, 'a.svg', 'light name')
    assert_equal(resolved.dark.name, 'b.svg', 'dark name')
    assert_equal(resolved.light.file, '/doc/a.svg', 'light file is relative to the input file')
    assert_equal(resolved.light.alt, 'X', 'light alt')
    assert_equal(resolved.dark.alt, 'X', 'dark alt')
    assert_equal(resolved.light.user, true, 'user logo')
  end)
end

cases['logo-resolve-front-matter-path'] = function()
  with_brand({}, function()
    local resolved = logo.resolve({ logo = 'img/a.png' })
    assert_equal(resolved.light.file, '/doc/img/a.png', 'light file')
    assert_equal(resolved.dark.file, '/doc/img/a.png', 'dark takes the same file')
    assert_equal(resolved.light.alt, '', 'no alt')
  end)
end

cases['logo-resolve-one-side'] = function()
  with_brand({ light = { path = 'brand/light.svg', alt = 'Brand' } }, function()
    local resolved = logo.resolve({})
    assert_equal(resolved.light.file, '/proj/brand/light.svg', 'light file is relative to the project')
    assert_equal(resolved.dark.file, resolved.light.file, 'dark takes the light file')
    assert_equal(resolved.dark.alt, 'Brand', 'dark takes the light alt')
    assert_equal(resolved.dark.user, true, 'brand logo')
  end)
end

cases['logo-resolve-preset-fallback'] = function()
  with_brand({}, function()
    local resolved = logo.resolve({})
    assert_equal(resolved.light.name, 'logo-dark-path.svg', 'light preset file has dark ink')
    assert_equal(resolved.dark.name, 'logo-light-path.svg', 'dark preset file has light ink')
    assert_equal(resolved.light.alt, 'Mickaël Canouil logo', 'preset alt')
    assert_equal(resolved.light.user, false, 'preset logo')
  end)
end

-- Write an SVG file with the given name in a temporary place.
local function temp_svg(name)
  local base = os.tmpname()
  os.remove(base)
  local file = base .. '-' .. name
  local handle = assert(io.open(file, 'wb'))
  handle:write('<svg/>')
  handle:close()
  return file
end

local function title_html(value)
  return value[1].text
end

cases['logo-title-two-schemes'] = function()
  with_brand({}, function()
    local meta = { logo = { light = temp_svg('l.svg'), dark = temp_svg('d.svg'), alt = 'A "quoted" & logo' } }
    local html = title_html(logo.title_html(logo.resolve(meta), { 'light', 'dark' }))
    assert_equal(html:find('<div class="mc-title-logo"><img class="mc-logo-light" src="data:image/svg+xml;base64,QUJD"', 1, true) ~= nil, true, 'light image first')
    assert_equal(html:find('<img class="mc-logo-dark"', 1, true) ~= nil, true, 'dark image')
    assert_equal(html:find('alt="A &quot;quoted&quot; &amp; logo"', 1, true) ~= nil, true, 'escaped alt')
  end)
end

cases['logo-title-one-scheme'] = function()
  with_brand({}, function()
    local meta = { logo = { light = temp_svg('l.svg'), dark = temp_svg('d.svg'), alt = 'X' } }
    local html = title_html(logo.title_html(logo.resolve(meta), { 'dark' }))
    assert_equal(select(2, html:gsub('<img ', '')), 1, 'one image')
    assert_equal(html:find('<img class="mc-logo" ', 1, true) ~= nil, true, 'no scheme class')
  end)
end

cases['logo-title-same-file'] = function()
  with_brand({}, function()
    local html = title_html(logo.title_html(logo.resolve({ logo = temp_svg('one.svg') }), { 'light', 'dark' }))
    assert_equal(select(2, html:gsub('<img ', '')), 1, 'one image for one file')
  end)
end

cases['logo-title-off'] = function()
  with_brand({}, function()
    assert_equal(logo.resolve({ logo = false }), nil, 'no title logo')
  end)
end

cases['logo-resolve-dark-only-preset'] = function()
  with_brand({}, function()
    local resolved = logo.resolve({ extensions = { mcanouil = { preset = 'terminal' } } })
    assert_equal(resolved.light.file, resolved.dark.file, 'both sides take the dark logo')
    assert_equal(resolved.dark.name, 'logo-light-path.svg', 'the dark side has light ink')
  end)
end

cases['logo-resolve-warns-no-alt'] = function()
  local warned = {}
  with_brand({}, function()
    quarto.log.warning = function(message) warned[#warned + 1] = message end
    logo.resolve({ logo = 'a.svg' })
  end)
  assert_equal(#warned, 1, 'one warning')
  assert_equal(warned[1]:find('the logo "a.svg" has no alt text', 1, true) ~= nil, true, 'names the file')
end

cases['logo-resolve-warns-each-side'] = function()
  local warned = {}
  with_brand({}, function()
    quarto.log.warning = function(message) warned[#warned + 1] = message end
    logo.resolve({ logo = { light = { path = 'a.svg', alt = 'A' }, dark = { path = 'b.svg' } } })
  end)
  assert_equal(#warned, 1, 'one warning, for the side with no alt')
  assert_equal(warned[1]:find('the logo "b.svg" has no alt text', 1, true) ~= nil, true, 'names the dark file')
end

cases['logo-resolve-project-path'] = function()
  local project = os.tmpname()
  os.remove(project)
  assert(os.execute('mkdir -p "' .. project .. '/assets"'))
  local handle = assert(io.open(project .. '/assets/mark.svg', 'wb'))
  handle:write('<svg/>')
  handle:close()
  with_brand({}, function()
    quarto.project.directory = project
    quarto.doc.input_file = project .. '/pages/page.qmd'
    local resolved = logo.resolve({ logo = 'assets/mark.svg' })
    assert_equal(resolved.light.file, project .. '/assets/mark.svg', 'a path missing next to the document is read from the project')
  end)
  os.execute('rm -rf "' .. project .. '"')
end

cases['data-uri-unknown-errors'] = function()
  local data_uri = require('lib.data-uri')
  local ok, err = pcall(data_uri.encode, 'pic.bmp', 'logo')
  assert_equal(ok, false, 'unknown format fails')
  assert_equal(tostring(err):find('logo "pic.bmp"', 1, true) ~= nil, true, 'message names what and the file')
end

return cases
