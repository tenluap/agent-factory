---
name: retro-board
description: Design sprint retrospective boards on the pen.dev canvas — themed, illustrated, one-image boards with a warm-up, six discussion panels, scattered sticky notes, action owners, a meme wall and a team signature. Use when the user asks for a retro, retrospective, sprint debrief, post-mortem board, team reflection wall, "what went well" board, or asks to improve, theme, or fork an existing retro design.
---

# Retro boards

A retro board is **one picture a team stands in front of**, not an app. It is read at arm's length, filled with sticky notes, and argued over for 90 minutes. Every decision below follows from that.

Default output: a single top-level frame ~1900px wide, 1200–1700px tall, in the user's theme, with a warm-up, six question panels, an optional meme wall, and a sign-off. The meme wall may be its own frame underneath when it deserves room.

Read `references/themes.md` for palette/type/panel-name recipes and `references/patterns.md` for the copy-paste `execute` code.

## 1. Frame the brief before drawing

Establish, or assume confidently and state your assumptions:

| Input | Default if unstated |
| --- | --- |
| Team name | the product/company name from the prompt |
| Sprint number + date | `Sprint 47`, today's date |
| Headcount | 9 |
| Board type | the six-panel retro (§4) |
| Theme | invented from the subject of their message |
| Filled or empty | **filled** with example notes they can edit or drag |

Two questions worth asking before a long build: *is this a filled example or a blank template to drag notes into?* and *which theme direction* (offer three from `themes.md`). They are different products: a template has empty notes, a drop instruction and a stash of blank notes; a filled example has real content and a meme wall.

## 2. Anatomy of the board (1900px reference layout)

Build bands in this order, one `execute` call each, and screenshot after each band.

| Band | Height | Content |
| --- | --- | --- |
| File strip | 30–34 | mono/typewriter: `FILE 047 / EYES ONLY / DO NOT DUPLICATE` left, bureau + page right, dark ground |
| Banner | 160–180 | stamp (rotated, left) · title (display, 72–78) + subtitle (typewriter 14) · case number block (right) |
| Warm-up strip | 72–140 | icebreaker: chip `00`, one line of rules, 5–6 codename/option cards |
| Panel grid | 2 × ~300 | 3 columns × 2 rows, gap 16, padding 28 |
| Meme wall | 260–420 | title block + 6 exhibits, or its own frame |
| Tape band | 12–16 | diagonal stripes, full bleed, between panels and meme wall |
| Footer strip | 34 | `DEBRIEFED <date> · SIGNED ______` left, `END OF RECORD` right |

Widths: outer 1900, padding 28 → content 1844; three panels with two 16px gaps → **604 each**; panel padding 18 → **note field 568**. Keep a fixed 2px border on panels and 1.5px on cards; the board reads as a printed document when the rules are consistent.

## 3. Theme system

Four colour roles, no more:

1. **Ground** — aged paper (`#EFE4CC`, `#F4EBD7`) or dark (`#14252C`). Boards live on paper; the canvas colour is not yours.
2. **Ink** — near-black with a tint of the accent (`#14252C`, `#1B2B33`).
3. **Hot accent** — one saturated colour used sparsely: stamps, rules, chips, tape (`#C8462F`).
4. **Panel hues × 6** — one per question, used three ways: 2px panel border, section chip, pale panel fill (`#E7F1EC`), icon ring.

Type roles, never mixed:

- **Display** — `Anton` for titles and panel names, 30–78px, tracking ~0.5.
- **Labels/stamps** — `Special Elite` (or `Courier Prime`) at 8–12px, tracking 1.2–2.5, all caps. This is what makes it feel issued by an organisation.
- **Body** — the panel subtitles and any real prose, `Archivo` 12–14.

The theme renames the **questions**, never the answers. A spy retro still says "what slowed us down"; it calls the panel *The Long Stakeout*.

## 4. The six panels

Canonical set (works for most teams): what went well · what did not go to plan · what did we learn · what slowed us down · what will we do next · who made a difference.

Alternates by retro type:

