// Every button a surface draws for an action, in both catalogs and in each of its states: the three emphases, each as
// it is and with the tone of an action that refuses, removes or stops (`tone :danger`).

import {expect, fn, waitFor} from "storybook/test";

import {ashAction, at, basic, createSurface, deepElements, drawn, find, renderMessages, textOf} from "../../support/surface.js";
import {contrastOf, faceOf, hold, inkColor, isRed} from "../../support/states.js";

const DANGER = {"@metadata": {extensions: {ash_a2ui: {tone: "danger"}}}};

/** A basic Button over its Text, as the encoder writes one. */
const button = (id, label, {variant, danger} = {}) => [
  basic(id, "Button", {child: `${id}_text`, action: ashAction(id), ...(variant ? {variant} : {}), ...(danger ? DANGER : {})}),
  basic(`${id}_text`, "Text", {text: label}),
];

const BASIC_BUTTONS = [
  button("save_button", "Save", {variant: "primary"}),
  button("reject_button", "Reject", {variant: "primary", danger: true}),
  button("preview_button", "Preview"),
  button("withdraw_button", "Withdraw", {danger: true}),
  button("later_button", "Later", {variant: "borderless"}),
  button("leave_button", "Leave", {variant: "borderless", danger: true}),
  // The ids of row actions, which the merged catalog draws in its quiet tier.
  button("row_action_assign_button", "Assign"),
  button("row_action_strike_button", "Strike", {danger: true}),
  button("row_action_strike_confirm_button", "Confirm", {variant: "primary", danger: true}),
];

const rowAction = (label, name, extra = {}) => ({
  label,
  action: "invoke",
  context: {action: name, recordId: at("id"), component: "cases"},
  ...extra,
});

const headerAction = (name, label, variant, extra = {}) => ({
  name,
  label,
  variant,
  action: {label, action: "page_action", context: {action: name, recordId: at("/detail/case/id")}},
  ...extra,
});

const link = (name, label, variant, extra = {}) => ({name, label, variant, href: "#next", ...extra});

const HEADER = {
  context: "case",
  path: "/detail/case",
  title: "title",
  breadcrumb: [],
  tags: [],
  meta: [],
  actions: [
    headerAction("approve", "Approve", "primary"),
    headerAction("reject", "Reject", "primary", {tone: "danger"}),
    headerAction("assign", "Assign", "secondary"),
    headerAction("withdraw", "Withdraw", "secondary", {tone: "danger"}),
    headerAction("watch", "Watch", "quiet"),
    headerAction("leave", "Leave", "quiet", {tone: "danger"}),
  ],
};

const board = () =>
  createSurface(
    [
      {id: "root", component: "entityPage", title: "Case", header: HEADER, children: ["grid", "basic", "steps"]},
      {
        id: "grid",
        component: "dataGrid",
        label: "Cases",
        rows: at("/records"),
        rowId: "id",
        columns: [{label: "Case", path: "title"}],
        actionsLabel: "Actions",
        rowActions: [rowAction("Assign", "assign"), rowAction("Reject", "reject", {tone: "danger"})],
        children: [],
      },
      basic("basic", "Row", {children: BASIC_BUTTONS.map(([own]) => own.id)}),
      ...BASIC_BUTTONS.flat(),
      {
        id: "steps",
        component: "stepBar",
        label: "Step actions",
        actions: [
          link("draft", "Keep as draft", "secondary"),
          link("stop", "Stop here", "secondary", {tone: "danger"}),
          link("next", "Continue", "primary"),
          link("refuse", "Refuse", "primary", {tone: "danger"}),
        ],
      },
    ],
    {records: [{id: "case-1042", title: "Annual review"}], detail: {case: {id: "case-1042", title: "Annual review"}}},
  );

