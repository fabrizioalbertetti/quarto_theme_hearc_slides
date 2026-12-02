-- Sommaire d'un support qui regroupe plusieurs chapitres : si la présentation
-- contient des titres « # Titre {.chapitre} », une diapositive « Sommaire »
-- est ajoutée juste après la page de titre. Elle liste les chapitres et leurs
-- sections (titres « # » qui suivent chaque chapitre), sur deux colonnes, avec
-- un lien vers chaque diapositive. Calculé à chaque rendu à partir des titres :
-- rien à mettre à jour à la main. Sans titre {.chapitre}, le filtre ne fait rien.
--
-- Usage typique (support complet) :
--   # Chap. 1 - Introduction {.chapitre}
--   {{< include 01_Introduction.qmd >}}
--   # Chap. 2 - ... {.chapitre}
--   {{< include 02_....qmd >}}
-- avec `outline: false` (sinon le plan listerait les sections de tous les chapitres).
--
-- Options (en-tête du .qmd ou _quarto.yml) :
--   sommaire: false             désactive le sommaire
--   sommaire:
--     title: "Sommaire"         titre de la diapositive (défaut : « Sommaire »)
--     sections: true            lister aussi les sections de chaque chapitre
--
-- Une section absente du sommaire : `# Titre {.unlisted}`.

local options = { enabled = true, title = "Sommaire", sections = true }

local function read_options(meta)
  local o = meta.sommaire
  if o == nil then
    return
  end
  if type(o) == "boolean" then
    options.enabled = o
    return
  end
  if pandoc.utils.type(o) ~= "table" then
    options.enabled = pandoc.utils.stringify(o) ~= "false"
    return
  end
  if o.title ~= nil then
    options.title = pandoc.utils.stringify(o.title)
  end
  if o.sections ~= nil then
    options.sections = o.sections == true or pandoc.utils.stringify(o.sections) == "true"
  end
end

local function link(header)
  local text = header.content:clone()
  if header.identifier == "" then
    return pandoc.Plain(text)
  end
  return pandoc.Plain({ pandoc.Link(text, "#" .. header.identifier) })
end

function Pandoc(doc)
  read_options(doc.meta)
  if not options.enabled then
    return nil
  end

  -- chapitres et sections, dans l'ordre du document
  local chapitres = {}
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 1 and not block.classes:includes("unlisted")
        and block.attributes["visibility"] ~= "hidden" then
      if block.classes:includes("chapitre") then
        table.insert(chapitres, { header = block, sections = {} })
      elseif #chapitres > 0 then
        table.insert(chapitres[#chapitres].sections, block)
      end
    end
  end
  if #chapitres == 0 then
    return nil
  end

  -- une liste par chapitre : titre en gras, sections en sous-liste
  local function item(ch)
    local titre = link(ch.header)
    titre.content = { pandoc.Strong(titre.content) }
    local contenu = { titre }
    if options.sections and #ch.sections > 0 then
      local sous = {}
      for _, s in ipairs(ch.sections) do
        table.insert(sous, { link(s) })
      end
      table.insert(contenu, pandoc.BulletList(sous))
    end
    return contenu
  end

  -- deux colonnes équilibrées selon le nombre de lignes
  local total = 0
  for _, ch in ipairs(chapitres) do
    total = total + 1 + (options.sections and #ch.sections or 0)
  end
  local gauche, droite, lignes = {}, {}, 0
  for _, ch in ipairs(chapitres) do
    local n = 1 + (options.sections and #ch.sections or 0)
    if lignes < total / 2 and (lignes + n / 2) <= total / 2 + 1 then
      table.insert(gauche, item(ch))
      lignes = lignes + n
    else
      table.insert(droite, item(ch))
    end
  end

  local colonnes = pandoc.Div({
    pandoc.Div({ pandoc.BulletList(gauche) }, pandoc.Attr("", { "column" }, { width = "50%" })),
    pandoc.Div({ pandoc.BulletList(droite) }, pandoc.Attr("", { "column" }, { width = "50%" })),
  }, pandoc.Attr("", { "columns", "sommaire" }))

  -- liens dans la couleur du texte, chapitres en gras, texte plus petit
  local style = pandoc.RawBlock("html", [[
<style>
.reveal #sommaire .sommaire { font-size: 0.68em; }
.reveal #sommaire .sommaire a { color: inherit; }
.reveal #sommaire .sommaire > .column > ul > li { margin-top: 0.35em; }
.reveal #sommaire .sommaire > .column > ul > li > strong a,
.reveal #sommaire .sommaire > .column > ul > li > p > strong a { font-weight: 700; }
.reveal #sommaire .sommaire ul ul li { margin: 0.05em 0; }
</style>]])

  local diapo = {
    pandoc.Header(2, options.title, pandoc.Attr("sommaire")),
    style,
    colonnes,
  }

  local blocks = pandoc.List(diapo)
  blocks:extend(doc.blocks)
  doc.blocks = blocks
  return doc
end
