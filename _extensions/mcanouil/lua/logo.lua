--- @module "logo"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Logo of the document, in every format
--- @description Resolves the logo of the document: the front matter `logo`,
--- else the logo of the user brand, else the logo of the preset, with a light
--- and a dark image. `logo: false` turns the logo off. Warns when a user logo
--- has no alt text, and delivers the logo to Typst as the `mcanouil-logo`
--- metadata. HTML and Reveal.js draw it with `images_html`.

local fail = require('lib.fail')
local labels = require('lib.labels')
local data_uri = require('lib.data-uri')
local preset = require('preset')

--- @type string Directory of the extension, the parent of `lua/`.
local EXTENSION_DIR = debug.getinfo(1, 'S').source:match('^@(.*)[/\\]lua[/\\][^/\\]+$')

local str = dofile(EXTENSION_DIR .. '/_vendor/quarto-lua-modules/string.lua')

local M = {}

--- @type string[] Logo sizes of a brand, in order of preference.
M.SIZES = { 'medium', 'large', 'small' }

--- @type table<string, string> Typst image format of each file extension.
local FORMATS = { svg = 'svg', png = 'png', jpg = 'jpg', jpeg = 'jpg', gif = 'gif', webp = 'webp' }

--- Answer the Typst image format of a file.
--- @param path string Logo file
--- @return string Format: `svg`, `png`, `jpg`, `gif` or `webp`
function M.format_of(path)
  local format = FORMATS[(path:match('%.([^./\\]+)$') or ''):lower()]
  if format == nil then
    fail.raise(string.format('mcanouil: the logo "%s" must be an svg, png, jpg, gif or webp file.', path))
  end
  return format
end

--- Format the bytes of a string as a Typst array of integers.
--- @param content string Bytes
--- @return string Typst array
function M.bytes_literal(content)
  return '(' .. table.concat({ content:byte(1, -1) }, ', ') .. ',)'
end

--- Answer the place of a logo file.
--- @param path string Path as the brand gives it: absolute, or relative to the project
--- @param project string|nil Project directory
--- @return string Path to open
function M.locate(path, project)
  if path:sub(1, 1) == '/' or project == nil then
    return path
  end
  return project .. '/' .. path
end

--- Read a file.
--- @param path string File
--- @return string Content
local function read_file(path)
  local file = io.open(path, 'rb')
  if not file then
    fail.raise('mcanouil: cannot open the logo file ' .. path .. '.')
  end
  local content = file:read('a')
  file:close()
  return content
end

--- Answer the file name of a path.
--- @param path string Path
--- @return string File name
local function basename(path)
  return path:match('([^/\\]+)$') or path
end

--- @alias LogoEntry { file: string, name: string, alt: string, user: boolean }

--- Answer the logo of the user brand for a scheme.
--- @param mode string `light` or `dark`
--- @return table|nil `path` and `alt` of the first size the brand sets
local function brand_logo(mode)
  for _, size in ipairs(M.SIZES) do
    local found = quarto.brand.get_logo(mode, size)
    if found ~= nil and found.path ~= nil then
      return found
    end
  end
  return nil
end

--- Answer a logo entry.
--- @param file string Path to open
--- @param alt any Alt text, or nil
--- @param user boolean True for a front matter or brand logo
--- @return LogoEntry
local function entry(file, alt, user)
  return { file = file, name = basename(file), alt = alt and pandoc.utils.stringify(alt) or '', user = user }
end

--- Answer a light and a dark entry, each side filling a missing other side.
--- @param light LogoEntry|nil
--- @param dark LogoEntry|nil
--- @return { light: LogoEntry, dark: LogoEntry }|nil
local function pair(light, dark)
  light = light or dark
  if light == nil then
    return nil
  end
  return { light = light, dark = dark or light }
end

--- Answer the place of a front matter logo file. A path that starts with `/`
--- is relative to the project, as in Quarto, when the project has that file;
--- any other path is relative to the input file.
--- @param path string Path as the front matter gives it
--- @return string Path to open
local function locate_front_matter(path)
  local project = quarto.project and quarto.project.directory
  if path:sub(1, 1) == '/' then
    local in_project = project and project .. path
    local file = in_project and io.open(in_project, 'rb')
    if file then
      file:close()
      return in_project
    end
    return path
  end
  if quarto.doc.input_file == nil then
    return path
  end
  return pandoc.path.join({ pandoc.path.directory(quarto.doc.input_file), path })
end

