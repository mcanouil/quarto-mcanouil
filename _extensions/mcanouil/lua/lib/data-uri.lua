--- @module "data-uri"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Images as data URIs
--- @description Answers an image file as a data URI, so that an HTML page or a
--- deck carries the image and no path can break.

local fail = require('lib.fail')

local M = {}

--- @type table<string, string> MIME type of each image file extension.
M.MIME_TYPES = {
  svg = 'image/svg+xml', png = 'image/png', jpg = 'image/jpeg', jpeg = 'image/jpeg', gif = 'image/gif', webp = 'image/webp',
}

--- Answer an image file as a data URI.
--- @param path string Image file
--- @param what string What the image is, for the messages, for example `logo`
--- @return string Data URI
function M.encode(path, what)
  local extension = (path:match('%.([^./\\]+)$') or ''):lower()
  local mime = M.MIME_TYPES[extension]
  if mime == nil then
    fail.raise(string.format('mcanouil: the %s "%s" must be an svg, png, jpg, gif or webp file.', what, path))
  end
  local file = io.open(path, 'rb')
  if not file then
    fail.raise(string.format('mcanouil: cannot open the %s %s.', what, path))
  end
  local content = file:read('a')
  file:close()
  return 'data:' .. mime .. ';base64,' .. quarto.base64.encode(content)
end

return M
