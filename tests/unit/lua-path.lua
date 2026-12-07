--- Put the Lua modules of the extension on `package.path`.
---
--- The `unit` layer of `quarto-extension-test` puts only this directory on
--- `package.path`, so each test file requires this module first. The path
--- comes from this file, not from the working directory.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local here = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'
package.path = here .. '../../_extensions/mcanouil/lua/?.lua;' .. package.path

return true
