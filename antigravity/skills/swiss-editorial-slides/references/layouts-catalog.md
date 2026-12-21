# Layout Archetypes Catalog

These 14 archetypes are extracted directly from the reference Swiss-editorial template, adapted to enforce **zero prose** and **progressive reveals**. Alternate archetypes so two consecutive slides never share the same composition.

---

## 01. Cover (`layout-cover`)
* **Use for**: Opening title slide.
* **Geometry**:
  * Top-right: 2 minimal metadata tags (`Author / Org` and `Year / Context`).
  * Upper-center-right: 2–3 word tagline or subtitle (optional, `data-step="1"`).
  * Bottom-left: Regular prefix (`Bricolage Grotesque 400`, ~64px) stacked directly over a monumental ExtraBold keyword (`Bricolage Grotesque 800`, ~160–200px).
* **Reveal**: Title visible immediately; optional tagline/metadata reveal on step 1.

## 02. Staggered Table of Contents (`layout-toc`)
* **Use for**: Agenda / roadmap overview (4–8 sections).
* **Geometry**:
  * Bottom-left: Monumental 2-line title (`Sommaire` / `Plan`).
  * Upper & right area: Staggered 4-column grid (row 1 occupies cols 2–4; row 2 occupies cols 1–3; row 3 occupies cols 3–4). Each cell has a small muted/black index (`01`) above a bold 2–3 word label.
* **Reveal**: Reveal items sequentially (`data-step="1"` to `N`) or row by row.

## 03. Asymmetric Focus (`layout-focus`)
* **Use for**: Executive summary, core thesis, or key takeaway.
* **Geometry**:
  * Bottom-left: Monumental stacked title (2–3 words, `Bricolage Grotesque 800`).
  * Top-right: 3–4 telegraphic keyword lines or `Cause → Effet` pairs (max 5 words per line — NEVER a paragraph).
* **Reveal**: Title at step 0; each keyword line appears on `data-step="1"`, `2`, `3`.

## 04. Section Divider (`layout-divider`)
* **Use for**: Transitioning to a major chapter.
* **Geometry**:
  * Top-right: Oversized light index number (`01`, `02`, ..., `Bricolage Grotesque 400`, ~180px).
  * Bottom-left: Regular prefix (~64px) + monumental ExtraBold keyword (~165px).
* **Reveal**: Number visible at step 0 (or both visible), title reveals cleanly on step 1 if dramatic pacing helps.

## 05. Minimalist Gantt / Roadmap (`layout-gantt`)
* **Use for**: Project timeline, ownership matrix, sprints, or milestones.
* **Geometry**:
  * Top 76% of canvas: Sharp `1px solid #161616` grid. Left column = Owner/Stream; top header = Time buckets (`Jan`, `Fév`, `Mar`, ...). Active spans = solid `#161616` blocks with `#F0F0F0` crisp labels (2–4 words).
  * Bottom 20% (strictly separated, ZERO overlap with table): Monumental title bottom-left + 2–3 word milestone summary bottom-right.
* **Reveal**: Grid + headers + title at step 0; Gantt bars wipe in (`data-reveal="bar"`) phase by phase (`data-step="1"`, `2`, `3`...).

## 06. Horizontal Timeline (`layout-timeline`)
* **Use for**: 3–5 sequential phases or milestones.
* **Geometry**:
  * Top-left: Strong horizontal title.
  * Center-band: Full-width `1px solid #161616` horizontal hairline.
  * For each column: bold phase name **above** the hairline; oversized light number (`01`..`04`, ~108px) **below** the hairline; 2–3 telegraphic keywords underneath (no sentences).
* **Reveal**: Title + hairline at step 0; reveal column `01` → `02` → `03` → `04` one step at a time.

## 07. Editorial Visual Band (`layout-visual-band`)
* **Use for**: Product showcase, architecture diagram, photo context, or benchmark highlight.
* **Geometry**:
  * Top 48%: Split 2 columns — bold stacked title on the left, 2–3 sharp keyword callouts or key figures on the right.
  * Bottom 48%: Full-width sharp-edged (`border-radius: 0`) panoramic image or monochrome SVG diagram.
* **Reveal**: Title + visual at step 0 (or title → visual → keyword callouts on steps 1–3).