- **Start / Stop / Continue** — three wide columns, no meme wall unless asked.
- **4Ls** — Liked, Learned, Lacked, Longed for.
- **Sailboat** — Wind, Anchors, Rocks, Island (map-shaped, not a grid).
- **Mad / Sad / Glad** — plus a "what we will do" band beneath.
- **Team health** — six dimensions with 1–5 meters instead of notes.

Panel anatomy, top to bottom:

1. `chip row` — numbered chip in the panel hue (`01`) + a themed micro-label (`EVIDENCE`, `INCIDENT`, `FINDINGS`, `DELAYS`, `ORDERS`, `CREDIT`).
2. `title` — display 33, ink, all caps, one or two words (`CLEAN COVER`).
3. `subtitle` — typewriter 12.5 in the panel hue, the actual question (`What went well?`).
4. `icon seal` — 64px ring, 1.5px stroke in the hue, pale fill, lucide icon 30. Top right, opposite the title.
5. `note field` — `layout: "none"`, height 200, notes scattered absolutely (§5).
6. `slot card` — bottom right: label + stacked sheets, the "where this goes next" tab (`EVIDENCE`, `DEAD ENDS`, `INTEL`, `STAKEOUT`, `ORDERS`, `THANKS`).
7. optional `legend` — one panel may carry `action / owner / due date` at y≈168.

## 5. Sticky notes

- Size 150×56 to 160×58, `cornerRadius: 1`, padding `[6,7]`, outer shadow `0,1,3,#14252426`.
- Text: typewriter 9.5–10, `lineHeight 1.35`, `textGrowth: "fixed-width"`, width `fill_container`. Typewriter makes 40 characters feel like handwriting.
- Colours per panel: one kraft (`#F2E0B6`), one white (`#FFFDF5`), one pale tint of the hue. Never six colours in one panel.
- Scatter in a loose 4-column grid with rotation ±1.8°: `x ∈ {0, 6, 160, 300}`, `y ∈ {0, 70}`, with ±4px jitter. Overlap of 2–4px looks taped down; perfect alignment looks like a table.
- 4–5 notes per panel. Leave at least a third of the field empty — that is the space the team fills in the meeting.
- Content: one sentence, concrete, no jargon, something a person could argue with (`The GPU diversion surfaced six weeks late.`, not `Communication issues`).

## 6. Warm-up (the icebreaker)

One mechanic, five minutes, no confessional material. Place it as band `00` above the panels so the room starts there.

Working mechanics:

- **Codename draw** — five issued codenames plus a blank sixth; each person says their codename and one small win. (`GREY HERON`, `PAPER LANTERN`, `COLD KETTLE`.)
- **One object** — "the object on your desk that would betray you".
- **Two truths and a risk** — three statements, the room guesses which is the risk.
- **The meter** — rate the sprint in espresso shots, then say why.

Tags: 186px wide, code line 7.5px typewriter above a 15px display name, border 1.5, alternating rotation ±1.5, one blank card in the hot accent.

## 7. Meme wall

Six exhibits in a row: image frame 186 tall, caption bar with an exhibit code (`EXHIBIT A`) and one deadpan line. Use `Generate("stock", nodeId, query)` per exhibit — `cat looking suspicious`, `man in trench coat sunglasses`, `burning documents`, `security camera`, `graphics card`, `typewriter desk` all resolve well. Generation is async: screenshot after the next call, never immediately.

Rules: the caption carries the joke, the image carries the evidence; no logos, no brand chrome, redact names. If stock is weak for a slot, change the caption to fit the photo rather than fighting the query.

## 8. Sign-off

A **signature block** the team can reuse: script name (Alex Brush, 74–82) over a hot rule, a monogram seal (`TN` in display inside a double ring), a rotated rubber stamp, and `SIGNED ______` with the sprint and date. Keep it a separate top-level frame so it can be dropped on any board.

## 9. Build order

1. `SetVariables` for ground/ink/hot/hues + the three fonts.
2. Outer frame, file strip, banner → screenshot.
3. Warm-up strip → screenshot.
4. Panels in two rows (one loop over a data array) → screenshot one panel at a time.
5. Tape band, meme wall, footer → screenshot.
6. Signature frame, then placement: top-level frames at `x=0` stacked with 96px gaps, or new boards 120px to the right of the last one (`FindEmptySpace` with `nodeId` + `direction: "right"`).
7. Run the checks in §11.

