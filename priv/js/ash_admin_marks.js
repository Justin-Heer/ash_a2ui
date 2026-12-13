/**
 * The mark of a value (catalog 3.62, `AshA2ui.Mark`): whether what is shown is a fact, a
 * suggestion or not known. fieldDisplay and dataGrid draw it round the value.
 *
 * Each mark has an outline or a pattern of its own, in one ink, so they differ without
 * colour, in forced colours and on paper. A theme sets the ink, the ground and the width of
 * the line, and no more: a mark's shape is what it means.
 *
 * Hatching means unknown and nothing else. A mark is flat and square, and has no hover and
 * no pointer, so that it is never taken for a button.
 *
 * Tokens: `--ash-admin-mark-ink`, `--ash-admin-mark-ground`, `--ash-admin-mark-width`.
 */

/** Every mark and its English word, for a payload that brings none. */
const WORDS = {
  proposed: "Proposed",
  observed: "Observed",
  admitted: "Admitted",
  authorized: "Authorized",
  unknown: "Unknown",
  stale: "Stale",
};

const isText = (value) => typeof value === "string" && value !== "";

/**
 * The mark to draw for what a record carries (`{mark, label}`): anything that is not one of
 * the marks is unknown, under that name and not under the one it came with.
 */
export function markEntry(value) {
  const known = value && typeof value === "object" && isText(value.mark) && Object.hasOwn(WORDS, value.mark);
  if (!known) return {mark: "unknown", label: WORDS.unknown};
  return {mark: value.mark, label: isText(value.label) ? value.label : WORDS[value.mark]};
}

