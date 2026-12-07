--- @module "mcanouil"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Entry filter of the mcanouil extension
--- @description Checks the options under `extensions.mcanouil` against
--- `_schema.yml` at each render, with the vendored `schema-check.lua`, which
--- warns about an unknown key or a wrong type, then runs the filter steps in
--- order. Later steps are added by requiring their module and appending it
--- to STEPS.

local kit = require('kit')
local legacy_options = require('legacy-options')
local preset = require('preset')
local document = require('document')
local a11y = require('a11y')
local sections = require('sections')
local quote = require('quote')
local html_page = require('html-page')
local deck = require('deck')
local workshop = require('workshop')
local typst_elements = require('typst-elements')
local schema = require(quarto.utils.resolve_path('../_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))

local check = kit.loader.vendor('schema-check')

--- @type table The options check, built once for the render.
local checker = check.new(schema, 'mcanouil', '../_schema.yml')

--- @type table[] The filter steps, run in order.
local STEPS = {
  legacy_options.filter,
  preset.filter,
  kit.labels_filter,
  document.filter,
  a11y.alt_text_filter,
  a11y.filter,
  sections.pre_filter,
  quote.filter,
  typst_elements.pre_filter,
  workshop.filters[1],
  workshop.filters[2],
  workshop.filters[3],
  html_page.filter,
  deck.filter,
}

return check.guard(checker, STEPS)
