# Changelog

## Unreleased

Version 1.0.0 is a rewrite of the extension.
Nothing from 0.x carries over, so a 0.x document needs new front matter.

### Breaking Changes

- refactor: Rewrite the extension from scratch. The options, shortcodes, components, styles and document types of 0.x are gone, and there's no migration path. (#141)
- build: Require Quarto 1.12.4 or later, which is a pre-release until Quarto 1.12 is out. (#229)

### New Features

- feat: Embed the document tools, such as code-window, gitlink, veil and prism, pinned at their releases and run in a fixed order. Don't list them again in your own `filters:`. (#142)
- feat: Add the `gold`, `mono`, `quarto` and `terminal` presets, picked with `extensions: mcanouil: preset:` for all three formats. A `_brand.yml` file overrides any colour, font or logo of the preset. (#143)
- feat: Hold every text colour at 4.5:1 on its surfaces at render time. A brand colour below that ratio is lifted and logged with the token, the surface, both colours and the ratio, and the render goes on. (#143)
- feat: Add English, French, German and Spanish labels, which a language file of your own can override. (#143)
- feat: Tag every PDF for PDF/UA-1 by default, and give Typst pages a header and a footer with three slots each. (#145)
- feat: Add the Typst title block, with degrees, affiliations, ORCID badges and marks for corresponding and equal authors. (#147)
- feat: Add the `report` type in a compact and a full layout, the `article` type with margin notes and a CRediT table, and styled block quotes. A Quarto book renders as a full report. (#148)
- feat: Add `mcanouil-html`, with light and dark schemes, and contents, sidebar, callouts and tabsets styled for each preset. (#149)
- feat: Add `mcanouil-revealjs`, with title, section, dark and closing slides, speaker photos and a footer with three slots. (#150)
- feat: Add the `memo` type, with the `note`, `minutes`, `agenda` and `brief` kinds and a banner of fields for each. (#151)
- feat: Add the `letter` and `invoice` types, laid out to NF Z 11-001 or DIN 5008 with an address window and fold marks. Letters have German labels too. (#152)
- feat: Show the memo banner in `mcanouil-html` too. (#153)
- feat: Add the `workshop` type, which renders one session to an HTML page, a PDF handout and a deck, with exercises and solutions. (#154)
- feat: Let a Typst cross-reference to a heading without a number read as its title, such as "Section Introduction". (#155)
- feat: Embed quarto-typst-extras for lists of figures and tables, watermarks, maths alt text, and appendix and supplementary numbering. Supplementary sections are numbered S1, with floats such as Figure S1. (#157)
- feat: Style the code windows of HTML pages, decks and Typst PDFs to match each preset. (#158)
- feat: The embedded filters of a tool do not run when your project has its own copy of it under `_extensions/` and names it in `filters:`, so only your copy runs. (#161)
- feat: Style callouts, code blocks, keys, highlights, details, theorems and proofs, task lists, definition lists, tables and footnotes in every preset, the same way in HTML, Reveal.js and Typst. The `quarto` and `terminal` presets now draw callouts and code blocks as quarto-atelier does. (#165)
- feat: Show the logo above the title in Typst reports, articles and workshop handouts, in the title block of an HTML page, and on the title slide of a deck. It comes from `logo`, then `_brand.yml`, then the preset, and `logo: false` turns it off. A deck shows it on the title slide only, not on every slide as Quarto does.
- feat: Add the `rights` and `logo` footer fields, and let a slot hold a list of fields. Reports and articles now show the author, the rights and the logo, with the page number on a line below, and decks show the title, the speaker, the rights and the logo before the slide number.
- feat: Add an `enabled` option to each embedded tool, so `enabled: false` turns one off for a page. The deck plugins codefrag and tabset now read their options from `revealjs-codefrag` and `revealjs-tabset`, and an old `extensions.codefrag` block gets a warning.
- feat: Warn for each 0.x option that a document still sets, and name the 1.0.0 option to use when there is one, such as `extensions.mcanouil.type` for `document-type`.
- feat: Preload the regular and bold faces of the preset fonts on HTML pages, and the monospace faces on a page with code, so the text does not move when the fonts arrive.
- feat: Show the funding and the CRediT roles in the end matter of a standalone HTML page and of a deck, after the references. Website and book pages do not show them.
- feat: Add `text` and `file` to the deck `closing` option, for Markdown content on the closing slide.
- feat: Name the footnote back-links of HTML pages, such as "Back to note 1 in the text", give them a 24 px target, and let the keyboard open collapsed callouts. The names come from the `kit-footnote-back` language key, and the task box alternative texts of a PDF from `kit-task-done` and `kit-task-open`.
- feat: Widen the HTML focus ring to 3 px, in the system highlight colour in forced colours mode.
- feat: Show the `closing` title, text or file, and links at the top of the closing page of a full Typst report, above the contact, the licence and the colophon.
- feat: Draw the corner motifs of HTML pages with the `kit-motif` class and a `data-motif` attribute that names the motif, and the motif of a deck slide on its background, out of the accessibility tree.
- style: Draw the leaders of the Typst contents as spaced dots, show the labels of the closing page as uppercase kickers, and keep the ORCID id of the title block in the text colour.
- feat: Show the contents of an HTML page as a card, with the reading time and a button that copies the link of the page.
- feat: Draw the code annotation markers of an HTML page on the accent colour, show the copy button of each code block in the accent colour, and highlight the lines that `code-line-numbers` or `code-window-lines` select.
- feat: Show the `doi` of a page in the title block of an HTML page.
- feat: Link each affiliation that has a `url` on the title slide of a deck.
- feat: Put the menu button, the footer text, the logo and the slide number of a deck on one centre line.
- feat: Number each workshop solution with its exercise, such as "Solution 2.1", and each solution of an exercise with several, such as "Solution 2.1.1". A solution after an exercise takes the number of that exercise.
- feat: Show the `duration` of a workshop block beside its label, written as `15 min`, `1 h` or `1 h 30 min`, and warn when it is not a duration. The `title` attribute of an exercise adds to its label.
- feat: Draw the prompts of a `.terminal` code block as decoration in every format, so a copy of the code leaves them out.
- style: Give the Typst workshop blocks a square mark before each label, a box before each objective, a frame round every block, and a dashed box round an inline solution, as in HTML.
- feat: Embed quarto-revealjs-a11y in decks, for a skip link, focus indicators, text controls and screen reader announcements. Set `revealjs-a11y: enabled: false` to turn it off.
- feat: Show the funding, the CRediT table and the citation after the references of a Typst report, article, memo and workshop handout, in the same order as in HTML and decks.
- feat: Show the `closing` option as a closing section at the end of a Typst compact report, article, memo and workshop handout.
- feat: Draw the terminal prompt and cursor round the title of a Typst document and of a report cover in the `terminal` preset.
- feat: Add the `photos` option, which shows the author photos in the HTML and Typst title blocks. It is off by default.
- feat: Read the Quarto `papersize` and `margin` options in a Typst report, article, memo and workshop handout. Letters and invoices keep A4 and the margins of their standard.
- feat: Open the images of an HTML page in a lightbox by default. An image inside a link keeps its link, and `lightbox: false` turns the lightbox off for a page or the whole site.
- feat: A wide table in a deck shrinks its text to fit the slide, and the logo and footer text follow a dark background that you set yourself.
- feat: A wide table or a long line of code shows its scroll bar at all times in HTML.
- feat: In workshop mode, exercises are numbered with the session, such as 2.1, when the page sets one.

### Bug Fixes

- fix: Warn when your copy of veil, codefrag or tabset is in only one of `filters:` and `revealjs-plugins:`, or your copy of iconify is not in `filters:`. (#163)
- fix: Keep the corner motif of title, section and closing slides in the corner of the window, whatever the window's aspect ratio. (#164)
- fix: Render task lists and maths in Typst PDFs without stopping the PDF/UA-1 build. Each checkbox reads as done or not done, and each equation gets its TeX source as alternative text. (#165)
- fix: Frame the Typst code windows of the `gold` and `mono` presets as in HTML and Reveal.js: a gilded top edge on a thin line frame for `gold`, and a thick top rule with no side edges for `mono`. (#167)
- fix: Centre the callout label on its icon. The label text sat above the icon in the `quarto` and `terminal` presets in all three formats, and in every preset in Typst. (#171)
- fix: Keep the slide number of a deck in the footer row when the brand has a logo. Quarto moved it to the top right.
- fix: Check the tabset attributes and options of a deck against the tabset schema. A wrong value, such as a `tab-active` that is not a number, now gives a warning during the render. (#179)
- fix: Render a Typst PDF with a link in a header or footer slot. The link shows as text, where it used to stop the PDF/UA-1 build.
- fix: Keep the author's own deck `footer` text, in the centre slot, instead of losing the slot layout.
- build: Update the vendored Lua modules to quarto-lua-modules 2.15.1. (#175)
- fix: Show the footer and the slide number of each slide on its own page in a PDF export of a deck. The title and closing pages show neither.
- fix: Follow the state of the current slide in the scroll view of a deck. The menu button and the dark colours of the deck chrome used to keep the state of the slide shown before scroll view.
- fix: Keep the background and the `state` that the author sets on a deck slide. A dark or section slide used to replace them.
- fix: Make a level-1 heading a content slide, not a section slide, in a deck with `slide-level: 1`.
- fix: Keep the deck colours when a Reveal.js plugin sets the same custom properties on `:root`.
- fix: Keep the padding of every slide in a PDF export of a deck, so text no longer starts at the page edge.
- build: Update the embedded typst-extras to 0.4.0, which keeps the `fig-alt` text of a Typst image that Quarto drops, and the vendored Lua modules to 2.23.0.
- fix: Check the `extensions.mcanouil` options against the schema during the render. An unknown option gives a warning, and a value that the schema rejects, such as a wrong type or an unknown choice, gives a warning too. Both name the option.
- fix: Link the ORCID badge of the Typst title block to the profile of the author.
- build: Vendor only the Lua modules that a filter loads.
- fix: Put the floating colour scheme toggle of an HTML page first in the focus order, where it used to come last.
- fix: Keep a hidden code block of an HTML page hidden, with no copy button, and drop the empty tab stop of the lightbox link of the other scheme's image.
- fix: Show the colour scheme toggle icon of the sidebar in forced colours mode.
- fix: Give every task of a Typst task list its box, also in a list that mixes tasks and plain items. Such a list keeps its bullets.
- fix: Build a full Typst report that has a level-1 heading inside a callout, a div or the closing text. Such a heading no longer starts a chapter, takes a chapter number or gets a contents entry.
- fix: Name the chapter at the top of the page in the running header of a Typst PDF. Nested and unlisted headings no longer count, and an article with its own top margin gets the right chapter.
- fix: Pass the type and the appearance of each callout to Typst, so a `callout` function of your own can style it.
- fix: Use the Quarto translation of the abstract and keywords labels in a Typst PDF when the extension has none for the language, such as "Sommario" in Italian.
- fix: Show the language of a code window in its title bar, and no longer show `default` as the name of a window whose code has no language.
- fix: Give an HTML page with `title-block-style: none` the plain title block of Pandoc, as Quarto does.
- fix: Print a dark HTML page, or a page of the `terminal` preset, in dark ink on white paper.
- fix: Break long links and words on a phone, so the HTML page is no wider than the screen, and paint Mermaid subgraphs from the page surface.
- fix: Show the code annotations of a deck when you select a marker, as codefrag gives them no tooltip.
- fix: Show the dark scheme logo in the footer of a `brand-mode: dark` deck, where the light scheme logo was hard to see.
- fix: Hide the section number of a deck section slide from screen readers, which read the section title.
- fix: Let the keyboard reach the chalkboard buttons of a deck, announced as buttons.
- fix: Give the contents card of an HTML page its reading time and copy link before the page shows, so the card no longer grows as the page loads.
- fix: Line the page footer slots up with the body column of an HTML page.
- fix: Paint the ground of the title, section and closing slides of a deck with the dark ground colours of a `_brand.yml` that sets a ground for each scheme.
- fix: Draw a Typst cell with a caption as a figure, with no code window around it.
- fix: Keep the skip link of a deck inside a narrow window, with revealjs-a11y 0.4.2. At 320 px it ran past the right edge.
- fix: Let the keyboard reach the back-to-top button of a book or website page, which shows while it has focus.
- fix: Give each table of an HTML page a scroll box of its own, so a wide table no longer makes the page scroll sideways. While the box scrolls, the keyboard can reach and scroll it, and it takes the name of the table caption, or "Scrollable table" when the table has none.
- fix: Leave the `role="listitem"` that you write in an HTML page as it is. Only the bibliography entries that Quarto moves to the margin or to the "cite as" block lose it.
- fix: Keep one title block in a website page with `title-block-style: none`, and let a page rule on `header#title-block-header` hide the title block of a page with no banner.
- fix: Make each navbar menu of a website a button that Space opens.
- fix: Open the search overlay of a website as a modal dialog, named with the `search-label` of the document language. The page behind it is out of reach, a status region repeats the result count, and closing it gives focus back to the search button.
- fix: Make the listing categories of a website buttons that Tab reaches and Enter or Space presses, and mark the active category as pressed.
- fix: Drop the landmark of the bar that replaces the sidebar on a narrow screen, and keep the expanded state on the sidebar button only.
- fix: Give a website page one banner landmark, keep the headings of a listing page in order, and put the category list of a listing in a landmark of its own. (#214)
- fix: Colour the dates and categories of a website listing with the muted colour of the preset, which holds 4.5:1 in both schemes. (#214)
- fix: Treat a website page as part of its site, as a book page already is, also when it comes from the freeze cache. Its title block shows no logo, and the page leaves out the funding and the CRediT table. (#215)
- fix: End the title text with the body column on a wide HTML page with a contents card, so the title and the code tools button no longer go under the card.
- fix: Draw the copy icon of a code block at rest, give an author photo a gap and the height of its line, make the heading of an appendix section larger than its sub-headings, put a gap between columns and between the workshop cards of a deck, and show the scroll bar of a table or code block that scrolls sideways.
- fix: Fit five callouts on a gold or mono slide, keep the logo in a long right footer of a deck, show the logo for dark backgrounds on a slide with a dark background of your own, keep an inline arrow such as `->` on one line, and shrink a table that is wider than its slide.
- fix: Draw a Mermaid diagram in the colours of the preset in an HTML page and a deck, in the light and the dark scheme, centre it on a slide at the width of the slide body, and keep its subgraph titles whole. A Typst PDF uses the grey `neutral` theme, as Quarto draws the diagram on a white image.
- fix: Follow the preset in a `{typst}` block. A Typst PDF holds the block as native Typst in the font and colours of the page, with an alt text for its equations in the language of the document. An HTML page or a deck draws it as an image in the font and the text colour of the preset, in both schemes, also on the dark and section slides of a deck. Options under `extensions: typst-render:` override this.
- fix: Keep a workshop exercise whole with the link to its solution, and draw no header rule when every header slot is empty. Write invoice dates in long form with room under each label, drop the empty bibliography of a document that cites nothing, and warn when a letter sets `signature` instead of `signature-image`.
- fix: Line up the right column of an invoice with the right margin, and leave out the fold marks, the punch mark and the return line, as an invoice is sent as a file and not in a window envelope.
- fix: Fit a wide table to the text column of a Typst PDF, show margin notes in the text of the types with no margin column, and keep the footer logo clear of the page number. Cells and margin notes no longer print over each other.
- fix: Keep highlighted text visible in the dark scheme of an HTML page, and draw iconify icons in a Typst PDF in the colour of the text around them, with highlight-text 3.1.1 and iconify 4.3.1.
- fix: Keep the header and the footer of a Typst article at the margins of the page, so the margin note column no longer pulls the page number and the logo towards the text.
- fix: Keep the rule under the title of a Typst document clear of the letters that reach below the line, such as "y" and "g".
- fix: Centre the current tab in the tab bar of a `mono` or `quarto` deck, which had an empty band above the tabs.
- fix: Draw no focus ring around a whole slide, which showed as two lines down the deck once the arrow keys had gone through a tabset. Links, tabs and buttons keep their ring.
- fix: Put the bibliography of a deck on a slide of its own, with or without a `refs` division, so it no longer shrinks the section slide or the last content slide.
- fix: Give every code window of an HTML page a title bar of the same height, with or without a file name.
- fix: Fill the tab bar of an HTML page with the active tab, which had a line of the bar colour above it.
- fix: Show no vertical scroll bar beside a display equation of an HTML page. A wide equation still scrolls sideways.
- fix: Keep the section number on a deck slide that continues after `---`, when the deck numbers its sections, with cascade 2.2.1.
- fix: Let the slots of a deck footer use the free room of the row, and wrap a slot onto a second line when it still does not fit, instead of cutting its text short. The text keeps its size.
- fix: A citation entry for the page reads the document `date` and follows the document language.
- fix: A preset colour that can't reach the contrast goal takes the closest colour in either direction.
- fix: In a PDF, affiliation URLs are links, long words and wide tables stay inside the text block, and a list nested under a task keeps its bullets.
- fix: The focus ring keeps its contrast on coloured surfaces, and highlighted code lines stay marked in forced colours.
- fix: A numbered equation no longer makes a narrow or zoomed page scroll sideways.
- fix: A long cross-reference wraps on a narrow screen, and printed pages keep wide tables, closed callouts and hidden tabs.
- fix: In a German, French or Spanish deck, the skip link and the Reveal.js controls are in the language of the document.
- fix: A footnote in the first sentence of a report chapter no longer prints twice.
- fix: Two authors with the same initials get their own column in the CRediT table.
- fix: A terminal block that sets `startFrom` keeps its prompt, and a slot set to `false` stays empty.
- fix: A deck warns when `page` is in a footer slot other than the right one.
- fix: Do not stop a `mcanouil-revealjs` render on Quarto 2 with "attempt to compare number with userdata". The slide show itself still needs a fix in Quarto 2.
- fix: Show the HTML title block on Quarto 2 with its motif, logo, kicker, authors and DOI, with each text escaped once. (#247)
- fix: Give a Typst book the title of the book when Quarto 2 gives it no document title, as PDF/UA-1 needs one. (#247)
- fix: A wrong option no longer stops a Quarto 2 build. Both versions now show a warning and write the page. (#247)
- fix: Show the authors and their affiliations in the Typst title block on Quarto 2. (#248)

## 0.22.0 (2026-09-23)

### New Features

- feat: Report a key nested inside an option that the schema does not declare, such as a typo in a nested setting. Only top-level keys were checked before. (#136)
- feat: Check the badge, card, card-grid, panel, executive-summary, and CodeBlock attribute groups against the schema, so a value the schema rejects is now named. (#136)
- feat: Check the format options against the schema for all three declared formats, so a format option the schema rejects is now named. (#136)

### Bug Fixes

- fix: Accept a Typst colour name, such as `blue`, in the `colour` attribute of `value-box` and `.card` in Typst output. Both stopped the build on a name rather than colouring anything, and a malformed hex code stopped it as well. A value that names no colour now uses the component's fallback colour instead of stopping the build. (#134)
- fix: Stop a Typst badge written with the color alias from crashing the render, by dropping the raw alias once the declared colour name has a resolved value. (#136)
- fix: Honour the progress shortcode's `show-value` attribute in Typst output. Using it stopped the build, because the attribute was passed through under its own name while the Typst function expects `show-percentage`.
- fix: Remove the card-grid alt attribute, which no renderer implemented, from the schema and from the documentation and worked example that described it. (#136)
- fix: Read code-window-no-auto-filename as a real boolean, so a value of false no longer suppresses the automatic filename in the same way as true. (#136)
- fix: Gate the options check on the html, typst and revealjs formats so non-acting formats stay silent. (#136)
- fix: Report that nested key as a warning rather than an error, so the typo does not invalidate the whole configuration. (#136)

### Documentation

- docs: Serve the extension's social card as the Open Graph image, so a shared link shows the card rather than the first image on the page. (#132)
- docs: Remove the value-box alt parameter from the feature reference table, which no renderer implemented. (#136)
- docs: Remove the value-box alt, background, show-border, and alignment parameters from the worked example, which no renderer implemented. (#136)
- docs: Remove three remaining claims that card grids or value box grids support an alt parameter, keeping the true claim that maths does. (#136)
- docs: Split the examples page into seven per-topic pages, and add worked examples for the options and behaviours that had none. (#137)

### Refactoring

- build: Update the vendored Lua modules to 2.3.0. A module no longer carries a version line in its header, so its checksum changes only when its code changes. (#133)
- build: Fetch the schema validator from a Quarto Wizard release asset rather than a raw path inside its repository, which a refactor could move without notice. The vendored file is unchanged. (#135)
- build: Update the vendored Lua modules to 2.5.0, which adds the accessors that read what the schema resolves an option, an element's attributes and a format's options to. The schema validator moves to its own release train and is pinned at `schema-v2.2.0`, which accepts only `true` and `false` as a boolean. (#136)

## 0.21.1 (2026-09-07)

### Bug Fixes

- fix: A shortcode attribute the schema does not accept no longer fails a Typst build. The attribute is left out of the Typst call and reported, as it is for HTML and Reveal.js. (#130)
- fix: A shortcode attribute written with a documented alias now reaches Typst under the name the schema declares. (#130)

## 0.21.0 (2026-09-07)

### New Features

- feat: Check the configuration under `extensions.mcanouil` and the `badge`, `divider`, `progress` and `value-box` shortcode calls against the extension schema. The check reports what the schema does not accept, and changes nothing in the document. (#126)

## 0.20.2 (2026-08-02)

### Refactoring

- refactor: Target the Quarto Wizard v2 extension schema in `_schema.yml`, renaming `min` and `max` to `minimum` and `maximum`, and `enum-case-insensitive` to `enumCaseInsensitive`.

## 0.20.1 (2026-08-01)

### Documentation

- docs: Add a documentation website under `docs/`, built on the `atelier` project type and published to <https://m.canouil.dev/quarto-mcanouil/>, rendering a report with `mcanouil-typst` itself.
- docs: Trim `README.md` to a landing page pointing at the website.
- docs: Add the Pages workflow, which renders `docs/` on pull requests and deploys it from the release tag.
- docs: Add the Quarto Extensions Updates workflow, scanning `docs` for the website's own dependencies.

## 0.19.3 (2026-04-15)

### Refactoring

- refactor: Synchronise shared module (`logging.lua`) with canonical version.

## 0.19.2 (2026-04-15)

### Bug Fixes

- fix: Add explicit background colour to tab content to prevent background bleed-through.

## 0.19.1 (2026-04-12)

### Bug Fixes

- fix: Add dark mode background override for code filename header bar.

## 0.19.0 (2026-04-10)

### Bug Fixes

- fix: Prevent Typst compile failure when a code-window wrapped code block is placed inside a `layout-ncol`, `layout-nrow`, or `layout` div.

## 0.18.0 (2026-04-08)

### New Features

- feat: Add title block group toggles for HTML (`title-block-authors`, `title-block-abstract`, `title-block-meta`).
- feat: Add multi-style code-window support (macOS, Windows, default) with block-level overrides, Skylighting hotfix, and integrated code annotations for Typst.

### Bug Fixes

- fix: Use opaque background colour for filename bar to prevent parent background bleed-through.

## 0.17.0 (2026-03-23)

### Refactoring

- refactor: Replace monolithic `utils.lua` with focused modules (`string.lua`, `logging.lua`, `metadata.lua`, `pandoc-helpers.lua`, `html.lua`, `paths.lua`, `colour.lua`).

## 0.16.3 (2026-03-23)

### New Features

- feat: Add bidirectional linking to Typst code annotations.
- feat: Add upstream-compatible Quarto code annotation functions for forward compatibility with quarto-dev/quarto-cli#14170.

## 0.16.1 (2026-02-21)

### New Features

- feat: Rename element-attributes to attributes and add classes section (#94).

## 0.16.0 (2026-02-21)

### New Features

- feat: Update component renderers and schema for enhanced functionality.
- feat: Add language detection for code blocks.
- feat: Add _schema.yml for configuration validation and IDE support (#90).

### Bug Fixes

- fix: Add code-window options and correct icon field type (#91).
- fix: Update quarto version requirement and syntax highlighting.

## 0.15.6 (2026-02-11)

## 0.15.5 (2026-02-07)

### Style

- style: Update sidebar configuration and enhance tab content borders.

## 0.15.4 (2026-02-06)

### Bug Fixes

- fix: Disable sidebar by default.

## 0.15.3 (2026-02-06)

### Style

- style: Update border styles for improved visibility and consistency.

## 0.15.2 (2026-02-06)

### Style

- style: Comment out unused sidebar and footer styles.

## 0.15.1 (2026-02-06)

### Style

- style: Update sidebar text colours for better visibility.

## 0.15.0 (2026-02-06)

### Style

- style: Comment out unused CSS rules for navbar, footer, and sidebar.

## 0.14.1 (2026-02-06)

### New Features

- feat: Add code-link and code-tools options, and enable respect-user-color-scheme.

### Refactoring

- refactor: Simplify styling.

### Style

- style: Improve sidebar text colour handling.
- style: Tweak brand layering.

## 0.14.0 (2026-02-04)

### New Features

- feat: Enhance sidebar theming for dark mode support.

### Bug Fixes

- fix: Correct license type in brand configuration.

## 0.13.2 (2026-02-04)

### New Features

- feat: Enhance navbar and sidebar icons theming.

## 0.13.1 (2026-02-04)

### Refactoring

- refactor: Compute muted colour handling in colour scheme.

## 0.13.0 (2026-02-04)

### New Features

- feat: Brand support for typst.

### Bug Fixes

- fix: Support codefont from Quarto.
- fix: Safeguard for logo.

## 0.12.3 (2026-02-03)

### Refactoring

- refactor: Rename functions for clarity and consistency.

### Style

- style: Adjust ORCID display formatting for improved clarity.

## 0.12.2 (2026-02-02)

### Style

- style: Increase callout background opacity for better visibility.

## 0.12.1 (2026-02-01)

## 0.12.0 (2026-02-01)

### New Features

- feat: Code-annotation support.
- feat: Expand auto-width boxes for image centring.

### Bug Fixes

- fix: Expand auto-width boxes for image centring.

## 0.11.1 (2026-02-01)

### Bug Fixes

- fix: Use google for Typst fonts instead of bunny.

## 0.11.0 (2026-02-01)

### New Features

- feat: Update typography settings and font sources.

## 0.10.0 (2026-01-31)

### New Features

- feat: Add numbering definitions and integrate marginalia support.
- feat: Add page-break-inside filter for Typst compatibility.

## 0.9.0 (2026-01-29)

### New Features

- feat: Add grid background toggle filter.
- feat: Add animated underline style for content links.

### Bug Fixes

- fix: Reset section page state inside the page call.
- fix: Add function to count consecutive backticks.
- fix: Adjust margin for code-with-filename class.

### Documentation

- docs: Update installation command in README for clarity.
- docs: Enhance README for clarity and detail.
- docs: Update example.qmd for template clarity.

### Style

- style: Adjust spacing for link selectors in theme.scss.
- style: Simple underline for reveal.js.

## 0.8.0 (2026-01-27)

### New Features

- feat: Add code annotation click functionality and improve styling.

### Bug Fixes

- fix: Patch annotation tooltips to prevent overflow clipping.
- fix: Remove unnecessary z-index for tippy tooltips.
- fix: Code-annotation conflcit with code-window.

## 0.7.4 (2026-01-26)

## 0.7.3 (2026-01-26)

### Bug Fixes

- fix: Update format links for HTML output styles.

## 0.7.2 (2026-01-26)

### Bug Fixes

- fix: Update output file name for academic format.

## 0.7.1 (2026-01-26)

## 0.7.0 (2026-01-26)

### New Features

- feat: Enhance format options for mcanouil templates.

### Bug Fixes

- fix: Typo.
- fix: Skip unlisted headings and slides in subsection collection.

## 0.6.2 (2026-01-26)

### New Features

- feat: Add configuration options for mcanouil extensions.

### Bug Fixes

- fix: Update module path resolution for utils.
- fix: Update affiliation from Consultant to Contractor.

## 0.6.1 (2026-01-25)

### Style

- style: Fix keyword title formatting in title block.

## 0.6.0 (2026-01-25)

### Style

- style: Replace radial-gradient backgrounds with SVG images for traffic lights.

## 0.5.0 (2026-01-25)

### New Features

- feat: Add high contrast mode support for accessibility.
- feat: Enable macOS-style code window in mcanouil extension.
- feat: Implement professional style support and remove magazine style.
- feat: Enhance HTML templates and styles for academic and magazine formats.
- feat: Add author styling with degrees and ORCID support.
- feat: Display degrees after author names.
- feat: Set more default options.

### Bug Fixes

- fix: Update code annotation workaround and improve link selector.
- fix: Degrees field in author metadata and license text in footer.
- fix: Correct license text formatting in footer.
- fix: Correct logo paths and enhance sidebar configuration.

### Refactoring

- refactor: Replace html_utils functions with utils module equivalents.
- refactor: Remove code-window configuration from extensions.
- refactor: Add geometric background and corner bracket mixins.
- refactor: Update callout background colour mixing for compatibility.
- refactor: Update media queries to use breakpoint variables.
- refactor: Update date element selectors for professional and academic styles.
- refactor: Add responsive design variables and improve transition effects.

### Style

- style: Format code for improved readability.
- style: Remove unnecessary spaces in card grid styles.
- style: Remove unnecessary margin and content from value box.
- style: Adjust text-muted colour mix for better contrast.
- style: Override Quarto defaults with !important for specificity.
- style: Add will-change property for link hover effect.
- style: Add convention note for desktop-first media queries.
- style: Update colour mixing functions for consistency.
- style: Adjust heading margins for improved spacing.

## 0.4.0 (2026-01-23)

### New Features

- feat: Add pagination control for print/PDF output.
- feat: Add print pagination styles for code windows.
- feat: Enhance document configuration and styling options.
- feat: Add author details and affiliations to metadata.
- feat: Add logo configuration to brand.yml.
- feat: Add panel tabset filter for Typst format.
- feat: Refactor code annotation fragments plugin.
- feat: Synchronise annotations with line highlighting.
- feat: Enhance project metadata and styling.

### Bug Fixes

- fix: Enable normalise-extension-paths filter post-render.
- fix: Workaround bad resource paths in typst output.
- fix: Correct logo paths for light and dark modes.
- fix: Light/dark logo switching.
- fix: Update copyright and license links in footer.
- fix: Marginalia workaround.
- fix: Update quarto version requirement and improve code formatting.

### Refactoring

- refactor: Scope extension settings.
- refactor: Improve JS code.

## 0.3.0 (2026-01-19)

### New Features

- feat: Add styles for aside footnotes and stack layout.
- feat: Add code annotation fragments plugin for Reveal.js.
- feat: Add line fragment indices plugin for Reveal.js.
- feat: Math alt-text filter.
- feat: Enhance card and callout components with new styling and functionality.
- feat: Add macOS-style code window support.
- feat: Enhance figure numbering with section prefixes.
- feat: Share components across formats.
- feat: Add custom UI components for Reveal.js presentations.
- feat: Enhance styling for thumbnail and featured images.
- feat: Document type dispatcher for Typst templates.
- feat: Reveal.js integration with branding and accessibility improvements (#35).
- feat: Typst format (#34).
- feat: Website project and html format.
- feat: Rework basic (S)CSS styles (#33).
- feat: Add scss theme.

### Bug Fixes

- fix: Correct logic for showing corner brackets in executive summary.
- fix: Reformat and fix reveal.js layout.
- fix: Refine empty div and paragraph hiding logic.
- fix: Outline decorations alignment and spacing.
- fix: Drop long CSS.

### Style

- style: Adjust gap in social links and add fragment list markers.
- style: Prettier formatting.
- style: Add callout colours for consistency with Typst theme.
- style: Add featured image styling for blog posts.

## 0.1.6 (2025-10-10)

### Bug Fixes

- fix: Set code block border.

### Style

- style: Move back to top button above footer.

## 0.1.5 (2025-10-10)

### Bug Fixes

- fix: Enforce about-links styling on mobile.

## 0.1.4 (2025-09-26)

### Bug Fixes

- fix: Overload code annotations gutters CSS rules.

## 0.1.3 (2025-09-26)

### Bug Fixes

- fix: Code-annotation line highlight.
- fix: Ensure code in table is properly styled.

### Documentation

- docs: Add links to Decktape PDF.

## 0.1.2 (2025-09-25)

### Bug Fixes

- fix: Inherits background when code nested in paragraphs, list items and table cells.

## 0.1.1 (2025-08-16)

### Bug Fixes

- fix: Hide title on mobile.

## 0.1.0 (2025-08-14)

### New Features

- feat: Brand files.

### Refactoring

- refactor: Rename extension directory to avid "mcanouil/mcanouil" path.
