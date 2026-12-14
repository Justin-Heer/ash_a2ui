// What stands between the parts of a page.

import {expect, waitFor} from "storybook/test";

import {at, basic, createSurface, deepElements, drawn, renderMessages} from "../../support/surface.js";

export default {title: "Surfaces/PageParts", parameters: {controls: {disable: true}}};

const columns = [{label: "Name", path: "name"}];
const grid = (id, more = {}) => ({id, component: "dataGrid", rows: at(`/records_${id}`), columns, rowActions: [], rowId: "id", label: "Invoices", children: [], ...more});
const rows = (...names) => names.map((name) => ({id: name, name}));
const all = (surface, selector) => deepElements(surface).filter((element) => element.matches(selector));

const page = (components, dataModel) => ({
  args: {},
  render: () => renderMessages(createSurface(components, dataModel)),
});

/** A grid that has a heading is one card, in a column of the page as anywhere else. */
export const HeadingInAColumn = {
  ...page(
    [
      {id: "root", component: "entityPage", title: "Invoices", children: ["over", "split"]},
      grid("over", {heading: "Over the columns", description: "The same grid, beside no other."}),
      {
        id: "split",
        component: "splitView",
        columns: [
          {name: "open", label: "Open", size: "half", childIds: ["gate", "open"]},
          {name: "paid", label: "Paid", size: "half", purpose: "evidence", childIds: ["paid"]},
        ],
        children: ["gate", "open", "paid"],
      },
      basic("gate", "List", {children: {componentId: "gate_body", path: "/_shown"}}),
      basic("gate_body", "Column", {children: []}),
      grid("open", {heading: "Open", description: "What waits for a decision."}),
      grid("paid", {heading: "Paid"}),
    ],
    {_shown: [], records_over: rows("INV-1"), records_open: rows("INV-2", "INV-3"), records_paid: rows("INV-4")},
  ),
  play: async ({canvasElement}) => {
    const surface = await drawn(canvasElement);
    await waitFor(() => expect(all(surface, ".grid-card")).toHaveLength(3));
    const edges = all(surface, ".grid-card").map((card) => getComputedStyle(card).borderTopWidth);
    expect(new Set(edges).size, `one frame for all: ${edges}`).toBe(1);
    expect(edges[0]).not.toBe("0px");
    const [, open, paid] = all(surface, ".grid-card").map((card) => card.getBoundingClientRect().top);
    expect(open, "a part that has left its column leaves no gap over the next").toBe(paid);
  },
};

const gated = (shown) =>
  page(
    [
      {id: "root", component: "entityPage", title: "Invoices", children: ["gate", "rest"]},
      basic("gate", "List", {children: {componentId: "gate_body", path: "/_shown"}}),
      basic("gate_body", "Column", {children: ["waiting"]}),
      grid("waiting", {heading: "Waits for you"}),
      grid("rest", {heading: "All"}),
    ],
    {_shown: shown ? [{id: "on"}] : [], records_waiting: rows("INV-1"), records_rest: rows("INV-2")},
  );

export const WithAPart = {...gated(true), play: async ({canvasElement}) => drawn(canvasElement)};

/** A part that has left the page takes its room with it. */
export const WithoutAPart = {
  ...gated(false),
  play: async ({canvasElement}) => {
    const surface = await drawn(canvasElement);
    await waitFor(() => expect(all(surface, ".grid-card")).toHaveLength(1));
    const body = all(surface, ".page-body")[0].getBoundingClientRect();
    expect(all(surface, ".grid-card")[0].getBoundingClientRect().top - body.top, "no gap is left").toBeLessThan(2);
  },
};