--- Answer one image of a front matter logo: a path, or a map with `path` and
--- `alt`.
--- @param value any Image value
--- @param alt any Alt text of the whole logo, or nil
--- @return LogoEntry|nil
local function front_matter_image(value, alt)
  if value == nil then
    return nil
  end
  if type(value) == 'table' and value.path ~= nil then
    return entry(locate_front_matter(pandoc.utils.stringify(value.path)), value.alt or alt, true)
  end
  return entry(locate_front_matter(pandoc.utils.stringify(value)), alt, true)
end

--- Answer the front matter logo in Quarto's `logo` shape: an image, or a map
--- with `light`, `dark` and `alt`.
--- @param value any Value of the `logo` key
--- @return { light: LogoEntry, dark: LogoEntry }|nil
local function front_matter_logo(value)
  if type(value) == 'table' and (value.light ~= nil or value.dark ~= nil) then
    return pair(front_matter_image(value.light, value.alt), front_matter_image(value.dark, value.alt))
  end
  return pair(front_matter_image(value, nil), nil)
end

--- Answer the `logo` of the front matter as the author wrote it. Quarto fills
--- the `logo` of the filter metadata from the brand, with paths from the
--- project root, so the filter metadata cannot tell an author logo from a
--- brand logo. The project metadata of the render keeps the YAML as written.
--- @param meta table Document metadata, used when the render has no project metadata
--- @return any Value of the `logo` key, or nil
local function written_logo(meta)
  if os.getenv('QUARTO_EXECUTE_INFO') == nil then
    return meta.logo
  end
  local written = dofile(EXTENSION_DIR .. '/_vendor/quarto-lua-modules/metadata.lua').get_project_metadata()
  if written ~= nil then
    return written.logo
  end
  return meta.logo
end

--- Resolve the logo of a document: the front matter `logo`, else the logo of
--- the user brand, else the logo of the preset.
--- @param meta table Document metadata
--- @return { light: LogoEntry, dark: LogoEntry }|nil Nil for `logo: false`
function M.resolve(meta)
  local written = written_logo(meta)
  if written == false then
    return nil
  end
  if written ~= nil then
    return front_matter_logo(written)
  end
  local project = quarto.project and quarto.project.directory
  local function from_brand(mode)
    local found = brand_logo(mode)
    return found and entry(M.locate(pandoc.utils.stringify(found.path), project), found.alt, true)
  end
  local brand = pair(from_brand('light'), from_brand('dark'))
  if brand ~= nil then
    return brand
  end
  local logo = preset.read(preset.resolve(meta).name).logo
  return {
    light = entry(EXTENSION_DIR .. '/' .. logo.light, logo.alt, false),
    dark = entry(EXTENSION_DIR .. '/' .. logo.dark, logo.alt, false),
  }
end

--- Answer the light and the dark image of a logo as HTML, each a data URI.
--- @param resolved { light: LogoEntry, dark: LogoEntry } Logo from `M.resolve`
--- @param light_class string Class of the light image
--- @param dark_class string Class of the dark image
--- @return string HTML
function M.images_html(resolved, light_class, dark_class)
  local function image(side, class)
    return string.format(
      '<img class="%s" src="%s" alt="%s">',
      class, data_uri.encode(side.file, 'logo'), str.escape_attribute(side.alt)
    )
  end
  return image(resolved.light, light_class) .. image(resolved.dark, dark_class)
end

--- Warn once when a user logo has no alt text.
--- @param resolved { light: LogoEntry, dark: LogoEntry } Logo from `M.resolve`
function M.warn_missing_alt(resolved)
  local side = resolved.light
  if side.user and side.alt == '' then
    quarto.log.warning(string.format(
      'mcanouil: the logo "%s" has no alt text. Add alt to the logo in _brand.yml or in the front matter.', side.name
    ))
  end
end

--- Deliver the logo to Typst as the `mcanouil-logo` metadata.
--- @param meta table Document metadata
--- @return table Metadata
local function deliver(meta)
  if not quarto.doc.is_format('typst') then
    return meta
  end
  local resolved = M.resolve(meta)
  if resolved == nil then
    return meta
  end
  M.warn_missing_alt(resolved)
  local logo = resolved[pandoc.utils.stringify(meta['mcanouil-mode'])]
  local function raw(code)
    return pandoc.MetaInlines({ pandoc.RawInline('typst', code) })
  end
  meta['mcanouil-logo'] = {
    bytes = raw(M.bytes_literal(read_file(logo.file))),
    format = raw(labels.typst_string(M.format_of(logo.file))),
    alt = raw(labels.typst_string(logo.alt)),
  }
  return meta
end

--- @type table Filter step of the entry filter.
M.filter = { Meta = fail.guard(deliver) }

return M
