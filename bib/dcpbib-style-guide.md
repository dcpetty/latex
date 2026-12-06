# Style Guide for `dcpbib.bib`

This documents the conventions `dcpbib.bib` follows **as actually practiced**, including the legacy parts that do not yet follow them. It is the companion to `maibib-style-guide.md`. `dcpbib.bib` is the general bibliography (course readings, books, web pages, Wikipedia pages); it is loaded **before** `maibib.bib`, and keys must be unique across the two files.

These styles assume the `.tex` files include:
```tex
\usepackage[backend=biber,style=apa,annotation=false]{biblatex}
\usepackage{xurl}
\DeclareLanguageMapping{english}{english-apa}
```
Nothing in the file needs `hyperref` or `csquotes`; `xurl` must load *after* `biblatex`. `annotation=false` is required: `biblatex-apa` prints the `annotation` field by default, as a line under the reference. The file's own bookkeeping lives in `annotation`, so without the option it would appear in the printed bibliography.

## File organization

- A header comment states the required preamble ("Used with:" block, as above).
- Sections are introduced by one banner each: `%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% NAME %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%` (at least five `%` on each side). Current order: `6.S952`, `BOOKS`, `PAPERS`, `SOFTWARE`, `TEACHING`, `MATHEMATICS`, `WWW`, `WIKIPEDIA`.
- **Every entry belongs to the nearest banner above it**, so an entry sits where its banner puts it. To change an entry's section, move the entry.
- New course readings go in `6.S952`, in newest-last order, under the latest `Session NN` divider (see below). Other sections have no required order.
- **Session dividers (`6.S952` only).** The section is split into class sessions by standalone comment lines of one fixed shape, `% ---------------------------- Session 01 ----------------------------` (28 hyphens each side, a two-digit number). Dividers are numbered consecutively from `01`. Each has a blank line below it, so it belongs to no entry. Every `6.S952` entry sits under one. The whole section stays in ascending `urldate` order, so a new session's divider goes after the previous session's last entry. A session need not share one `urldate`, because `urldate` is the retrieval date, not the session date. Only the newest session may be empty: its divider is a placeholder for readings still to come.
- **Comment lines directly above an entry belong to it and are kept** when the entry's code is edited or converted. Deleting an entry deletes its own comment line.
- Comments are never edited just to tidy them, with one exception: trailing whitespace is removed from every line, comments included. Typical comments: a human-readable citation string (Wikipedia's "Cite this page" APA string, or an older APA line above a `web:` or `paper:` entry), `TODO` notes, and the `Session NN` dividers in `6.S952`.

## Citation keys

| Prefix | Used for | Shape |
|---|---|---|
| `wiki:` | Wikipedia and Wikibooks pages | `wiki:<topic-slug>` |
| `web:` | other web pages | `web:<slug>` |
| `book:` | books | `book:<descriptive-slug>`; a volume adds `-<n>` |
| `paper:` | papers, chapters, and unpublished manuscripts or notes | `paper:<lastname>_<year>` |

- Tool-generated keys (DBLP's `DBLP:...`, Wikipedia's `enwiki:<revision id>`) are replaced by the shapes above.

## Entry types

- `@misc` for web pages and Wikipedia entries, and for unpublished manuscripts or notes hosted online. Those carry a `paper:<surname>_<year>` key, an `organization` (the hosting archive or the author's institution), and `note = {Unpublished manuscript}` or `Unpublished note`. The other types are `@book`; `@article`; `@incollection` (a titled chapter in an edited volume); `@inbook` (a titled chapter of an authored book, with no editor); `@inproceedings`; `@thesis` (a doctoral dissertation, with `type = {Doctoral dissertation}` and the awarding university in `institution`). Entry types are lowercase.
- arXiv-only preprints are `@article` with `journal = {CoRR}`, the arXiv id as `volume`, arXiv's own DOI (`10.48550/arXiv.<id>`, e.g. `10.48550/arXiv.math/0411418`) as `doi`, and the abs page as `url`.
- **An article with an article number instead of page numbers** (an electronic journal) carries it in `eid`, as the number alone. `biblatex-apa` supplies the word "Article" itself, so `eid = {22.7.4}` prints "Article 22.7.4". Writing the word in the field doubles it, `pages` drops it, and a `note` moves it into brackets. `articleno` is recorded only and prints nothing, so it is not the field to use when the number should show in the reference.
- **Roles stay distinct.** `author` / `editor` / `translator` are different fields: Euclid is the author, Densmore the editor, Heath the translator. A catalogue export that lists everyone as author is wrong; check the title page or a library (MARC) record.
- **Multi-volume works:** the whole set is one entry with `volumes = {1--2}` (prints "Vols. 1–2"). A single volume is `title` plus `subtitle = {Vol. 1. <volume title>}`; the `maintitle` + `volume` form prints the volume number twice and leaves a stray space, so avoid it.
- **A part of an authored book** is cited through the volume: put the part in `note` (`Appendix: Diagrammatic notation, pp. 424--434`) and use the part's DOI if one exists.

## Names

- New entries use `Last, First`; corporate authors are braced (`{Center for Technology in Learning at SRI International}`). Legacy entries use `First Last` strings; both parse.
- English forms of ancient names (`Euclid`, not `Euclides`). Suffixes use the three-part form: `Last, Suffix, First`.
- A name correction found in one entry is applied wherever that person appears.

## Titles

- Input in normal Title Case; `biblatex-apa` sentence-cases it. **A capital after a colon is automatic**; after a period, an em dash `---`, a `?` or a `;` the next word is lowercased, so protect it: `Vol. 1. {T}wo-Spinor ...`, `Quantum to Classical---{R}evisited`.
- Protect acronyms and proper nouns: `{IEEE}`, `{NAND}`, `{QED}`, `{F}eynman's`. When a Wikipedia topic moves into a title, protect its acronyms too (`{IEEE} 754`).
- **ASCII only** (the file has no non-ASCII characters). Apostrophes are plain `'` (never U+2019); an opening single quote is a backtick (`` `teacher copy' ``); dashes are `---`; page ranges use `--`. An en dash in a title, whether it joins names (`Klein--{G}ordon equation`) or marks a range (`{K}--12`), is also `--`. Capitals beside it must be protected, because sentence-casing otherwise lowercases them (Klein–gordon, k–12). Accented letters use LaTeX escapes with the accent braced, the traditional BibTeX form (`Cr{\'e}peau`, `Schr{\"o}dinger`).
- **Non-English titles:** keep the title in its own language and spelling, and set `langid` (`langid = {german}`, `langid = {french}`). Without it `biblatex-apa` sentence-cases the title and lowercases German nouns. Cite the original-language work, and say where a translation is in the `note` or the `url`.
- **Translation notes:** the English translation of a non-English title goes in `note`, prefixed `Translation: ` (`note = {Translation: On the theory of the energy distribution law of the normal spectrum}`); it prints in square brackets, as APA marks a translated title. Anything else the note says follows the translation, joined by a semicolon. A note that only states a language, such as `In Indonesian`, is not a translation and takes no prefix.
- Typos in a source's own metadata are corrected, not copied.

## Dates

- `date` (ISO 8601, as precise as known) is preferred. Use `year` only when nothing more precise is known. All `wiki:` entries carry a full `date`.
- `urldate` is a **plain `YYYY-MM-DD`, never a time of day**: APA prints only the date, and hand-typed times proved unreliable. When a source stamps retrieval in UTC (Wikipedia), `urldate` is the date in that stamp. When adding an entry, use the date the user gives.
- **Chronology invariant:** a publication or revision date must not be later than `urldate`. A violation means a typo.
- **`lastchecked` is not a biblatex field** (it comes from `urlbst`); biber ignores it and APA never prints it. Always use `urldate`.
- `version` is stored but not printed for `@misc`; do not use it to carry a date.

## URLs, DOIs and free copies

- Every `url` gets a `urldate`.
- **DOI plus free copy:** when a DOI exists, keep it *and* a `url` to a public copy with `urldate`. `biblatex-apa` prints only the DOI, so the free link is stored but hidden. Prefer free copies (arXiv, a university course page, an archive) over paywalled ones; never fabricate a DOI or a link.
- A `note` may explain a paywall (`Original publisher's copy is paywalled at \url{...}`).
- Books use `url = {https://isbn.nu/<isbn>}`, with an ISBN-10 or an ISBN-13 (an occasional book uses the publisher's page).
- Wikipedia links are `https://en.wikipedia.org/w/index.php?title=X&oldid=N` permalinks; the `oldid` pins the exact revision. The title part is plain ASCII: a dash becomes a hyphen, and an accented letter stays percent-encoded (see the two rules under `wiki:` entries).
- The place of publication is `location`.

## Wikipedia and Wikibooks entries (`wiki:`)

Source of truth is Wikipedia's own "Cite this page" APA string, kept as the comment above the entry. The entry is derived from it:

```bibtex
% Wikipedia contributors. (2019, February 18). Boolean algebra. In Wikipedia, The Free Encyclopedia. Retrieved 00:08, February 18, 2019, from https://en.wikipedia.org/w/index.php?title=Boolean_algebra&oldid=883953881
@misc{wiki:boolean-algebra,
  author       = {{Wikipedia contributors}},
  title        = {Boolean algebra --- {Wikipedia}{,} The Free Encyclopedia},
  shorttitle   = {Boolean algebra},
  date         = {2019-02-18},
  url          = {https://en.wikipedia.org/w/index.php?title=Boolean_algebra&oldid=883953881},
  urldate      = {2019-02-18},
}
```

- `author` = `{Wikipedia contributors}`; `title` = `<topic> --- {Wikipedia}{,} The Free Encyclopedia`, where the topic is the article title **at that revision** (Nibble, not Nybble); `shorttitle` = the topic alone, i.e. the `title` without its ` --- ...` tail (it is what the `\titlecite` command prints).
- `date` = the full revision date from the string's first parenthetical; `urldate` = the date of its "Retrieved" stamp; `url` = the https permalink from the string; no `month`, `day`, `lastchecked` or `year`.
- **Dashes and percent-encoding.** The file is ASCII-only, so a pasted string that contains an en dash is stored with a plain hyphen, and a percent-encoded dash in its URL (`%E2%80%93`) becomes a plain hyphen as well. The comment and the entry's `url` then agree exactly (`...title=Klein-Gordon_equation&oldid=1382440703`); Wikipedia redirects the hyphenated title, and the `oldid` still pins the revision. The entry's `title` and `shorttitle` keep the real dash as `--`: `Klein--{G}ordon equation`.
- **Accented letters.** Unlike a dash, an accented letter is not replaced in the URL: Wikipedia does not guarantee that an unaccented spelling redirects. The comment's URL and the entry's `url` keep the percent-encoded title exactly as Wikipedia gives it, and they agree. Elsewhere the file is ASCII: in the comment's topic text the accented letter is written as its plain base letter, and the entry's `title` and `shorttitle` use the LaTeX escape with the accent braced (see Titles).
- **Wikibooks pages** use `{Wikibooks contributors}` and `{Wikibooks}{,} The Free Textbook Project`, and may have an MLA-style comment:

```bibtex
% "Java Programming/Primitive Types." Wikibooks. 27 Nov 2018, 23:18 UTC. <https://en.wikibooks.org/w/index.php?title=Java_Programming/Primitive_Types&oldid=3491137> 18 Feb 2019, 00:40.
@misc{wiki:java-primitive-types,
  author       = {{Wikibooks contributors}},
  title        = {Java Programming / Primitive Types --- {Wikibooks}{,} The Free Textbook Project},
  shorttitle   = {Java Programming / Primitive Types},
  date         = {2018-11-27},
  url          = {https://en.wikibooks.org/w/index.php?title=Java_Programming/Primitive_Types&oldid=3491137},
  urldate      = {2019-02-18},
}
```
- **Check:** every entry must agree with its own comment on date, `urldate`, URL and topic. When comparing the topic, a hyphen and an en dash (`--`) count as the same character, an accented letter and its plain base letter count as the same, and braces and accent escapes are ignored. The exceptions are a wiki entry that has no comment and Wikibooks entries (their comments are MLA-style).
- Side effect: every entry shares the author "Wikipedia contributors", so entries cited together get year letters (2019a, 2019b ...) and in-text citations change.
- Verification is against the pasted comment strings, never against the live page.

## `note` and `annotation`

- `note` is reader-facing only. It prints in square brackets after the title. **No trailing period** (APA adds its own; a period inside prints as ".]."). Several sentences are joined with semicolons.
- Allowed in `note`: `\textcopyright{}`, `\url{...}` (biblatex always loads `url.sty`), `\emph{}`. Not allowed: `\href`, `\enquote` (they need `hyperref`/`csquotes`).
- `annotation`: never printed, **provided `annotation=false` is loaded** (see the preamble). It is reserved for the file's own bookkeeping: a source credit, or a link to related material such as a course or companion page.
- Keep URLs that only document sourcing in `annotation`, not `note`; a `note` takes a URL only when a reader would find it meaningful (a paywall, a free copy). Because annotations are not printed, a bare URL there is harmless, but writing it `\url{...}` keeps it correct and wrapping if the option is ever turned off. `\href` and `\enquote` stay forbidden in both fields.
- Bare text in a `note` or `annotation` is not protected, so its special characters must be escaped: `\_`, `\%`, `\#`, `\&`. Inside `\url{...}` only `%` and `#` still need the backslash, and with `hyperref` loaded it then prints as a plain `%` with a correct link; without `hyperref` a stray backslash shows. An unescaped `%` ends the field early and breaks the file.
- A comment line above the entry is still the place for a pasted citation string (Wikipedia's "Cite this page" line, an older APA line) and for `TODO` notes. A comment is text, not data, so it does not replace an annotation.

## Formatting

Every entry uses the same layout:

- One field per line. Field lines are indented **2 spaces**, with every `=` at **column 15**: the longest field name in the vocabulary (`howpublished` and `organization`, 12 characters) plus one space. This holds for every field of every entry, even entries that lack those fields: shorter names are padded with spaces, then ` = ` and the value. No field name is longer than 12 characters, so no key is an exception.
- Field names and entry types are lowercase.
- Every value is brace-delimited (`{...}`, never double quotes).
- The closing brace is on its own line.
- Entries, with their comment lines, are separated by one blank line.

## Worked examples

```bibtex
@article{paper:deutsch_1985,
  author       = {Deutsch, David},
  title        = {Quantum Theory as a Universal Physical Theory},
  journal      = {International Journal of Theoretical Physics},
  volume       = {24},
  number       = {1},
  date         = {1985-01},
  pages        = {1--41},
  doi          = {10.1007/BF00670071},
  url          = {https://boulderschool.yale.edu/sites/default/files/files/Deutsch.pdf},
  urldate      = {2026-10-07},
}
```
```bibtex
@book{book:elements-one-volume,
  author       = {Euclid},
  editor       = {Densmore, Dana},
  translator   = {Heath, Thomas Little},
  title        = {Euclid's Elements: All Thirteen Books Complete in One Volume},
  edition      = {2},
  publisher    = {Green Lion Press},
  location     = {Santa Fe, NM},
  date         = {2003},
  isbn         = {9781888009194},
  url          = {https://isbn.nu/9781888009194},
}
```

## Workflow for a new or corrected entry

1. **Draft first; don't add until told.** Show the entry and how APA renders it (a test render with the preamble above).
2. Verify every field against a real source (publisher page, library/MARC record). **Report conflicts instead of choosing silently** (e.g. Google Books says 2002/2nd edition; the library record says the 2nd edition is 2003) and ask when the choice is the user's (which edition they hold).
3. Look for a free public copy and say what was and was not found.
4. Omit what cannot be verified (a DOI, a page range) and say so; never guess.
5. Insert where told ("ahead of X", "under the 6.S952 banner") with the user's `urldate`.
6. Change only what was asked; mention adjacent problems rather than fixing them.

## Access limitations

- `journals.aps.org`, `scientificamerican.com` and Wikipedia revision pages cannot be fetched; Google Books and other pages only when the user supplied the URL or it appeared in search results; image-only PDFs cannot be read.
- Document the limit and say what was inferred from where; do not work around it by guessing.

## Structural checks after every edit

- Entry count; braces balanced **outside comments** (count them there, so a stray brace in a comment cannot hide a real imbalance); stray text outside any entry; duplicate keys within the file and against `maibib.bib`.
- `biber --tool dcpbib.bib` with no warnings. A crash with exit code 25 and an empty `.blg` points to a corrupted biber cache, not the file: `rm -Rf "$(biber --cache)"`.
- Chronology (revision/publication date ≤ `urldate`); every `wiki:` entry versus its comment (a hyphen and an en dash count alike, as do an accented letter and its base letter); ASCII only; every field line indented 2 spaces with its `=` at column 15; every `note` that translates a title starts with `Translation: `; no line ends in whitespace.
- `6.S952` sessions: dividers numbered consecutively from `01` and all in the same shape; no `6.S952` entry before the first divider; the whole section ascending by `urldate`; only the newest session empty.
- A test render of each changed entry.

## Known gaps (not yet normalized)

- **Missing `urldate` on a `url`:** a few papers and several books.
- **No `url` at all:** some books.
- **Stray fields:** `abstract`, `howpublished` and `version` (not printed) on a few entries.
