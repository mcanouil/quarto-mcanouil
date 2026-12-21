--- @module "typst-elements"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Structured elements in Typst: callouts, code, keys and details
--- @description Writes the Typst calls that typst/lib/styles.typ styles from
--- the preset tokens.
---
--- Before Quarto's filters, each callout gets the type marker of the common
--- `typst-pdfua` module, which `kit-callout-with` reads in Typst, and each table
--- loses the column widths that Pandoc derives from its source.
---
--- After Quarto's filters and the embedded tools:
--- - inline code goes in `#mc-inline-code[...]`, in place of the box of the
---   embedded code-window, whose fill comes from the highlighting theme;
--- - a `<kbd>` pair becomes `#mc-kbd[...]`, and a `<details>` with its
---   `<summary>` becomes `#mc-details([...], [...])`, which Pandoc drops otherwise;
--- - a table goes in `#mc-fit-table[...]`, which fits it to the text column.

local ctx = require('kit').ctx
local typst_pdfua = require('kit').loader.common('typst-pdfua')

local M = {}

--- Put the type marker of a Typst callout in front of its body.
--- @param callout table Quarto callout node
--- @return table|nil Callout
local function mark_callout(callout)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  return typst_pdfua.mark_callout(callout)
end

--- Answer whether an inline is the raw Typst box that the embedded code-window
--- puts around inline code, and the text that closes it.
--- @param inline pandoc.Inline|nil
--- @return string|nil Closing text, or nil when the inline is no such box
local function code_box_closing(inline)
  if inline == nil or inline.t ~= 'RawInline' or inline.format ~= 'typst' then
    return nil
  end
  if inline.text:match('^#box%(fill: .*%)%[$') then
    return ']'
  end
  if inline.text:match('^#context { .*box%(fill: .*%)%[$') then
    return '] }'
  end
  return nil
end

--- Add inline code to a list of inlines, in the inline code box of the preset.
--- @param result pandoc.Inlines
--- @param code pandoc.Code
local function insert_code(result, code)
  result:insert(pandoc.RawInline('typst', '#mc-inline-code['))
  result:insert(code)
  result:insert(pandoc.RawInline('typst', ']'))
end

--- Answer whether an inline is one that rewrite_inlines changes.
--- @param inline pandoc.Inline
--- @return boolean
local function rewritable(inline)
  return inline.t == 'Code'
    or (inline.t == 'RawInline' and (inline.format == 'html' or code_box_closing(inline) ~= nil))
end

--- Rewrite the inline code and the keys of a list of inlines.
--- @param inlines pandoc.Inlines
--- @return pandoc.Inlines|nil
local function rewrite_inlines(inlines)
  if not inlines:find_if(rewritable) then
    return nil
  end
  local result = pandoc.Inlines({})
  local changed = false
  local index = 1
  while index <= #inlines do
    local inline = inlines[index]
    local closing = code_box_closing(inline)
    local code = inlines[index + 1]
    local after = inlines[index + 2]
    if
      closing
      and code ~= nil
      and code.t == 'Code'
      and after ~= nil
      and after.t == 'RawInline'
      and after.text == closing
    then
      insert_code(result, code)
      changed = true
      index = index + 3
    elseif inline.t == 'Code' then
      insert_code(result, inline)
      changed = true
      index = index + 1
    elseif inline.t == 'RawInline' and inline.format == 'html' and inline.text:match('^<kbd>$') then
      result:insert(pandoc.RawInline('typst', '#mc-kbd['))
      changed = true
      index = index + 1
    elseif inline.t == 'RawInline' and inline.format == 'html' and inline.text:match('^</kbd>$') then
      result:insert(pandoc.RawInline('typst', ']'))
      changed = true
      index = index + 1
    else
      result:insert(inline)
      index = index + 1
    end
  end
  return changed and result or nil
end

--- @type table<string, string> Typst text for each HTML tag of a details element.
local DETAILS_TAGS = {
  ['<summary>'] = '[',
  ['</summary>'] = '], [',
  ['</details>'] = '])',
}

--- Answer the HTML tag of a raw block of a details element.
--- @param block pandoc.Block
--- @return string|nil Tag: `<details>`, `<summary>`, `</summary>` or `</details>`
local function details_tag(block)
  if block.t ~= 'RawBlock' or block.format ~= 'html' then
    return nil
  end
  local text = block.text:gsub('^%s+', ''):gsub('%s+$', '')
  if text:match('^<details[%s>]') or text == '<details>' then
    return '<details>'
  end
  if DETAILS_TAGS[text] then
    return text
  end
  return nil
end

--- Rewrite the details elements of a list of blocks. Each must read
--- `<details>`, `<summary>`, summary, `</summary>`, content, `</details>`,
--- and may hold other details elements in its content; otherwise the list
--- stays as it is.
--- @param blocks pandoc.Blocks
--- @return pandoc.Blocks|nil
local function rewrite_details(blocks)
  local expected = {}
  local found = false
  for index, block in ipairs(blocks) do
    local tag = details_tag(block)
    if tag == '<details>' then
      local next_tag = blocks[index + 1] and details_tag(blocks[index + 1])
      if next_tag ~= '<summary>' then
        return nil
      end
      table.insert(expected, '<summary>')
      found = true
    elseif tag ~= nil then
      if expected[#expected] ~= tag then
        return nil
      end
      table.remove(expected)
      if tag == '<summary>' then
        table.insert(expected, '</summary>')
      elseif tag == '</summary>' then
        table.insert(expected, '</details>')
      end
    end
  end
  if not found or #expected > 0 then
    return nil
  end
  local result = pandoc.Blocks({})
  for _, block in ipairs(blocks) do
    local tag = details_tag(block)
    if tag == '<details>' then
      result:insert(pandoc.RawBlock('typst', '#mc-details('))
    elseif tag ~= nil then
      result:insert(pandoc.RawBlock('typst', DETAILS_TAGS[tag]))
    else
      result:insert(block)
    end
  end
  return result
end

--- Drop the column widths that Pandoc derives from the source of a table, so that Typst sizes
--- the columns by their content. Quarto sets the widths of `tbl-colwidths` after this step.
--- @param tbl pandoc.Table
--- @return pandoc.Table|nil
local function drop_widths(tbl)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  tbl.colspecs = tbl.colspecs:map(function(spec)
    return { spec[1], pandoc.ColWidthDefault }
  end)
  return tbl
end

--- Put a table in `#mc-fit-table[...]`, which fits it to the text column.
--- @param tbl pandoc.Table
--- @return pandoc.Blocks
local function fit_table(tbl)
  return pandoc.Blocks({ pandoc.RawBlock('typst', '#mc-fit-table['), tbl, pandoc.RawBlock('typst', ']') })
end

--- Rewrite the structured elements of a Typst document.
--- @param doc pandoc.Pandoc
--- @return pandoc.Pandoc|nil
local function rewrite(doc)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  return doc:walk({
    Inlines = rewrite_inlines,
    Blocks = rewrite_details,
    Table = fit_table,
  })
end

--- @type table Filter step that marks callouts and drops the derived table widths, before Quarto's filters.
M.pre_filter = { Callout = ctx.guard(mark_callout), Table = ctx.guard(drop_widths) }

--- @type table Filter step that rewrites the elements, after the embedded tools.
M.post_filter = { Pandoc = ctx.guard(rewrite) }

return M
