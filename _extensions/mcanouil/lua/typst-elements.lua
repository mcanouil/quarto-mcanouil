--- @module "typst-elements"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Structured elements in Typst: callouts, code, keys and details
--- @description Writes the Typst calls that typst/lib/styles.typ styles from
--- the preset tokens.
---
--- Before Quarto's filters, each callout gets a marker as the first block of its
--- body: `#metadata((mc-callout: "<type>", appearance: "<appearance>", titled: <bool>))`.
--- Quarto's Typst callout call carries no type, so the `callout` function of
--- the template reads the marker and drops it from the body.
--- Upstream: quarto-dev/quarto-cli issue 15414, pull request 15415, which pass
--- `kind` and `appearance` to `callout`.
--- Remove when: the minimum Quarto version passes them; then drop
--- `mark_callout`, `M.pre_filter` and the marker reading in styles.typ.
---
--- After Quarto's filters and the embedded tools:
--- - inline code goes in `#mc-inline-code[...]`, in place of the box of the
---   embedded code-window, whose fill comes from the highlighting theme;
--- - a `<kbd>` pair becomes `#mc-kbd[...]`, and a `<details>` with its
---   `<summary>` becomes `#mc-details([...], [...])`, which Pandoc drops otherwise.

local ctx = require('kit').ctx
local escape = require('kit').loader.common('escape')

local M = {}

--- Answer the marker that the Typst `callout` function reads.
--- @param kind string Callout type, for example `note`
--- @param appearance string|nil Callout appearance: `default`, `simple` or `minimal`
--- @param titled boolean True when the callout has its own title
--- @return string Typst code
function M.callout_marker(kind, appearance, titled)
  return string.format(
    '#metadata((mc-callout: %s, appearance: %s, titled: %s))',
    escape.typst_string(kind),
    escape.typst_string(appearance or 'default'),
    tostring(titled)
  )
end

--- Put the marker of a callout in front of its body.
--- @param callout table Quarto callout node
--- @return table|nil Callout
local function mark_callout(callout)
  if not quarto.doc.is_format('typst') then
    return nil
  end
  local titled = callout.title ~= nil and not quarto.utils.is_empty_node(callout.title)
  local marker = M.callout_marker(callout.type or 'note', callout.appearance, titled)
  local content = pandoc.Blocks({ pandoc.RawBlock('typst', marker) })
  if callout.content ~= nil then
    content:extend(quarto.utils.as_blocks(callout.content))
  end
  callout.content = content
  return callout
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
  })
end

--- @type table Filter step that marks callouts, before Quarto's filters.
M.pre_filter = { Callout = ctx.guard(mark_callout) }

--- @type table Filter step that rewrites the elements, after the embedded tools.
M.post_filter = { Pandoc = ctx.guard(rewrite) }

return M
