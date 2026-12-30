--- @module "preset"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Preset selection and token delivery, on the common palette
--- @description Reads the preset named by `extensions.mcanouil.preset` with the
--- common `presets` module, takes the user `_brand.yml` colours as overrides of
--- the common `palette` resolver, which lifts each failing pair and never
--- stops, and logs each lifted preset or user colour. HTML and Reveal.js get
--- the `--kit-*` tokens in the `kit-tokens` dependency, with the `--mc-*`
--- names mapped to them; Typst gets the `kit-tokens`, `kit-scheme` and
--- `kit-preset` metadata, which `_vendor/quarto-kit/tokens.typ` reads, and the
--- corner motif of the preset with its shapes from the common `motifs`
--- module, as `mcanouil-motif`.

local kit = require('kit')
local loader = kit.loader
local presets = loader.common('presets')
local palette = loader.common('palette')
local fonts = loader.common('fonts')
local motifs = loader.common('motifs')
local escape = loader.common('escape')
local ctx = kit.ctx

local M = {}

--- @type string Preset used when `extensions.mcanouil.preset` is not set.
M.DEFAULT = 'gold'

--- @type string[] Font roles of every preset, as in `_brand.yml` typography.
M.FONT_ROLES = { 'base', 'headings', 'monospace' }

--- @type table<string, string> CSS custom property of each font role.
M.FONT_VARIABLES = { base = '--mc-font-base', headings = '--mc-font-headings', monospace = '--mc-font-mono' }

--- @type string Class of the Reveal.js slides that use the dark ground, as `_vendor/quarto-kit/deck.lua` sets it.
M.GROUND_CLASS = 'kit-ground'

--- @type string Scope of the deck tokens: `:root:root` wins over the `:root` rules of Reveal.js plugins and of later stylesheets.
M.ROOT_SCOPE = ':root:root'

--- @type string Scope of the dark tokens of a deck: the slides with the `dark` class and the slides on the ground.
--- The title, section and closing slides are on the ground, so every deck paints the dark scheme.
M.DARK_SLIDES = '.reveal .slides section.dark, .reveal .slides section.' .. M.GROUND_CLASS

--- @type string Backgrounds of the ground slides, which Reveal.js keeps outside the slides. They take the
--- dark ground colours only, so the ground under the text is the dark one, and the motif keeps its colour.
M.GROUND_BACKGROUND = '.reveal .slide-background.' .. M.GROUND_CLASS

--- @type string Scope of the dark tokens of an HTML page. The `--mc-*` names
--- are mapped on `:root`, so the dark tokens must apply to `:root` too, and
--- Quarto marks the dark scheme on `body`.
M.HTML_DARK = ':root:has(> body.quarto-dark)'

--- @type string Name of the HTML `<meta>` element that carries the preset name.
--- The SCSS scopes the rules of a preset with `:root:has(meta[name="mcanouil-preset"][content="<preset>"])`.
M.HTML_META = 'mcanouil-preset'

--- @type string Warning for a light request with a dark only preset.
M.DARK_ONLY_WARNING = 'the %s preset is dark only; brand-mode: light is ignored.'

--- @type string[] Schemes, in output order.
local SCHEMES = { 'light', 'dark' }

--- @type table<string, string> `_brand.yml` colour role of a token, when it is not the token name.
local BRAND_ROLE = { accent = 'primary', paper = 'background', ink = 'foreground' }

--- @type table<string, KitPreset> Preset files already read in this render, by name.
local read_cache = {}

--- Answer the preset name of a document, or the default.
--- Stops on a name that no common preset file has.
--- @param meta table Document metadata
--- @return string Preset name
function M.name(meta)
  local option = kit.options(meta).preset
  local name = option and pandoc.utils.stringify(option)
  if name == nil or name == '' then
    return M.DEFAULT
  end
  if read_cache[name] ~= nil then
    return name
  end
  local names = presets.names()
  for _, known in ipairs(names) do
    if name == known then
      return name
    end
  end
  ctx.stop(string.format(
    'unknown preset "%s" in extensions.mcanouil.preset; use one of %s.', name, table.concat(names, ', ')
  ))