## 10. Level-up moves (go beyond the first version)

- **Make the notes real objects.** Fixed sizes + absolute positions mean every note is a draggable card; keep them as individual frames, never a screenshot of notes.
- **Add an agenda strip.** Five timestamps in the banner right (`00:00 warm-up · 00:05 review · 00:45 themes · 01:15 actions`). Instantly more professional.
- **Give actions a table.** Owner (a person, not a team), due date, and status chip — one row per commitment, under the panels.
- **Name a "the one thing".** A single large callout in the theme's voice: *the decision that changes the next sprint*.
- **Add evidence.** 2–3 sprint numbers (cards written, votes, incidents) as a metric strip rather than a card grid.
- **Quote the room.** One verbatim quote per row of panels, set in the display face at 18px, indented like a pull-quote.
- **Print thinking.** 28px outer margins, one board per page, and export `pdf` at the end so it can be printed and taped to a wall.
- **Series, not one-offs.** Same skeleton, new theme each sprint (`Sprint 48: the heist`). Teams recognise the board in two seconds.
- **Ship the template too.** Empty notes + a note stash bar + `drag a note` chip, so the team fills it live instead of editing your example.
- **Two-frame structure.** Board frame (the working document) plus a meme/signature frame (the fun) keeps a 90-minute artifact readable.

## 11. Quality gate

Run these before saying it is done:

```js
// 1. clipped / collapsed nodes
Get(frameId,(n,c)=>{if(c.problems&&!/Stripe|Stamp/.test(n.name))Print("CLIP",n.name,c.problems)})
// 2. sticky note text overflow
Get(frameId,(n,c)=>{if(n.name==="Note Text"&&c.parentCtx){const b=c.bounds,p=c.parentCtx.bounds;if(b.height>p.height-10)Print("TIGHT",n.content)}})
// 3. top-level placement
Print(Get(document,(n,c)=>c.depth===0?n.name+" @"+Math.round(c.bounds.x)+","+Math.round(c.bounds.y):undefined).filter(Boolean).join(" | "))
```

Then look at it:

- Screenshot the **whole board** once (composition, colour rhythm) and **one panel** (type, notes, borders). Never trust numbers for typography.
- At 40% zoom the six panel titles must still read. If a subtitle disappears, it is decoration — cut it.
- Every hot-accent element should be countable on one hand. If not, remove accents.
- Ground/paste contrast: typewriter 9.5 on kraft is the floor; nothing lighter.
- The surface must contain **no app chrome** (nav, tabs, buttons, vote pills) unless explicitly requested.

## Schema traps that cost the most time

| Symptom | Cause / fix |
| --- | --- |
| Content stacked sideways | frames default to `layout: "horizontal"` — set `vertical` explicitly |
| Collapsed or circular sizing warning | `fill_container` inside a `fit_content` parent; fix the parent or use numbers |
| Warning on a hidden tab/underline | `enabled: false` nodes leave layout; give them fixed widths |
| `alignItems: "fill"` error | only `start`, `center`, `end` exist |
| `margin` / `%` rejected | no margin, no percentages — use padding and fixed px |
| 1–2px "partially clipped" on rotated notes | rotation grows bounds; inset notes by 2–3px |
| Icon silently missing | some lucide names differ: `triangle-alert`, `hourglass`, `scan-line` (not `alert-triangle`, `clock`, `fingerprint`) — read the warnings block |
| Diagonal tape | rotated rects of height 2× band height inside a `clip: true` frame, step 30px |
| Invisible text | every text node needs `fill` |

## Do not

- Wrap every note, label and number in its own card.
- Use emoji as iconography in the panel heads; use lucide icons. (Emoji is fine in meme captions.)
- Hand-draw illustrations, logos or mascots with paths — use `Generate` `svg`/`stock`, or a lucide icon in a ring.
- Mix two display faces, or three accents, or more than one density.
- Fill every panel edge to edge: the empty space is the affordance.