## 08. Two Ideas / Dichotomy (`layout-two-ideas`)
* **Use for**: Comparing 2 pillars, problem vs. solution, or 2 strategic bets.
* **Geometry**:
  * Left 36%: Monumental vertical stacked title (1 word per line, left-aligned).
  * Right 58%: Two generous stacked blocks separated by open space (each block = bold short heading + 2–3 telegraphic tags/metrics).
* **Reveal**: Title at step 0; Block 1 at `data-step="1"`, Block 2 at `data-step="2"`.

## 09. Three Highlights (`layout-three-highlights`)
* **Use for**: 3 pillars, 3 benefits, or 3 takeaways.
* **Geometry**:
  * Top 68%: 3 balanced columns. Each starts with a large light index (`01`, `02`, `03`, ~104px), bold 2–4 word title, and 2–3 telegraphic keyword bullets (no prose).
  * Bottom-right: Monumental anchor title (`Trois leviers`, etc.).
* **Reveal**: Bottom-right anchor title at step 0; reveal `01`, then `02`, then `03`.

## 10. Numbered Vertical Stack (`layout-numbered-stack`)
* **Use for**: 3–4 ordered rules, principles, risks, or takeaways.
* **Geometry**:
  * Left 40%: Monumental stacked title vertically centered.
  * Right 55%: 3–4 horizontal rows; each row has a crisp `01`–`04` label on the left + bold short title + single telegraphic sub-line (≤ 5 words) on the right.
* **Reveal**: Left title at step 0; rows `01` → `04` appear sequentially (`data-step="1"`..`4`).

## 11. Key Metrics Grid (`layout-metrics`)
* **Use for**: 4 high-impact KPIs or hero figures.
* **Geometry** (clean 2×2 / 3-col non-overlapping grid):
  * Top-left: Monumental 2-line title (`Chiffres clés`) + 1 short tag (3–4 words max).
  * Top-right: Hero metric #1 (giant `Bricolage Grotesque 400`, ~148px + 2–4 word label below).
  * Bottom row (3 columns): Hero metrics #2, #3, #4 (giant ~148px figures + 2–4 word labels below).
* **Reveal**: Title at step 0; metrics reveal one by one (`data-step="1"`..`4`).

## 12. Segmented Performance Meters (`layout-meters`)
* **Use for**: 2–4 percentages, completion rates, or score breakdowns.
* **Geometry**:
  * Top-left: Strong title.
  * Main area: 2×2 grid. Each cell displays:
    * Left sub-column: 10 vertical rectangular bars (`16px × 58px`, gap `6px`), filled `#161616` for each 10% achieved and outlined `1px solid #161616` for the remainder + giant percentage (`50%`, `80%`, `30%`, `10%`) directly underneath.
    * Right sub-column: Bold short category name + 2–3 telegraphic keywords.
* **Reveal**: Title at step 0; each meter cell appears (`data-step="1"`..`4`) with its filled bars animating sequentially left-to-right (`data-reveal="meter"`).

## 13. Data Table + Monochrome Bar Chart (`layout-kpi-chart`)
* **Use for**: Monthly trends, A vs. B comparison, quantitative KPI review.
* **Geometry**:
  * Top-left: Stacked bold title + 1–2 short headline figures.
  * Top-right: Crisp `1px solid #161616` table (bold row/column headers, concise numeric cells).
  * Middle band: Full-width monochrome SVG grouped bar chart (Series A = solid `#161616`; Series B = `#F0F0F0` fill with `1.5px solid #161616` stroke; thin horizontal gridlines).
  * Bottom band: Bold KPI label bottom-left + concise source/legend bottom-right.
* **Reveal**: Title at step 0; Table (`data-step="1"`), Bar chart growing upward (`data-step="2"` `data-reveal="bar-up"`), Bottom KPI takeaway (`data-step="3"`).

## 14. Closing / Thank You (`layout-closing`)
* **Use for**: Final slide / Q&A.
* **Geometry**:
  * Top-center-right: Short Q&A prompt (`Questions ?`) + minimal contact lines (email, handle, URL).
  * Bottom-right: Oversized `Merci` (`Bricolage Grotesque 800`, ~190px) with a lighter offset word or symbol below-right (`à vous` / `?`, `Bricolage Grotesque 400`, ~110px).
  * Optional bottom-left: Minimal project/date footer.
* **Reveal**: Monumental `Merci` at step 0; contact / Q&A details at `data-step="1"`.
