---
name: swiss-editorial-slides
description: >-
  Creates distinctive minimalist Swiss-editorial slide decks (monochrome #F0F0F0 / #161616 / #C2C2C2,
  Bricolage Grotesque + Heebo typography, asymmetric layouts) with zero prose sentences (keywords,
  metrics, and visuals only) and progressive step-by-step reveals. Use whenever the user asks to
  create, design, or structure slides, a presentation, a deck, a pitch, or un diaporama / des diapos.
---

# Swiss Editorial Slides

Create striking, ultra-clean presentations inspired by Swiss typographic design: strict monochrome contrast, monumental typography, generous negative space, **zero written sentences**, and **progressive step-by-step reveals**.

## Non-Negotiable Rules

### 1. Visual Identity (Strict Monochrome Swiss System)
* **Palette (exact tokens — never introduce random accent colors, gradients, or drop shadows)**:
  * Canvas / Background: `#F0F0F0` (matte light gray paper, never pure `#FFFFFF`)
  * Primary Ink / Structure: `#161616` (deep carbon black for text, rules, filled bars, Gantt blocks)
  * Secondary / Muted: `#C2C2C2` (subtle dividers, inactive states, secondary captions)
* **Typography (Google Fonts)**:
  * Display / Titles / Big Numbers: **`Bricolage Grotesque`** (`400` Regular for prefixes & monumental numbers `01`, `50%`, `98°`; `700`/`800` Bold/ExtraBold for massive anchor titles).
  * Body / Labels / Tables: **`Heebo`** (`400` Regular, `500` Medium, `700` Bold).
  * Tight display tracking (`letter-spacing: -0.03em`, `line-height: 0.94`).
  * **Never break a single word across lines** (`hyphens: none; word-break: normal; overflow-wrap: normal`). Scale font size down if a word is too wide for its slot.
* **Geometry**: Sharp edges (`border-radius: 0`), crisp `1px solid #161616` hairlines, zero `box-shadow`, 40–50% open `#F0F0F0` whitespace on every slide.
* **Anti-Monotony**: Never repeat the same layout archetype on two consecutive slides. Vary the title anchor (bottom-left, top-left, bottom-right, vertical left stack).

### 2. Content Rule: ZERO Prose Sentences
* **Strictly forbid full written sentences and paragraphs.** Never write Subject + conjugated Verb + Complement prose blocks.
* Use ONLY:
  * Short noun phrases (2–5 words max)
  * Keywords and high-impact pairs (`Problème → Levier`, `Avant / Après`)
  * Hero numbers + 2–4 word micro-labels
  * Visual data: segmented 10-block meters, crisp tables, monochrome bar charts, Gantt grids, timelines
* **Word budget**: target **5 to 25 words per slide** (excluding compact table/Gantt cells).
* Put any spoken explanation or context inside **presenter notes** (`<aside class="notes">`), never on the visible slide.

### 3. Progressive Reveal Rule (Step-by-Step Disclosure)
* **Never dump all information on a slide at once.** Any slide with 2+ points, steps, metrics, meters, Gantt bars, or data blocks MUST reveal elements progressively on advance (`→`, `Space`, click).
* **Initial slide state**: On entering a slide, show only the primary anchor (title, and optionally an empty structural axis/grid). Reveal content sequentially (`data-step="1"`, `data-step="2"`, ...).
* **Motion style**: Architectural and restrained — crisp fade + subtle lift (`translateY(12px) → 0`, `280ms cubic-bezier(0.22, 1, 0.36, 1)`), directional bar reveal (`scaleX`/`scaleY`), or staggered 10-block meter fill. Never use bouncy, spinning, or gimmicky transitions.
* **Print / PDF safety**: All fragments must automatically become visible in `@media print` so PDF export contains every slide complete.

## Workflow

1. **Plan the narrative rhythm first**:
   * Map the user's topic into a sequence of slides (typically 8–15 slides unless specified).
   * Assign a distinct layout archetype from [layouts-catalog.md](./references/layouts-catalog.md) to each slide (no back-to-back repeats).
   * Distill every slide down to pure keywords/metrics and define its reveal steps (`step 1 → step 2 → ...`).
2. **Choose output format**:
   * **Default — Interactive Self-Contained HTML Deck**: Copy and adapt [starter-deck.html](./templates/starter-deck.html). It provides the exact 16:9 scaled stage (`1600×900`), Google Fonts, all 14 layout archetypes, keyboard/click fragment engine, presenter notes (`N`), grid overview (`G`), reveal-all (`A`), fullscreen (`F`), and clean 16:9 PDF print styles.
   * **Only if the user explicitly asks for `.pptx`**: Read [pptx-animations.md](./references/pptx-animations.md) and generate a `.pptx` using `python-pptx` with the exact `#F0F0F0` / `#161616` / `#C2C2C2` palette, `Bricolage Grotesque` + `Heebo`, zero-overlap geometry, and native PowerPoint on-click `Appear`/`Fade` XML animations.
3. **Self-Verify Before Finishing**:
   * **Prose audit**: Scan every visible text node. If any text reads like a full sentence or exceeds ~6 words per bullet/label, cut it down to sharp keywords and move extra detail to presenter notes.
   * **Progressive reveal audit**: Verify every multi-item slide has logical `data-step` progression (not everything visible at step 0, and not absurdly fragmented word-by-word).
   * **Visual & overflow audit**: Ensure no word splits awkwardly, no elements collide (especially in Key Metrics and Gantt), and the 16:9 canvas renders cleanly. When building HTML decks, verify in a headless check or advise opening the `.html` file directly in the browser.