export function valueMarks({html, css, nothing}) {
  // Drawn, not written: most faces have no sign for these, and the one that stands in for
  // it has another size on every machine. Admitted and authorized are told by their outline.
  const GLYPHS = {
    proposed: "M3 13l.7-2.9 7-7 2.2 2.2-7 7Z",
    observed: "M2.4 8a5.6 5.6 0 1 0 11.2 0 5.6 5.6 0 1 0-11.2 0M6.6 8a1.4 1.4 0 1 0 2.8 0 1.4 1.4 0 1 0-2.8 0",
    unknown: "M5.2 5.9C5.2 4.2 6.4 3.1 8 3.1s2.8 1 2.8 2.5c0 1.9-2.7 2.1-2.7 4.3M8.1 12.6v.2",
    stale: "M2.4 8a5.6 5.6 0 1 0 11.2 0 5.6 5.6 0 1 0-11.2 0M8 4.6V8l2.6 1.6",
  };

  const styles = css`
    .am-mark {
      --mark-ink: var(--ash-admin-mark-ink, var(--am-text-muted));
      --mark-ground: var(--ash-admin-mark-ground, var(--am-surface));
      --mark-width: var(--ash-admin-mark-width, 1.5px);
      --mark-across: linear-gradient(var(--mark-ink), var(--mark-ink));
      --mark-arm: 0.625rem;
      box-sizing: border-box;
      display: inline-block;
      max-width: 100%;
      padding: var(--am-space-2xs) var(--am-space-s);
      border: var(--mark-width) solid var(--mark-ink);
      background-color: var(--mark-ground);
      background-repeat: no-repeat;
      background-origin: border-box;
      background-clip: border-box;
      color: var(--am-text);
      vertical-align: middle;
      overflow-wrap: anywhere;
      /* A browser leaves grounds out of a printed page unless told. */
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }
    .am-mark[data-mark="proposed"] {
      border-style: dashed;
    }
    .am-mark[data-mark="stale"] {
      border-style: dotted;
    }
    /* Corner brackets: seen, and not closed. It has no border at all, since
     * forced colours draw a transparent one, and that would be a box. */
    .am-mark[data-mark="observed"] {
      border: 0;
      padding: calc(var(--am-space-2xs) + var(--mark-width)) calc(var(--am-space-s) + var(--mark-width));
      background-color: transparent;
      background-image: var(--mark-across), var(--mark-across), var(--mark-across), var(--mark-across),
        var(--mark-across), var(--mark-across), var(--mark-across), var(--mark-across);
      background-size:
        var(--mark-arm) var(--mark-width), var(--mark-width) var(--mark-arm),
        var(--mark-arm) var(--mark-width), var(--mark-width) var(--mark-arm),
        var(--mark-arm) var(--mark-width), var(--mark-width) var(--mark-arm),
        var(--mark-arm) var(--mark-width), var(--mark-width) var(--mark-arm);
      background-position: top left, top left, top right, top right, bottom left, bottom left, bottom right,
        bottom right;
    }
    /* The notch is a corner of solid ink. */
    .am-mark[data-mark="authorized"] {
      --mark-notch: 0.875rem;
      background-image: linear-gradient(to bottom left, var(--mark-ink) 50%, transparent calc(50% + 0.5px));
      background-size: var(--mark-notch) var(--mark-notch);
      background-position: top right;
    }
    .am-mark[data-mark="authorized"] .am-mark-name {
      padding-right: 0.625rem;
    }
    /* Hatching, with a strip of it that the words never cover. At its end a value is as far from the edge as in
     * any other mark, so that the figures of a column stay under each other. */
    .am-mark[data-mark="unknown"] {
      padding-left: 1.25rem;
      padding-right: calc(var(--am-space-s) - var(--am-space-xs));
      background-image: repeating-linear-gradient(135deg, var(--mark-ink) 0 1px, transparent 1px 6px);
    }
    .am-mark-chip {
      display: block;
    }
    .am-mark[data-mark="unknown"] .am-mark-chip {
      padding: 0 var(--am-space-xs);
      background: var(--mark-ground);
    }
    .am-mark-name {
      display: inline-flex;
      vertical-align: top;
      align-items: center;
      gap: var(--am-space-2xs);
      color: var(--mark-ink);
      font-family: var(--am-font-label);
      font-size: max(0.75rem, 12px);
      font-weight: var(--am-font-weight-semibold);
      line-height: 1.4;
    }
    .am-mark-glyph {
      flex: none;
      width: 0.875rem;
      height: 0.875rem;
      fill: none;
      stroke: currentColor;
      stroke-width: 1.6;
      stroke-linecap: round;
      stroke-linejoin: round;
    }
    .am-mark-value {
      display: block;
      min-width: 0;
    }
    /* One line: the sign and the value. The word is the box's name and tooltip. */
    .am-mark[data-inline] {
      padding-block: 0;
      /* The line sits in the cell's padding, so that the row is not higher for it. */
      margin-block: calc(-1 * var(--mark-width));
    }
    .am-mark[data-inline][data-mark="authorized"] {
      --mark-notch: 0.5rem;
    }
    .am-mark[data-inline] .am-mark-name {
      padding-right: 0;
    }
    .am-mark[data-inline] .am-mark-chip {
      display: flex;
      align-items: center;
      gap: var(--am-space-2xs);
    }
    /* An edited value is a control inside its mark: it has no outline of its own there,
     * which would read as a second mark, and its words say that they can be pressed. */
    .am-mark .field-edit,
    .am-mark .field-edit:hover {
      border-color: transparent;
      text-decoration: underline 1px;
      text-underline-offset: 0.2em;
    }
    .am-mark .field-edit:hover {
      text-decoration-thickness: 2px;
    }
    .am-mark .field-edit:focus-visible {
      outline: 2px solid var(--am-focus);
      outline-offset: 2px;
    }
    /* Forced colours leave every gradient out, and three of the shapes are made of them. The
     * mark draws itself in the reader's own two colours, and what it holds is forced as ever. */
    @media (forced-colors: active) {
      :host .am-mark {
        --mark-ink: CanvasText;
        --mark-ground: Canvas;
        forced-color-adjust: none;
        color: CanvasText;
      }
      :host .am-mark-value {
        forced-color-adjust: auto;
      }
    }
  `;

  /** `content` with its mark round it; `inline` is the form for a dense row. */
  const renderMark = (entry, content, {inline = false} = {}) => {
    const glyph = GLYPHS[entry.mark];
    return html`<span class="am-mark" data-mark=${entry.mark} ?data-inline=${inline} title=${inline ? entry.label : nothing}
      ><span class="am-mark-chip"
        ><span class="am-mark-name"
          >${glyph
            ? html`<svg class="am-mark-glyph" viewBox="0 0 16 16" aria-hidden="true"><path d=${glyph}></path></svg>`
            : nothing}<span class=${inline ? "sr-only" : "am-mark-word"}>${entry.label}</span></span
        ><span class="sr-only">: </span><span class="am-mark-value">${content}</span></span
      ></span
    >`;
  };

  return {styles, renderMark};
}
