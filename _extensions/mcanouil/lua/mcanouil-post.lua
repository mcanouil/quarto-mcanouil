--- @module "mcanouil-post"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Closing filter of the mcanouil extension
--- @description Returns the list of filter steps that run after the embedded tools.
--- Later steps are added by requiring their module and appending it to STEPS.

local sections = require(quarto.utils.resolve_path('sections.lua'):gsub('%.lua$', ''))
local chapter_header = require(quarto.utils.resolve_path('chapter-header.lua'):gsub('%.lua$', ''))
local html_page = require(quarto.utils.resolve_path('html-page.lua'):gsub('%.lua$', ''))

--- @type table[] The filter steps, run in order.
local STEPS = {
  sections.filter,
  chapter_header.filter,
  html_page.post_filter,
}

return STEPS
