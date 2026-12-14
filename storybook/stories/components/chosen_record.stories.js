import {expect, waitFor} from "storybook/test";

import {at, basic, componentMeta, deepElements, drawn, find, textOf} from "../../support/surface.js";

const RECORD = {id: "r1", title: "Moving house", reason: null};
const field = (id, label) => ({id, component: "fieldDisplay", label, value: at(`/detail/request/${id}`)});
/** What the surface holds: the record that was read, the id that is chosen and what it is called. */
const holding = (detail, value = "", label = "") => ({data: {detail: {request: detail}, context: {request: {value, label}}}});

export default {
  title: "Catalog/chosenRecord",
  ...componentMeta("chosenRecord", {
    parameters: {
      wrap: "page",
      children: [
        basic("fields", "Column", {children: ["title", "reason"]}),
        field("title", "Title"),
        field("reason", "Reason"),
      ],
    },
  }),
};

const args = {
  record: at("/detail/request"),
  chosen: at("/context/request/value"),
  name: at("/context/request/label"),
  child: "fields",
  strings: {
    none: "Choose a request to see it here.",
    unread: "What is chosen could not be read.",
    shown: "%{record} is shown.",
    unnamed: "What is chosen is shown.",
  },
};

const fields = (surface) => deepElements(surface).filter((element) => element.localName === "ash-admin-field-display");
/** The card says `words` in its live region, which is seen only without a record, and has `count` fields. */
const says = async (surface, state, words, count) => {
  await waitFor(async () => {
    const line = await find(surface, "[data-a2ui-chosen-record]");
    expect(line.getAttribute("data-a2ui-chosen-record")).toBe(state);
    expect(line.getAttribute("role")).toBe("status");
    expect(textOf(line)).toBe(words);
    expect(line.getBoundingClientRect().width > 2).toBe(count === 0);
    expect(fields(surface)).toHaveLength(count);
  });
};
const story = (parameters, ...expected) => ({
  args,
  parameters,
  play: async ({canvasElement}) => says(await drawn(canvasElement), ...expected),
});

export const NothingChosen = story(holding({}), "none", "Choose a request to see it here.", 0);
export const Unread = story(holding({}, "r1", "Moving house"), "unread", "What is chosen could not be read.", 0);
export const Narrow = story({...holding({}), width: 360}, "none", "Choose a request to see it here.", 0);
// A record without a value for a field draws it as ever.
export const Shown = story(holding(RECORD, "r1", "Moving house"), "shown", "Moving house is shown.", 2);
export const ShownWithoutAName = story(holding({...RECORD, title: null}, "r1"), "shown", "What is chosen is shown.", 2);
// A name is drawn as it is, also one that reads as a pattern of a replacement.
export const ShownWithAnOddName = story(holding(RECORD, "r1", "$& <b>%{record}</b>"), "shown", "$& <b>%{record}</b> is shown.", 2);

// The line that a screen reader listens to is the same element before, during and after.
export const ChosenAndCleared = {
  args,
  parameters: holding({}),
  play: async ({canvasElement}) => {
    const surface = await drawn(canvasElement);
    const holds = (detail, value, label) =>
      canvasElement.firstElementChild.story.feed(
        Object.entries({"/detail/request": detail, "/context/request": {value, label}}).map(([path, value]) => ({
          version: "1.0",
          updateDataModel: {surfaceId: "story", path, value},
        })),
      );
    const line = await find(surface, "[data-a2ui-chosen-record]");
    await says(surface, "none", "Choose a request to see it here.", 0);
    holds(RECORD, "r1", "Moving house");
    await says(surface, "shown", "Moving house is shown.", 2);
    holds({...RECORD, id: "r2", title: "Study leave"}, "r2", "Study leave");
    await says(surface, "shown", "Study leave is shown.", 2);
    holds({}, "", "");
    await says(surface, "none", "Choose a request to see it here.", 0);
    expect(await find(surface, "[data-a2ui-chosen-record]")).toBe(line);
  },
};
