--- @module "lightbox"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Keep the link of a linked image when the lightbox is automatic.
--- @description With `lightbox: auto`, Quarto puts a lightbox on a linked
--- image in a figure with a caption or a cross-reference, and the image loses
--- its own link. This filter adds the class `nolightbox` to each image inside
--- a link, so Quarto leaves the image alone. An image with the class
--- `lightbox` still opens in the lightbox.
--- Upstream: https://github.com/quarto-dev/quarto-cli/issues/15393
--- Remove when: the minimum Quarto version includes the fix.

return {
  {
    Link = function(link)
      return link:walk({
        Image = function(image)
          image.classes:insert('nolightbox')
          return image
        end,
      })
    end,
  },
}