/** The words of the buttons that refuse, remove or stop. Every other button of the board does not. */
const REFUSALS = ["Reject", "Withdraw", "Leave", "Strike", "Confirm", "Stop here ›", "Refuse ›"];
// The grid has its row actions twice, in the table and on the cards of a narrow page, and shows one of the two.
const controls = (surface) =>
  deepElements(surface).filter((element) => element.matches("button, a.am-btn") && element.getClientRects().length > 0);
const labelled = (surface, label) => controls(surface).filter((element) => textOf(element) === label);

/** Red where the action refuses: in the face of a filled button, in the words of any other. */
const red = (element) => isRed(faceOf(element)) || isRed(inkColor(element));

const meta = {
  title: "Surfaces/Buttons",
  args: {onAction: fn()},
  argTypes: {onAction: {table: {disable: true}}},
  render: ({onAction}) => renderMessages(board(), {onAction}),
};
export default meta;

/** Draws the board with every button held in `state`, and reads each one. */
const inState = (state) => ({
  play: async ({canvasElement}) => {
    const surface = await drawn(canvasElement);
    const buttons = controls(surface);
    expect(buttons.length).toBe(21);
    for (const element of buttons) hold(element, state);
    for (const element of buttons) {
      const name = `${textOf(element)} (${element.className})`;
      expect(red(element), `${name}, ${inkColor(element)} on ${faceOf(element)}, is red`).toBe(REFUSALS.includes(textOf(element)));
      // WCAG asks nothing of a disabled control's words.
      if (state !== "disabled") expect(contrastOf(element), `${name} on ${faceOf(element)}`).toBeGreaterThanOrEqual(4.5);
    }
  },
});

export const Rest = inState("rest");
export const Hovered = inState("hover");
export const Pressed = inState("active");
export const Focused = inState("focus");
export const Disabled = inState("disabled");

/** The tone is colour: the action goes out on the click, with no dialog, and the button is busy until the answer. */
export const Busy = {
  play: async ({canvasElement, args}) => {
    const surface = await drawn(canvasElement);
    const reject = await find(surface, '[data-a2ui-action="reject"][class="row-action"] button');
    reject.click();
    await waitFor(() => expect(args.onAction).toHaveBeenCalledTimes(1));
    expect(args.onAction.mock.calls[0][0]).toEqual({
      name: "invoke",
      context: {action: "reject", recordId: "case-1042", component: "cases"},
    });
    expect(deepElements(surface).find((element) => element.matches("ash-admin-confirm-dialog"))?.open ?? false).toBe(false);
    await waitFor(() => expect(reject).toHaveAttribute("aria-busy", "true"));
    expect(red(reject)).toBe(true);

    const withdraw = await find(surface, '[data-a2ui-action="withdraw"] button');
    withdraw.click();
    await waitFor(() => expect(withdraw).toHaveAttribute("aria-busy", "true"));
    expect(red(withdraw)).toBe(true);
  },
};

export const Narrow = {
  ...Rest,
  render: ({onAction}) => renderMessages(board(), {onAction, width: 360}),
};

const RAISED = {
  "--ash-admin-button-background": "light-dark(#fffbeb, #292524)",
  "--ash-admin-button-border": "light-dark(#292524, #d6d3d1)",
  "--ash-admin-button-border-width": "2px",
  "--ash-admin-button-radius": "2px",
  "--ash-admin-button-shadow": "0 3px 0 0 rgb(120 113 108)",
  "--ash-admin-button-press-shadow": "0 1px 0 0 rgb(120 113 108)",
  "--ash-admin-button-press-transform": "translateY(2px)",
  "--ash-admin-button-disabled-shadow": "none",
  "--ash-admin-button-quiet-border": "light-dark(#292524, #d6d3d1)",
  "--ash-admin-button-quiet-shadow": "0 2px 0 0 rgb(120 113 108)",
  "--ash-admin-button-quiet-press-transform": "translateY(1px)",
  "--a2ui-button-box-shadow": "0 3px 0 0 rgb(120 113 108)",
  "--a2ui-button-press-transform": "translateY(2px)",
  "--a2ui-button-quiet-box-shadow": "0 2px 0 0 rgb(120 113 108)",
  "--a2ui-button-quiet-press-transform": "translateY(1px)",
  "--a2ui-button-disabled-box-shadow": "none",
  // One red under white and another on the page, which no single red does on a dark one.
  "--ash-admin-destructive": "#b91c1c",
  "--ash-admin-destructive-hover": "#991b1b",
  "--ash-admin-on-destructive": "#ffffff",
  "--ash-admin-destructive-text": "light-dark(#b91c1c, #fca5a5)",
  "--a2ui-button-danger-background": "#b91c1c",
  "--a2ui-button-danger-color": "#ffffff",
  "--a2ui-button-danger-text": "light-dark(#b91c1c, #fca5a5)",
};

