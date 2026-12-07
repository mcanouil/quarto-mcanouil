local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, contains = helpers.equal, helpers.contains

document.stub()
local authors = loader.common('authors')

local cases = {}

--- Answer a metadata table with authors.
--- @param list table[]
--- @return table
local function meta(list)
  return { ['by-author'] = list }
end

cases['authors-collect-fields'] = function()
  local ctx, warnings = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({
      name = 'Ana Author',
      orcid = '0000-0002-1825-0097',
      email = 'ana@example.org',
      degrees = { 'PhD', 'MD' },
      attributes = { corresponding = true, ['equal-contributor'] = 'true' },
      affiliations = { { id = 'a1', name = 'Lab', city = 'Lille' }, { id = 'a2', name = 'Uni' } },
      roles = { { ['vocab-term'] = 'formal analysis', ['degree-of-contribution'] = 'Lead' } },
    }),
    document.author({ name = 'Bo Builder', affiliations = { { id = 'a2', name = 'Uni' } } }),
    document.author({ email = 'nameless@example.org' }),
  }), ctx)
  equal(#list, 2, 'authors without a name are left out')
  equal(list[1].degrees, 'PhD, MD', 'degrees joined')
  equal(list[1].marks.corresponding, true, 'corresponding mark')
  equal(list[1].marks.equal, true, 'equal mark from a string')
  equal(list[1].marks.deceased, false, 'deceased mark')
  equal(list[1].roles[1].degree, 'lead', 'degree in lower case')
  equal(list[2].affiliations[1].number, 2, 'shared affiliation keeps its number')
  equal(#warnings, 0, 'no warning')
end

cases['authors-photo-without-alt-warns-once'] = function()
  local ctx, warnings = helpers.ctx(document.LABELS)
  local photo = document.file('photo.png')
  local list = authors.collect(meta({
    document.author({ name = 'Ana', metadata = { photo = photo } }),
    document.author({ name = 'Bo', metadata = { photo = photo, ['photo-alt'] = 'Bo smiling' } }),
  }), ctx)
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], 'the photo of the author Ana has no alt text', 'warning names the author')
  equal(list[1].photo, 'data:image/png;base64,UE5H', 'photo is a data URI')
  equal(list[2].photo_alt, 'Bo smiling', 'photo alt')
end

cases['authors-photo-missing-file-warns'] = function()
  local ctx, warnings = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({ document.author({ name = 'Ana', metadata = { photo = '/nowhere/photo.png' } }) }), ctx)
  equal(list[1].photo, nil, 'no photo')
  contains(warnings[1], 'cannot open the photo of the author Ana', 'warning')
end

cases['authors-typst-literal'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({ name = 'Ana "A"', orcid = '0000-0002-1825-0097', attributes = { deceased = true } }),
  }), ctx)
  local code = authors.typst(list, ctx)
  contains(code, '"name": "Ana \\"A\\""', 'escaped name')
  contains(code, '"deceased": "Deceased"', 'mark as its label')
  contains(code, '"corresponding": none', 'absent mark')
  contains(code, '"photo": none', 'no photo')
  equal(code:sub(-2), ',)', 'one author array keeps the comma')
end

cases['authors-typst-photo-bytes'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({ name = 'Ana', metadata = { photo = document.file('a.png', 'AB'), ['photo-alt'] = 'Ana' } }),
  }), ctx)
  contains(authors.typst(list, ctx), '"data": bytes((65,66,))', 'bytes')
end

cases['authors-html-grouped-and-line'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({
      name = 'Ana', orcid = '0000-0002-1825-0097', email = 'ana@example.org',
      attributes = { corresponding = true }, affiliations = { { name = 'Lab' } },
    }),
  }), ctx)
  local grouped = authors.html(list, nil, ctx)
  contains(grouped, 'role="list"', 'grouped list')
  contains(grouped, 'aria-label="ORCID profile for Ana"', 'ORCID name')
  contains(grouped, 'mailto:ana@example.org', 'legend email')
  local line = authors.html(list, { grouped = false, marks = false }, ctx)
  contains(line, '<sup class="kit-author-affiliations">1</sup>', 'affiliation number')
  equal(line:find('kit-author-legends', 1, true), nil, 'no legend without marks')
  equal(authors.html({}, nil, ctx), '', 'empty list')
end

cases['authors-affiliation-address'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({
      name = 'Ana',
      affiliations = { {
        name = 'Lab', department = 'Genomics', address = '1 Rue Test', city = 'Lille',
        region = 'Hauts-de-France', ['postal-code'] = '59000', country = 'France',
      } },
    }),
  }), ctx)
  local affiliation = list[1].affiliations[1]
  equal(affiliation.postal_code, '59000', 'postal code read from postal-code')
  equal(authors.affiliation_line(affiliation), 'Lab, Genomics, Lille, France', 'default line has no postal address')
  equal(authors.affiliation_line(affiliation, authors.ADDRESS_FIELDS),
    'Lab, Genomics, 1 Rue Test, Lille, Hauts-de-France, 59000, France', 'address line in postal order')
  local line = authors.html(list, { grouped = false, marks = false }, ctx)
  contains(line, '<li><sup>1</sup> Lab, Genomics, Lille, France</li>', 'HTML line without the address by default')
  local full = authors.html(list, { grouped = false, marks = false, address = true }, ctx)
  contains(full, '<li><sup>1</sup> Lab, Genomics, 1 Rue Test, Lille, Hauts-de-France, 59000, France</li>', 'HTML line with the address')
end

cases['authors-credit-table'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({ name = 'Ana', roles = { { role = 'conceptualization', ['degree-of-contribution'] = 'lead' } } }),
    document.author({ name = 'Bo', roles = { { role = 'conceptualization' }, { role = 'software' } } }),
  }), ctx)
  local table_block = authors.credit_table(list, ctx)
  equal(#table_block.bodies[1].body, 2, 'two roles')
  equal(pandoc.utils.stringify(table_block.bodies[1].body[1].cells[1].contents), 'Conceptualization', 'capital')
  equal(pandoc.utils.stringify(table_block.bodies[1].body[1].cells[2].contents), 'Lead', 'lead')
  equal(pandoc.utils.stringify(table_block.bodies[1].body[1].cells[3].contents), 'Contributed', 'no degree')
  equal(authors.credit_table({ { name = 'X', roles = {} } }, ctx), nil, 'no roles')
end

cases['authors-credit-matrix-compact'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local list = authors.collect(meta({
    document.author({ name = 'Ana Author', roles = { { role = 'software', ['degree-of-contribution'] = 'lead' } } }),
    document.author({ name = 'Bo', roles = { { role = 'software' } } }),
  }), ctx)
  local matrix = authors.credit_matrix(list, ctx, true)
  equal(table.concat(matrix.head, ','), 'Role,AA,B', 'initials')
  equal(table.concat(matrix.rows[1], ','), 'Software,L,\u{2022}', 'marks')
  equal(matrix.legend, 'L Lead \u{B7} \u{2022} Contributed', 'legend of the marks used')
  equal(authors.credit_matrix(list, ctx, false).legend, nil, 'no legend when full')
end

return cases
