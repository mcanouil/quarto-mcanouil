--- @module "mcanouil-post"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Closing filter of the mcanouil extension
--- @description Returns the list of filter steps that run after the embedded tools.
--- Later steps are added by requiring their module and appending it to STEPS.

local document = require('document')
local sections = require('sections')
local html_page = require('html-page')

--- @type table[] The filter steps, run in order.
local STEPS = {
  sections.filter,
  document.authors_filter,
  html_page.authors_filter,
  html_page.chapter_filter,
  html_page.post_filter,
}

return STEPS
