require('lua-path')

local deck = require('deck')

local cases = {}

local function assert_equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

cases['deck-section-number'] = function()
  assert_equal(deck.section_number(2, 'gold'), '2', 'gold')
  assert_equal(deck.section_number(2, 'terminal'), '02', 'terminal')
  assert_equal(deck.section_number(12, 'terminal'), '12', 'terminal two digits')
end

cases['deck-page-on-right'] = function()
  local document = require('document')
  assert_equal(deck.page_on_right(document.furniture({}, 'deck')), true, 'default footer')
  local moved = { extensions = { mcanouil = { footer = { centre = 'page', right = 'title' } } } }
  assert_equal(deck.page_on_right(document.furniture(moved, 'deck')), false, 'page in the centre')
  local version = { extensions = { mcanouil = { footer = { right = 'version' } } } }
  assert_equal(deck.page_on_right(document.furniture(version, 'deck')), false, 'version on the right')
  local listed = { extensions = { mcanouil = { footer = { right = { 'page', 'logo' } } } } }
  assert_equal(deck.page_on_right(document.furniture(listed, 'deck')), true, 'page in a list on the right')
end

cases['deck-ground-gradient'] = function()
  assert_equal(deck.ground_gradient({ ['ground-1'] = '#111111', ['ground-2'] = '#222222' }),
    'linear-gradient(135deg, #111111, #222222)', 'gradient')
end

cases['deck-keeps-author-background'] = function()
  local attr = pandoc.Attr('', {}, { ['background-color'] = '#123456' })
  deck.extend_attr(attr, { 'dark' }, { ['background-color'] = '#000000', ['data-state'] = 'mc-dark' })
  assert_equal(attr.attributes['background-color'], '#123456', 'author colour kept')
  assert_equal(attr.attributes['data-state'], 'mc-dark', 'state added')
  local image = pandoc.Attr('', {}, { ['background-image'] = 'a.png' })
  deck.extend_attr(image, {}, { ['background-gradient'] = 'linear-gradient(red, blue)' })
  assert_equal(image.attributes['background-gradient'], nil, 'no gradient over an author image')
  local plain = pandoc.Attr('', {}, {})
  deck.extend_attr(plain, {}, { ['background-color'] = '#000000' })
  assert_equal(plain.attributes['background-color'], '#000000', 'colour set when the author set none')
end

cases['deck-ground-over-background-modifier'] = function()
  local attr = pandoc.Attr('', {}, { ['background-transition'] = 'fade', ['background-opacity'] = '0.5' })
  deck.extend_attr(attr, {}, { ['background-gradient'] = 'linear-gradient(red, blue)' })
  assert_equal(attr.attributes['background-gradient'], 'linear-gradient(red, blue)', 'gradient kept over a modifier')
end

cases['deck-merges-author-state'] = function()
  local attr = pandoc.Attr('', {}, { state = 'custom' })
  deck.extend_attr(attr, {}, { ['data-state'] = 'mc-dark' })
  assert_equal(attr.attributes['data-state'], 'custom mc-dark', 'author state first')
  assert_equal(attr.attributes.state, nil, 'state moved')
end

cases['deck-section-follows-slide-level'] = function()
  local h1 = pandoc.Header(1, 'Intro')
  assert_equal(deck.is_section(h1, 2), true, 'level 1 under slide-level 2')
  assert_equal(deck.is_section(h1, 1), false, 'level 1 under slide-level 1')
  assert_equal(deck.is_section(pandoc.Header(2, 'A'), 2), false, 'level 2')
end

return cases