end

--- Read a preset file.
--- @param name string Preset name
--- @return KitPreset Preset data: `light`, `dark`, `fonts`, `motif` and `scheme`
function M.read(name)
  if read_cache[name] == nil then
    read_cache[name] = presets.read(name, ctx)
  end
  return read_cache[name]
end

--- Answer whether a preset paints both schemes with its dark colours.
--- @param data KitPreset Preset data from `M.read`
--- @return boolean
function M.dark_only(data)
  return data.scheme == 'dark'
end

--- Answer the schemes that a preset has colours for: `dark` only for a dark
--- only preset, else `light` and `dark`.
--- @param data KitPreset Preset data from `M.read`
--- @return string[]
local function own_schemes(data)
  return M.dark_only(data) and { 'dark' } or SCHEMES
end

--- Answer the user colours of one scheme by token, from the brand colour
--- roles: `primary`, `background` and `foreground` for `accent`, `paper` and
--- `ink`, and the token name for the other tokens.
--- @param scheme string `light` or `dark`
--- @param user_colour fun(scheme: string, role: string): string|nil User colour of a brand role
--- @return table<string, string> Colours by token, for `palette.resolve`
function M.overrides(scheme, user_colour)
  local result = {}
  for _, token in ipairs(palette.TOKENS) do
    local value = user_colour(scheme, BRAND_ROLE[token] or token)
    if value ~= nil then
      result[token] = value
    end
  end
  return result
end

--- @type table<string, table> Tokens and lifted colours already resolved in this render, by preset name.
local resolved_cache = {}

--- Resolve the colour tokens of a preset in each scheme, with the user brand
--- colours as overrides. A dark only preset answers its dark tokens for both
--- schemes.
--- @param name string Preset name
--- @param data KitPreset Preset data from `M.read`
--- @return table<string, table<string, string>> tokens Hex colour of each token, by scheme
--- @return table<string, KitLift[]> lifted Lifted preset and user colours, by scheme
local function resolve_tokens(name, data)
  local cached = resolved_cache[name]
  if cached == nil then
    local tokens, lifted = {}, { light = {} }
    for _, scheme in ipairs(own_schemes(data)) do
      tokens[scheme], lifted[scheme] = palette.resolve(
        { preset = name }, scheme, M.overrides(scheme, quarto.brand.get_color_css), nil, ctx
      )
    end
    tokens.light = tokens.light or tokens.dark
    cached = { tokens = tokens, lifted = lifted }
    resolved_cache[name] = cached
  end
  return cached.tokens, cached.lifted
end

--- Answer the resolved colour tokens of a document, by scheme.
--- @param meta table Document metadata
--- @return table<string, table<string, string>> Hex colour of each token, by scheme
function M.tokens(meta)
  local name = M.name(meta)
  return (resolve_tokens(name, M.read(name)))
end

--- Merge the user brand font families over a preset, by scheme. Each entry
--- holds the `family` (a family or a CSS stack), the preset `generic` family,
--- and `user`, true when the brand sets the family.
--- @param data KitPreset Preset data from `M.read`
--- @return table<string, table<string, table>> Font of each role, by scheme
local function brand_fonts(data)
  local result = {}
  for _, scheme in ipairs(SCHEMES) do
    local source = M.dark_only(data) and 'dark' or scheme
    result[scheme] = {}
    for _, role in ipairs(M.FONT_ROLES) do
      local user = quarto.brand.get_typography(source, role)
      local family = user and user.family
      result[scheme][role] = {
        family = family or data.fonts[role],
        generic = data.fonts.generic[role],
        user = family ~= nil,
      }
    end
  end
  return result
end

--- Answer the scheme of a single-scheme output (Typst, Reveal.js), from
--- `brand-mode`. A dark only preset ignores a light request with a warning.
--- @param meta table Document metadata
--- @param data KitPreset Preset data from `M.read`
--- @return string Scheme, `light` or `dark`
local function render_mode(meta, data)
  local requested = meta['brand-mode'] and pandoc.utils.stringify(meta['brand-mode'])
  if M.dark_only(data) then
    if requested == 'light' then
      ctx.warn(string.format(M.DARK_ONLY_WARNING, data.name))
    end
    return 'dark'
  end
  return requested == 'dark' and 'dark' or 'light'
