--- Unit tests of `common/lua/terminal.lua`.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local terminal = helpers.loader.common('terminal')
local equal, contains = helpers.equal, helpers.contains

local cases = {}

--- @param text string
--- @param classes string[]|nil
--- @param identifier string|nil
--- @return pandoc.CodeBlock
local function block(text, classes, identifier)
  return pandoc.CodeBlock(text, pandoc.Attr(identifier or '', classes or { 'bash', 'terminal' }))
end

cases['terminal-parse-not-terminal'] = function()
  local ctx = helpers.ctx()
  equal(terminal.parse(block('$ ls', { 'bash' }), ctx), nil, 'plain block')
end

cases['terminal-parse-no-language-warns'] = function()
  local ctx, warnings = helpers.ctx()
  equal(terminal.parse(block('$ ls', { 'terminal' }), ctx), nil, 'no language')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], '{.bash .terminal}', 'warning names the fix')
end

cases['terminal-parse-lines'] = function()
  local ctx = helpers.ctx()
  local lines = terminal.parse(block('$ echo hi\nhi\n$ ls \\\n  -la\n$\n  $ usage'), ctx)
  equal(#lines, 6, 'line count')
  equal(lines[1].prompt, '$', 'prompt')
  equal(lines[1].text, 'echo hi', 'prompt removed')
  equal(lines[1].kind, 'command', 'command')
  equal(lines[2].kind, 'output', 'output')
  equal(lines[2].prompt, nil, 'output has no prompt')
  equal(lines[4].kind, 'command', 'continuation is a command')
  equal(lines[4].prompt, nil, 'continuation has no prompt')
  equal(lines[5].text, ' ', 'empty command keeps one space')
  equal(lines[6].kind, 'output', 'indented dollar is output')
  equal(terminal.text(lines), 'echo hi\nhi\nls \\\n  -la\n \n  $ usage', 'text')
end

cases['terminal-html-style-and-id'] = function()
  local ctx = helpers.ctx()
  local code = block('$ ls\nfile')
  local result = terminal.html(terminal.parse(code, ctx), { block = code, index = 2, label = 'Terminal' })
  equal(result.block.identifier, 'kit-terminal-2', 'identifier')
  equal(result.block.text, 'ls\nfile', 'text')
  equal(result.block.classes:includes('kit-terminal'), true, 'class')
  equal(result.block.classes:includes('kit-dark-surface'), true, 'print class')
  equal(result.block.attributes['code-window-auto-label'], 'Terminal', 'label')
  contains(result.css, '#kit-terminal-2-1::before { content: "$ "; content: "$ " / ""; }', 'prompt rule')
  equal(result.css:find('-2::before', 1, true), nil, 'no rule on output')
end

cases['terminal-html-escapes-identifier'] = function()
  local ctx = helpers.ctx()
  local code = block('$ ls', nil, '1a.b')
  local result = terminal.revealjs(terminal.parse(code, ctx), { block = code, index = 1 })
  contains(result.css, '#\\31 a\\.b-1::before', 'escaped selector')
end

cases['terminal-typst-call'] = function()
  local ctx = helpers.ctx()
  local code = block('$ ls\nfile\n$ pwd')
  local blocks = terminal.typst(terminal.parse(code, ctx), { block = code })
  equal(#blocks, 3, 'three blocks')
  contains(blocks[1].text, 'kit-terminal-skylighting(prompts: (1, 3))', 'prompts')
  equal(blocks[2].text, 'ls\nfile\npwd', 'text')
end

cases['terminal-typst-single-prompt'] = function()
  local ctx = helpers.ctx()
  local code = block('$ ls')
  local blocks = terminal.typst(terminal.parse(code, ctx), { block = code })
  contains(blocks[1].text, 'prompts: (1,)', 'one-item array')
end

cases['terminal-highlighted'] = function()
  equal(terminal.highlighted(pandoc.CodeBlock('x', { class = 'bash' })), true, 'a language')
  equal(terminal.highlighted(pandoc.Code('x', { class = 'bash' })), true, 'inline code')
  equal(terminal.highlighted(pandoc.CodeBlock('x', { class = 'nolang' })), false, 'no language')
end

cases['terminal-css-identifier'] = function()
  equal(terminal.css_identifier('shell'), 'shell', 'plain')
  equal(terminal.css_identifier('1a.b'), '\\31 a\\.b', 'leading digit and dot')
  equal(terminal.css_identifier('-2x'), '-\\32 x', 'dash and digit')
end

return cases
