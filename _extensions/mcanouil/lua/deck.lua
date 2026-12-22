--- @module "deck"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Slide types of a Reveal.js deck
--- @description Builds the settings of the common `deck` module from the
--- mcanouil options: the title, section and closing slides on the ground of
--- the preset with its corner motif, a slide with the `dark` class on the
--- dark paper, numbered section slides (two digits for `terminal`), the
--- three footer slots of `extensions.mcanouil.footer`, and the title slide
--- data of `common/revealjs/title-slide.html`: the kicker (the event, or the
--- session of a workshop), the duration of a workshop, the rights, the logo
--- and the speakers, each with the postal address of the first affiliation.
--- Adds the end matter slides (funding, CRediT table, citation) and the
--- closing slide of `extensions.mcanouil.closing` with the common
--- `end-matter` and `closing` modules, the motif of the preset as the
--- `--kit-motif` mask and the `--kit-motif-image` image that
--- `common/scss/deck.scss` and `revealjs/slides.scss` draw, and the style
--- layer of the preset after the theme, so that it wins over the theme.

local kit = require('kit')
local preset = require('preset')
local document = require('document')
local workshop = require('workshop')
local html_page = require('html-page')
local ctx = kit.ctx
local data_uri = kit.loader.common('data-uri')
local slots = kit.loader.common('slots')
local authors = kit.loader.common('authors')
local motifs = kit.loader.common('motifs')
local closing = kit.loader.common('closing')
local end_matter = kit.loader.common('end-matter')
local deck = kit.loader.common('deck')

local M = {}

--- @type string Warning when the footer has no slide number in its right slot.
M.SLIDE_NUMBER_WARNING = 'the deck footer has no "page" in its right slot, so the slide number is off; '
  .. 'set extensions.mcanouil.footer.right to page to show it.'

--- @type table<string, string> Style of the section numbers of each preset that does not use `decimal`.
M.NUMBER_STYLES = { terminal = 'padded' }

--- @type string Class of the closing slide.
M.CLOSING_CLASS = 'mc-closing'

--- @type string Class of a section slide whose background colour the author sets, so the ground gradient does not cover it.
M.OWN_BACKGROUND_CLASS = 'mc-own-background'

--- Answer whether the right footer slot of a deck holds the slide number,
--- alone or in a list. Reveal.js draws the slide number in one place only, at
--- the end of the right slot.
--- @param furniture table Furniture from `document.furniture`
--- @return boolean
local function page_on_right(furniture)
  local right = furniture.footer.right
  return slots.names_field({ left = { kind = 'empty' }, centre = { kind = 'empty' }, right = right }, 'page')
end

--- Answer the motif of a preset as a CSS image in the colours of the ground:
--- an image cannot read the custom properties of the page, so each token
--- of the SVG takes its hex value from the dark tokens.
--- @param name string Motif name
--- @param tokens table<string, string> Hex colour of each dark token
--- @return string CSS `url()` value
local function motif_image(name, tokens)
  local svg = motifs.svg(name, {}, ctx):gsub('var%(%-%-kit%-([%w%-]+)%)', function(token)
    return assert(tokens[token], 'motif colour token "' .. token .. '" has no value.')
  end)
  return html_page.svg_url(svg)
end