end

--- Build the declarations that map the `--mc-*` colour names to the
--- `--kit-*` tokens, on one line.
--- @return string Declarations
local function mapping()
  local parts = {}
  for _, token in ipairs(palette.TOKENS) do
    parts[#parts + 1] = '--mc-' .. token .. ': var(--kit-' .. token .. ');'
  end
  return table.concat(parts, ' ')
end

--- Build the font declarations of one scheme, on one line.
--- @param scheme_fonts table<string, table> Font of each role, from `brand_fonts`
--- @return string Declarations
local function font_declarations(scheme_fonts)
  local parts = {}
  for _, role in ipairs(M.FONT_ROLES) do
    local font = scheme_fonts[role]
    parts[#parts + 1] = M.FONT_VARIABLES[role] .. ': ' .. fonts.css_family(font.family, font.generic) .. ';'
  end
  return table.concat(parts, ' ')
end

--- Answer the preload entries of the preset fonts that the brand does not
--- replace: the base family in regular and bold, and the monospace family
--- when the page has code.
--- @param doc_fonts table<string, table<string, table>> Fonts by scheme, from `brand_fonts`
--- @param has_code boolean Whether the page has a code block
--- @return table[] `stylesheets` entries of `quarto.doc.add_html_dependency`
local function preloads(doc_fonts, has_code)
  local families = {}
  for _, scheme in ipairs(SCHEMES) do
    local set = doc_fonts[scheme]
    families[scheme] = {
      base = not set.base.user and set.base.family or nil,
      monospace = not set.monospace.user and set.monospace.family or nil,
    }
  end
  return fonts.preload(kit.dir .. '/fonts/', families, has_code, ctx)
end

--- Add the local font files, their `@font-face` rules and the preloads to
--- an HTML output.
--- @param stylesheets table[] Preload entries, written before `fonts.css`
local function add_fonts_dependency(stylesheets)
  local fonts_dir = kit.dir .. '/fonts'
  local resources = {}
  for _, file in ipairs(pandoc.system.list_directory(fonts_dir)) do
    if file:match('%.woff2$') then
      resources[#resources + 1] = { name = file, path = fonts_dir .. '/' .. file }
    end
  end
  table.sort(resources, function(a, b) return a.name < b.name end)
  stylesheets[#stylesheets + 1] = fonts_dir .. '/fonts.css'
  quarto.doc.add_html_dependency({
    name = 'mcanouil-fonts',
    version = '1.0.0',
    stylesheets = stylesheets,
    resources = resources,
  })
end

--- Add the `--kit-*` tokens as the `kit-tokens` dependency.
--- @param css string Token rules from `palette.css`
local function add_tokens(css)
  quarto.doc.add_html_dependency({
    name = 'kit-tokens',
    version = '1.0.0',
    head = '<style id="kit-tokens">\n' .. css .. '\n</style>',
  })
end

--- Report the lifted colours of the schemes that an output paints.
--- @param lifted table<string, KitLift[]> Lifted colours, by scheme
--- @param schemes string[] Painted schemes
local function report(lifted, schemes)
  for _, scheme in ipairs(schemes) do
    palette.report(lifted[scheme], ctx)
  end
end

--- Answer whether a document has a code block.
--- @param doc pandoc.Pandoc Document
--- @return boolean
local function has_code_block(doc)
  local found = false
  doc.blocks:walk({ CodeBlock = function() found = true end })
  return found
end

--- Fill the options of typst-render that the document leaves unset, so a
--- `{typst}` block follows the preset. typst-render reads its options once in
--- its own `Meta`, after this filter, and has no preset to read. Options that
--- the document sets, under `extensions.typst-render`, are never replaced.
--- @param meta table Document metadata
--- @param defaults table<string, any> Options to set when unset
--- @return table The `typst-render` options of the document
local function typst_render_defaults(meta, defaults)
  local extensions = meta.extensions or pandoc.MetaMap({})
  local config = extensions['typst-render'] or pandoc.MetaMap({})
  for key, value in pairs(defaults) do
    if config[key] == nil then
      config[key] = value
    end
  end
  extensions['typst-render'] = config
  meta.extensions = extensions
  return config
end

--- @type string Text size of a `{typst}` image in a deck, near the text size of a slide, as an image keeps its own size.
M.DECK_TEXT_SIZE = '28pt'

--- @type string Rules that show the dark image of a `{typst}` block on the dark and ground slides, and the light
--- image on the others. Quarto picks the image from the colour scheme of the page with `!important` rules, which
--- do not know the slides that are dark in a light deck.
M.TYPST_BLOCK_CSS = table.concat({
  '.reveal .slides section.dark .light-content, .reveal .slides section.' .. M.GROUND_CLASS .. ' .light-content { display: none !important; }',
  '.reveal .slides section.dark div.dark-content, .reveal .slides section.' .. M.GROUND_CLASS .. ' div.dark-content { display: block !important; }',
  '.reveal .slides section.dark span.dark-content, .reveal .slides section.' .. M.GROUND_CLASS .. ' span.dark-content { display: inline !important; }',
}, '\n')

--- Put Typst code in front of the `preamble` option of typst-render, so the
--- code of the author comes after it and can replace it.
--- @param config table The `typst-render` options of the document
--- @param code string Typst code
local function prepend_preamble(config, code)
  local preamble = pandoc.MetaList({ pandoc.MetaString(code) })
  local own = config.preamble
  if own ~= nil then
    if pandoc.utils.type(own) ~= 'List' then
      own = pandoc.MetaList({ own })
    end
    preamble:extend(own)
  end
  config.preamble = preamble
end

--- Answer the Typst code that gives each equation of a `{typst}` block an alt
--- text when the author sets none, so PDF/UA-1 compiles with a raw equation.
--- A show rule cannot do it, because the PDF check reads the original
--- element, so the `set` rule sits in the scope of the block, and an `alt`
--- that the author passes to `math.equation` wins over it.
--- @return string Typst code, with the equation label of the document language
local function equation_alt()
  return '#set math.equation(alt: ' .. escape.typst_string(ctx.label('mcanouil-equation')) .. ')'
end

--- Answer the Typst code that sets the text and code fonts of the preset in an
--- image of a `{typst}` block, so the image matches the page.
--- @param data KitPreset Preset data from `M.read`
--- @param doc_fonts table<string, table> Font of each role, from `brand_fonts`
--- @param size string|nil Text size, when the page text is not the Typst default
--- @return string Typst code
local function image_fonts(data, doc_fonts, size)
  local function list(role)
    local names = {}
    for _, name in ipairs(fonts.typst_list(doc_fonts[role].family, data.fonts[role], role)) do
      names[#names + 1] = escape.typst_string(name)
    end
    return '(' .. table.concat(names, ', ') .. ')'
  end
  return '#set text(font: ' .. list('base') .. (size and ', size: ' .. size or '') .. ')\n#show raw: set text(font: ' .. list('monospace') .. ')'
end

--- Set the options of typst-render for the image of a `{typst}` block in an
--- HTML page or a deck: the preset ink, the fonts of the preset and the font
--- files that the extension ships.
--- @param meta table Document metadata
--- @param data KitPreset Preset data from `M.read`
--- @param doc_fonts table<string, table> Font of each role, from `brand_fonts`
--- @param foreground table|string Ink colour, or a table with `light` and `dark`
--- @param size string|nil Text size of the image
local function typst_render_image(meta, data, doc_fonts, foreground, size)
  -- typst-render reads a path that starts with `/` from the project root, and passes any other path to Typst
  -- as it is; Typst runs in the working directory, so the font folder is given relative to it.
  local font_path = pandoc.path.make_relative(kit.dir .. '/fonts', pandoc.system.get_working_directory(), true)
  local config = typst_render_defaults(meta, { foreground = foreground, ['font-path'] = font_path })
  prepend_preamble(config, image_fonts(data, doc_fonts, size))
end

--- Deliver the tokens: CSS custom properties for HTML and Reveal.js,
--- metadata for Typst.
--- @param doc pandoc.Pandoc Document
--- @return pandoc.Pandoc Document
local function deliver(doc)
  local meta = doc.meta
  local name = M.name(meta)
  local data = M.read(name)
  local tokens, lifted = resolve_tokens(name, data)
  local doc_fonts = brand_fonts(data)
  local all_schemes = own_schemes(data)
  if quarto.doc.is_format('revealjs') then
    local mode = render_mode(meta, data)
    report(lifted, mode == 'dark' and { 'dark' } or all_schemes)
    add_fonts_dependency({})
    add_tokens(palette.css(tokens[mode], tokens.dark, { light = M.ROOT_SCOPE, dark = M.DARK_SLIDES }) .. '\n'
      .. palette.css({ ['ground-1'] = tokens.dark['ground-1'], ['ground-2'] = tokens.dark['ground-2'] }, nil,
        { light = M.GROUND_BACKGROUND }))
    quarto.doc.include_text('in-header', table.concat({
      '<style id="mcanouil-tokens">',
      M.ROOT_SCOPE .. ', ' .. M.DARK_SLIDES .. ' { ' .. mapping() .. ' }',
      M.ROOT_SCOPE .. ' { ' .. font_declarations(doc_fonts[mode]) .. ' }',
      M.DARK_SLIDES .. ' { ' .. font_declarations(doc_fonts.dark) .. ' }',
      M.TYPST_BLOCK_CSS,
      '</style>',
    }, '\n'))
    typst_render_image(meta, data, doc_fonts[mode], pandoc.MetaMap({ light = tokens[mode].ink, dark = tokens.dark.ink }), M.DECK_TEXT_SIZE)
  elseif quarto.doc.is_format('html') then
    render_mode(meta, data)
    report(lifted, all_schemes)
    add_fonts_dependency(preloads(doc_fonts, has_code_block(doc)))
    add_tokens(palette.css(tokens.light, tokens.dark, { dark = M.HTML_DARK }))
    meta['mcanouil-motif'] = data.motif
    quarto.doc.include_text('in-header', table.concat({
      '<meta name="' .. M.HTML_META .. '" content="' .. name .. '">',
      '<style id="mcanouil-tokens">',
      ':root { ' .. mapping() .. ' ' .. font_declarations(doc_fonts.light) .. ' }',
      M.HTML_DARK .. ' { ' .. font_declarations(doc_fonts.dark) .. ' }',
      '@media print { body { ' .. mapping() .. ' } }',
      '</style>',
    }, '\n'))
    typst_render_image(meta, data, doc_fonts.light, pandoc.MetaMap({ light = tokens.light.ink, dark = tokens.dark.ink }))
  elseif quarto.doc.is_format('typst') then
    local mode = render_mode(meta, data)
    report(lifted, { mode })
    local typst_tokens = {}
    for token, value in pairs(tokens[mode]) do
      typst_tokens[token] = value:sub(2)
    end
    meta['kit-tokens'] = typst_tokens
    meta['kit-scheme'] = mode
    meta['kit-preset'] = name
    local typst_fonts = {}
    for role, font in pairs(doc_fonts[mode]) do
      typst_fonts[role] = fonts.typst_list(font.family, data.fonts[role], role)
    end
    meta['mcanouil-fonts'] = typst_fonts
    prepend_preamble(typst_render_defaults(meta, { output = 'asis' }), equation_alt())
    meta['mcanouil-motif'] = pandoc.RawInline('typst', '(name: ' .. escape.typst_string(data.motif)
      .. ', shapes: ' .. motifs.typst(data.motif, ctx) .. ')')
  end
  doc.meta = meta
  return doc
end

--- @type table Filter step of the entry filter.
M.filter = { Pandoc = ctx.guard(deliver) }

return M
