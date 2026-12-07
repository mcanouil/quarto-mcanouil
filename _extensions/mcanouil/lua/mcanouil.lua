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
local legacy_options = require(quarto.utils.resolve_path('legacy-options.lua'):gsub('%.lua$', ''))
local preset = require(quarto.utils.resolve_path('preset.lua'):gsub('%.lua$', ''))
local document = require(quarto.utils.resolve_path('document.lua'):gsub('%.lua$', ''))
local a11y = require(quarto.utils.resolve_path('a11y.lua'):gsub('%.lua$', ''))
local sections = require(quarto.utils.resolve_path('sections.lua'):gsub('%.lua$', ''))
local quote = require(quarto.utils.resolve_path('quote.lua'):gsub('%.lua$', ''))
local html_page = require(quarto.utils.resolve_path('html-page.lua'):gsub('%.lua$', ''))
local deck = require(quarto.utils.resolve_path('deck.lua'):gsub('%.lua$', ''))
local workshop = require(quarto.utils.resolve_path('workshop.lua'):gsub('%.lua$', ''))
local typst_elements = require(quarto.utils.resolve_path('typst-elements.lua'):gsub('%.lua$', ''))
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