--- Answer the speakers of the title slide: each author with the postal
--- address of the first affiliation as its name, as the speaker lines
--- showed it before the common title slide. The common `deck` module keeps
--- the name, the degrees, the first affiliation, its link and the photo.
--- @param list KitAuthor[] Authors from `authors.collect`
--- @return KitAuthor[]
local function speakers(list)
  local result = {}
  for _, author in ipairs(list) do
    local first = author.affiliations and author.affiliations[1]
    local copy = setmetatable({}, { __index = author })
    if first ~= nil then
      copy.affiliations = { { name = document.affiliation_line(first), url = first.url } }
    end
    result[#result + 1] = copy
  end
  return result
end

--- Answer the closing slide, from `extensions.mcanouil.closing`, on the
--- ground: the title, the content of `text` or `file`, the links as plain
--- text, so they read in a PDF export too, and one licence line: `licence`,
--- or else the rights (the version, the copyright and the licence).
--- @param value any Closing options: `title`, `text` or `file`, `links` and `licence`, or `true`
--- @param meta table Document metadata
--- @return pandoc.Blocks Closing slide
local function closing_slide(value, meta)
  local parts, settings = kit.closing_parts(value)
  parts.rights = false
  parts.contacts = false
  local model = closing.model(meta, parts, ctx)
  local licence = settings.licence ~= nil and pandoc.Inlines(pandoc.utils.stringify(settings.licence)) or slots.rights(meta)
  if #licence > 0 then
    model.licence = licence
  end
  return closing.deck(model, {
    classes = { deck.BACKGROUND_CLASSES.ground, deck.MOTIF_CLASS, M.CLOSING_CLASS, deck.DARK_BACKGROUND_CLASS },
    attributes = { ['data-footer'] = 'false', ['data-state'] = deck.BARE_STATE .. ' ' .. deck.DARK_STATE },
  })
end

--- Answer the footer logo: one `kit-logo` image in a `brand-mode: dark`
--- deck (the dark image) or when both sides are one file; else the light
--- image and the dark image, which `common/scss/deck.scss` swaps on a slide
--- with a dark background.
--- @param resolved KitLogo Logo from `document.logo`
--- @param meta table Document metadata
--- @return string HTML
local function footer_logo(resolved, meta)
  local dark = meta['brand-mode'] ~= nil and pandoc.utils.stringify(meta['brand-mode']) == 'dark'
  return document.logo_html(resolved, dark and { 'dark' } or { 'light', 'dark' }, 'kit-logo')
end

--- Fill a footer of the deck with the three slots. The author's own footer
--- text, from `footer` or a slide's `.footer` division, takes the centre slot.
--- @param div pandoc.Div The `footer-default` division, or a slide footer
--- @param state table Deck state: `furniture`, `logo`, `resolve`, `number`
local function fill_footer(div, state)
  local content = deck.footer(state.furniture, state.logo, {
    resolve = state.resolve,
    own = pandoc.utils.blocks_to_inlines(div.content),
    number = state.number,
  })
  -- Quarto's support plugin sets an inline `display` on the footer at each slide change, so the slot grid goes on
  -- an inner row rather than on the footer.
  div.content = { pandoc.Plain({ pandoc.Span(content, { class = 'kit-footer-row' }) }) }
  if not div.classes:includes('kit-footer') then
    div.classes:insert('kit-footer')
  end
end

--- Answer the kicker of the title slide: the session of a workshop, else
--- the event.
--- @param meta table Document metadata
--- @param doc_type string Document type
--- @return any|nil Kicker
local function title_kicker(meta, doc_type)
  if doc_type == 'workshop' then
    local session = workshop.session_text(meta)
    if session then
      return pandoc.Inlines(session)
    end
  end
  return kit.options(meta).event
end

--- Add the bibliography. Quarto shrinks the slide that holds the `refs`
--- division, so on a section slide the bibliography gets a slide of its own,
--- with the title of the section.
--- @param blocks pandoc.Blocks Blocks of the deck so far, changed in place
--- @param refs pandoc.Div The `refs` division
--- @param section pandoc.Header|nil Heading of the section slide that is still open
--- @param slide_level integer Slide level of the deck
local function add_references(blocks, refs, section, slide_level)
  if section then
    blocks:insert(pandoc.Header(slide_level, section.content:clone(),
      pandoc.Attr(section.identifier .. '-list', { 'unnumbered', 'unlisted' })))
  end
  blocks:insert(refs)
end

--- Walk the top-level blocks and the Quarto furniture, and add the slide types.
--- @param doc pandoc.Pandoc Document
--- @return pandoc.Pandoc Document
local function arrange(doc)
  if not quarto.doc.is_format('revealjs') then
    return doc
  end
  quarto.doc.add_html_dependency({
    name = 'kit-deck',
    version = '1.0.0',
    scripts = { { path = kit.dir .. '/common/revealjs/deck.js', afterBody = true } },
  })
  local meta = doc.meta
  local preset_name = preset.name(meta)
  local motif = preset.read(preset_name).motif
  local dark = preset.tokens(meta).dark
  local doc_type = (document.resolve(meta, 'mcanouil-revealjs') or { type = 'deck' }).type
  local furniture = document.furniture(meta, doc_type)
  local resolved_logo = document.logo(meta)
  local slide_number = meta.slideNumber
  local number_off = slide_number == false or (slide_number ~= nil and pandoc.utils.stringify(slide_number) == 'false')
  if not page_on_right(furniture) and not number_off then
    ctx.warn(M.SLIDE_NUMBER_WARNING)
    meta.slideNumber = false
  end
  local footer_state = {
    furniture = furniture,
    logo = resolved_logo and footer_logo(resolved_logo, meta),
    resolve = function(slot) return document.resolve_slot(slot, meta, 'revealjs') end,
    number = not number_off,
  }
  local section_settings = {
    background = 'ground',
    number = { show = true, style = M.NUMBER_STYLES[preset_name] },
  }
  local sections = 0
  local has_refs = false
  doc:walk({
    Div = function(div) has_refs = has_refs or div.identifier == 'refs' end,
  })
  local slide_level = PANDOC_WRITER_OPTIONS.slide_level or 2
  local blocks = pandoc.Blocks({})
  local open_section = nil
  for _, block in ipairs(doc.blocks) do
    if block.t == 'Header' and block.level <= slide_level then
      open_section = nil
    end
    if block.t == 'Header' and deck.is_section(block, slide_level) then
      open_section = block
      if not block.classes:includes('unnumbered') then
        sections = sections + 1
      end
      if block.attributes['background-color'] ~= nil or block.attributes['data-background-color'] ~= nil then
        block.classes:insert(M.OWN_BACKGROUND_CLASS)
      end
      blocks:extend(deck.section_slide(block, sections, section_settings))
    elseif block.t == 'Header' and block.classes:includes(deck.DARK_CLASS) then
      deck.dark_slide(block.attr, { paper = dark.paper })
      blocks:insert(block)
    elseif block.t == 'Div' and block.identifier == 'refs' then
      add_references(blocks, block, open_section, slide_level)
      open_section = nil
    elseif block.t == 'Div' and block.classes:includes('footer') then
      fill_footer(block, footer_state)
      blocks:insert(block)
    elseif block.t == 'Div' and block.classes:includes('quarto-auto-generated-content') then
      block = block:walk({
        Div = function(div)
          if div.classes:includes('footer-default') then
            fill_footer(div, footer_state)
            return div
          end
        end,
        -- The title slide carries the logo. Quarto's slide logo would repeat
        -- it, and its `has-logo` class moves the slide number to the top.
        RawInline = function(raw)
          if raw.format == 'html' and raw.text:find('class="slide-logo"', 1, true) then
            return {}
          end
        end,
      })
      blocks:insert(block)
    else
      blocks:insert(block)
    end
  end
  local list = authors.collect(meta, ctx)
  local closing_value = kit.options(meta).closing
  local has_closing = closing_value ~= nil and closing_value ~= false
  local matter = end_matter.blocks(meta, 'revealjs', { authors = list }, ctx)
  -- Pandoc adds the bibliography at the end of a deck with no `refs` division,
  -- which can be the closing slide, the end matter or a section slide.
  if not has_refs and (has_closing or #matter > 0 or open_section) and #pandoc.utils.references(doc) > 0 then
    add_references(blocks, pandoc.Div({}, { id = 'refs' }), open_section, slide_level)
  end
  if has_closing or #matter > 0 then
    blocks = end_matter.place(blocks, matter)
  end
  if has_closing then
    blocks:extend(closing_slide(closing_value, meta))
  end
  doc.blocks = blocks

  deck.title_slide(meta, {
    kicker = title_kicker(meta, doc_type),
    rights = slots.rights(meta),
    background = 'ground',
    authors = 'compact',
    people = speakers(list),
    logo = resolved_logo and document.logo_html(resolved_logo, { 'dark' }),
    duration = doc_type == 'workshop' and workshop.duration_field(meta) or nil,
  }, ctx)
  quarto.doc.include_text('in-header', table.concat({
    '<style id="mcanouil-deck-preset">',
    preset.ROOT_SCOPE .. ' { --kit-motif: ' .. html_page.motif_mask(motif) .. '; --kit-motif-image: '
      .. motif_image(motif, dark) .. '; }',
    data_uri.read(kit.dir .. '/revealjs/presets/' .. preset_name .. '.css', 'preset style file'),
    '</style>',
  }, '\n'))
  return doc
end

--- @type table Filter step of the entry filter.
M.filter = { Pandoc = ctx.guard(arrange) }

return M
