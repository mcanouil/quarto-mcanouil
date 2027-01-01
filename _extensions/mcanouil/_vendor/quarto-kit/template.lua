--- @module "template"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief HTML and text for a value that a template partial writes
--- @description A filter gives HTML to a template partial through the metadata.
--- Quarto 1 writes a raw HTML block or inline as it is, and escapes a string.
--- Quarto 2 writes a string as it is, and writes nothing for a raw HTML element.
--- Quarto 2 also writes text as it is, with no escaping.
--- The value therefore depends on the engine. Raw content of the document body
--- needs none of this.

local loader = dofile((debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. 'loader.lua')
local engine = loader.vendor('engine')
local str = loader.vendor('string')

local M = {}

--- Answer block HTML as the value of a template variable.
--- Engine status: workaround (q2).
--- Reason: Quarto 2 templates write nothing for a raw HTML value.
--- Upstream: not filed
--- Remove when: q2 writes raw HTML values as Quarto 1 does.
--- @param markup string HTML
--- @return pandoc.MetaBlocks|string
function M.block(markup)
  if engine.is_quarto_1() then
    return pandoc.MetaBlocks({ pandoc.RawBlock('html', markup) })
  end
  return markup
end

--- Answer inline HTML as the value of a template variable.
--- Engine status: workaround (q2).
--- Reason: Quarto 2 templates write nothing for a raw HTML value.
--- Upstream: not filed
--- Remove when: q2 writes raw HTML values as Quarto 1 does.
--- @param markup string HTML, with its text escaped
--- @return pandoc.MetaInlines|string
function M.inline(markup)
  if engine.is_quarto_1() then
    return pandoc.MetaInlines({ pandoc.RawInline('html', markup) })
  end
  return markup
end

--- Answer text as the value of a template variable. Quarto 1 escapes it,
--- and keeps the formatting of inlines. Quarto 2 writes a value as it is, so
--- the text is escaped here, without its formatting.
--- Engine status: workaround (q2).
--- Reason: Quarto 2 templates write metadata values unescaped. Once q2 escapes them, this text is escaped twice.
--- Upstream: not filed
--- Remove when: q2 escapes metadata values in templates.
--- @param value string|pandoc.Inlines Text, not yet escaped
--- @return pandoc.MetaString|pandoc.MetaInlines|string
function M.text(value)
  local plain = type(value) == 'string'
  if not engine.is_quarto_1() then
    return str.escape_html(plain and value or pandoc.utils.stringify(value))
  end
  if plain then
    return pandoc.MetaString(value)
  end
  return pandoc.MetaInlines(value)
end

return M