/** The same board with a theme's own face, edge, corner, raise and press. The tokens reach every button. */
const themed = (state) => ({
  render: ({onAction}) => {
    const host = renderMessages(board(), {onAction});
    for (const [name, value] of Object.entries(RAISED)) host.style.setProperty(name, value);
    return host;
  },
  play: async ({canvasElement}) => {
    await inState(state).play({canvasElement});
    const surface = canvasElement.querySelector("a2ui-surface");
    for (const element of controls(surface)) {
      const {boxShadow, transform} = getComputedStyle(element);
      const name = `${textOf(element)} (${element.className})`;
      // A borderless basic Button is a link in a button's clothes: it has no box to raise.
      const boxed = !element.matches(".borderless");
      expect(boxShadow !== "none", `${name} is raised`).toBe(boxed && state === "rest");
      if (state === "disabled") expect(transform, name).toBe("none");
    }
    const style = (label) => getComputedStyle(labelled(surface, label)[0]);
    expect(style("Approve").borderRadius).toBe("2px");
    expect(style("Withdraw").borderTopWidth).toBe("2px");
  },
});

export const ThemedRest = themed("rest");
export const ThemedDisabled = themed("disabled");

/** A press moves every button the theme raised. */
export const ThemedPressed = {
  ...ThemedRest,
  play: async ({canvasElement}) => {
    await inState("active").play({canvasElement});
    for (const element of controls(canvasElement.querySelector("a2ui-surface")).filter((one) => !one.matches(".borderless"))) {
      expect(getComputedStyle(element).transform, `${textOf(element)} (${element.className})`).not.toBe("none");
    }
  },
};

/** Without a theme's button tokens the buttons are the flat ones they were: no raise, no press, the one-pixel line. */
export const Defaults = {
  render: ({onAction}) => {
    const host = renderMessages(board(), {onAction});
    // Whatever theme the page has, its button tokens are taken away here. Its reds stay: they are chosen for its page.
    const shape = Object.keys(RAISED).filter((name) => !/destructive|danger/.test(name));
    for (const name of shape) host.style.setProperty(name, "initial");
    host.style.setProperty("--ash-admin-radius-m", "5px");
    return host;
  },
  play: async ({canvasElement}) => {
    const surface = await drawn(canvasElement);
    for (const element of controls(surface)) hold(element, "active");
    const look = (label) => {
      const {boxShadow, transform, borderTopWidth, borderRadius} = getComputedStyle(labelled(surface, label)[0]);
      return {boxShadow, transform, borderTopWidth, borderRadius};
    };
    const flat = {boxShadow: "none", transform: "none", borderTopWidth: "1px", borderRadius: "5px"};
    for (const label of ["Approve", "Reject", "Watch", "Leave"]) expect(look(label), label).toEqual(flat);
    // The basic catalog's quiet tier, beside a filled button whose press takes its raise away.
    const strike = getComputedStyle(labelled(surface, "Strike")[0]);
    expect([strike.boxShadow, strike.transform]).toEqual(["none", "none"]);
  },
};
