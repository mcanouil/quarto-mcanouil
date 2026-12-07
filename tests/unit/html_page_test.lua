require('lua-path')

local html_page = require('html-page')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

local function decode(text)
  return (text:gsub('%%(%x%x)', function(hex) return string.char(tonumber(hex, 16)) end))
end

cases['html-page-motif-mask'] = function()
  for _, motif in ipairs({ 'facets', 'steps', 'ribbon', 'dots' }) do
    local mask = html_page.motif_mask(motif)
    local data = mask:match('^url%("data:image/svg%+xml,(.*)"%)$')
    assert_equal(data ~= nil, true, motif .. ' mask is a data URL: ' .. mask:sub(1, 60))
    assert_equal(data:find('[%s"#<>]'), nil, motif .. ' data URL has no raw space, quote, hash or bracket')
    local svg = decode(data)
    assert_equal(svg:find('^<svg') ~= nil, true, motif .. ' decodes to SVG')
    assert_equal(svg:find('var(', 1, true), nil, motif .. ' mask has no custom property, which an image cannot read')
    assert_equal(svg:find('viewBox="0 0 100 100"', 1, true) ~= nil, true, motif .. ' keeps the view box')
  end
end

cases['html-footer-rights-keeps-version'] = function()
  local saved = quarto
  quarto = { doc = { language = {} }, metadata = { get = function() return nil end } }
  local ok, err = pcall(function()
    local meta = {
      version = pandoc.MetaInlines({ pandoc.Str('1.2') }),
      license = pandoc.MetaInlines({ pandoc.Str('CC0') }),
    }
    local footer = html_page.footer(meta)
    assert_equal(footer ~= nil and footer:find('>1.2<', 1, true) ~= nil, true, 'the version shows in the HTML footer')
    assert_equal(footer:find('CC0', 1, true), nil, 'the licence stays in the appendix')
  end)
  quarto = saved
  if not ok then
    error(err, 0)
  end
end

cases['html-footer-no-rights'] = function()
  local saved = quarto
  quarto = { doc = { language = {} }, metadata = { get = function() return nil end } }
  local ok, err = pcall(function()
    local meta = {
      license = pandoc.MetaInlines({ pandoc.Str('CC0') }),
      extensions = { mcanouil = { footer = {
        left = pandoc.MetaInlines({ pandoc.Str('rights') }),
        centre = pandoc.MetaInlines({}),
        right = pandoc.MetaList({ pandoc.MetaInlines({ pandoc.Str('rights') }), pandoc.MetaInlines({ pandoc.Str('logo') }) }),
      } } },
    }
    assert_equal(html_page.footer(meta), nil, 'rights and logo leave the HTML footer empty')
  end)
  quarto = saved
  if not ok then
    error(err, 0)
  end
end

return cases
