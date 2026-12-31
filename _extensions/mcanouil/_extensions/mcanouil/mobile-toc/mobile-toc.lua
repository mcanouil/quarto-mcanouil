--- Mobile TOC - Filter
--- @module "mobile-toc"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Load the narrow-screen table of contents on pages that have one.
--- @description Adds the script and the stylesheet to Bootstrap HTML pages
--- whose `toc` is on, and writes the options block that the script reads
--- into the head. The close label is the default text, or the `language` key
--- `mobile-toc-close` when the project or the page sets one.

local check = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/schema-check.lua'):gsub('%.lua$', ''))
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))
local str = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/string.lua'):gsub('%.lua$', ''))

--- The schema check, built once per render.
--- `check.guard` wraps the filter at the end of this file, so a page with
--- `enabled: false` runs none of it and gets no script and no style.
local checker = check.new(schema, 'mobile-toc')

--- Close label when the `language` key is unset or empty.
local DEFAULT_CLOSE_LABEL = 'Close'

--- Quarto 1 development builds report 99.9.9, so they are not Quarto 2.
local IS_QUARTO_2 = quarto.version >= '2' and quarto.version < '99'

--- Check that the page has a table of contents that the script can show.
--- In Quarto 1, the `toc` option is not in the metadata at this stage, so the
--- filter reads the writer options, which also cover a `toc` set under the format.
--- Quarto 2 gives a filter the default writer options, and the merged `toc` is
--- in the metadata.
--- @param meta table The document metadata
--- @return boolean True when the page uses Bootstrap and Quarto builds a table of contents
local function has_toc(meta)
  if not quarto.doc.has_bootstrap() or FORMAT == 'revealjs' then
    return false
  end
  if not IS_QUARTO_2 then
    return PANDOC_WRITER_OPTIONS.table_of_contents == true
  end
  local toc = meta.toc
  return toc == true or pandoc.utils.stringify(toc or '') == 'auto'
end

--- Resolve the label of the close button.
--- @return string The `mobile-toc-close` language key, or the default text
local function resolve_close_label()
  local language = quarto.doc.language or {}
  local value = language['mobile-toc-close']
  if type(value) == 'string' and value ~= '' then
    return value
  end
  return DEFAULT_CLOSE_LABEL
end

--- Add the dependency and the options block to the page.
--- @param meta table The document metadata
--- @return nil
local function publish_options(meta)
  if not has_toc(meta) then
    return nil
  end
  local stylesheets = { 'mobile-toc.css' }
  -- Quarto 2 ships no Bootstrap Icons with a single HTML document, and removes
  -- the top padding of each child of #quarto-content on a narrow screen.
  if IS_QUARTO_2 then
    table.insert(stylesheets, 'mobile-toc-q2.css')
  end
  quarto.doc.add_html_dependency({
    name = 'mobile-toc',
    scripts = { 'mobile-toc.js' },
    stylesheets = stylesheets,
  })
  local json = str.json_for_script({ labels = { close = resolve_close_label() } })
  quarto.doc.include_text(
    'in-header',
    '<script type="application/json" id="mobile-toc-options">' .. json .. '</script>'
  )
  return nil
end

return check.guard(checker, {
  { Meta = publish_options },
})
