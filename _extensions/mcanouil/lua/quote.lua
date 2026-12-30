--- @module "quote"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Attribution of block quotes in Typst, HTML and Reveal.js
--- @description A block quote whose last paragraph starts with an em dash, an
--- en dash or `--` has an attribution, and the dash is dropped. In Typst, the
--- quote is written as `#quote(block: true, attribution: [...])[...]`, so that
--- the Typst show rule styles the attribution; a quote without that paragraph
--- is left to Pandoc. In HTML, every quote is written as
--- `<figure class="mc-quote" data-mc-label="..."><blockquote>...</blockquote>`,
--- and the attribution, when there is one, as the caption of the figure,
--- `<figcaption class="mc-quote-attribution">`, so that it is announced as the
--- source, not as quoted text. The label is for the decoration that the
--- preset style sheet draws as generated content with an empty alternative
--- text. A GitHub alert (`> [!NOTE]`) is left to Quarto, which makes it a
--- callout. Reveal.js decks use the same figure.

local kit = require('kit')
local ctx = kit.ctx
local str = kit.loader.vendor('string')

local M = {}

local attribution_of = kit.loader.common('quote').attribution

--- Rewrite a block quote that has an attribution.
--- @param quote pandoc.BlockQuote Block quote
--- @return pandoc.Blocks|nil Raw Typst around the content, or nil to keep the quote
local function convert(quote)
  local attribution, body = attribution_of(quote, ctx)
  if attribution == nil then
    return nil
  end
  local blocks = pandoc.Blocks({})
  blocks:insert(pandoc.RawBlock('typst', '#quote(block: true, attribution: ['))
  blocks:insert(pandoc.Plain(attribution))
  blocks:insert(pandoc.RawBlock('typst', '])['))
  blocks:extend(body)
  blocks:insert(pandoc.RawBlock('typst', ']'))
  return blocks
end

--- Answer whether a block quote is a GitHub alert, such as `> [!NOTE]`.
--- @param quote pandoc.BlockQuote Block quote
--- @return boolean
local function is_alert(quote)
  local first = quote.content[1]
  if first == nil or (first.t ~= 'Para' and first.t ~= 'Plain') then
    return false
  end
  return pandoc.utils.stringify(first.content):match('^%[!%a+%]') ~= nil
end

--- Rewrite a block quote as an HTML figure: the quote, then its attribution,
--- when it has one, as the caption. The figure carries the label of the
--- decoration in `data-mc-label`. HTML pages and Reveal.js decks use it.
--- @param quote pandoc.BlockQuote Block quote
--- @param label string Text of the quote label, for example `Quote`
--- @return pandoc.Blocks|nil Raw HTML around the content, or nil to keep the quote (a GitHub alert)
function M.html(quote, label)
  if not quote.content or #quote.content == 0 or is_alert(quote) then
    return nil
  end
  local data = ' data-mc-label="' .. str.escape_attribute(label) .. '"'
  local attribution, body = attribution_of(quote, ctx)
  local blocks = pandoc.Blocks({ pandoc.RawBlock('html', '<figure class="mc-quote"' .. data .. '>\n<blockquote>') })
  blocks:extend(body or quote.content)
  blocks:insert(pandoc.RawBlock('html', '</blockquote>'))
  if attribution then
    blocks:insert(pandoc.RawBlock('html', '<figcaption class="mc-quote-attribution"' .. data .. '>'))
    blocks:insert(pandoc.Plain(attribution))
    blocks:insert(pandoc.RawBlock('html', '</figcaption>'))
  end
  blocks:insert(pandoc.RawBlock('html', '</figure>'))
  return blocks
end

--- Rewrite a block quote for the output format: Typst, or HTML, which
--- includes Reveal.js. Other formats keep the quote.
--- @param quote pandoc.BlockQuote Block quote
--- @return pandoc.Blocks|nil
local function rewrite(quote)
  if quarto.doc.is_format('typst') then
    return convert(quote)
  end
  if quarto.doc.is_format('html') then
    return M.html(quote, ctx.label('mcanouil-quote'))
  end
  return nil
end

--- @type table Filter step of the entry filter.
M.filter = { BlockQuote = ctx.guard(rewrite) }

return M
