// Admin catalog 3.76: what is drawn of the sign of a value, and of the sign that a mark's words say. How it looks is in
// storybook/stories/surfaces/signs.stories.js.

import test from "node:test";
import assert from "node:assert/strict";

import {markEntry, signEntry} from "../../priv/js/ash_admin_marks.js";

const UNKNOWN = {sign: "unknown", label: "Not known", own: false};

test("a yes and a no are drawn with their words, and nothing is where there is no value", () => {
  assert.deepEqual(signEntry({sign: "yes", label: "Oui", own: true}), {sign: "yes", label: "Oui", own: true});
  assert.deepEqual(signEntry({sign: "no", label: ""}), {sign: "no", label: "No", own: false});
  assert.equal(signEntry({sign: "none", label: "", own: true}), null);
});

test("anything else is not known, and never a no", () => {
  for (const sent of [undefined, null, false, "no", 0, [], {}, {sign: false, label: "No"}, {sign: "nope", label: "No"}, {sign: "toString", own: true}])
    assert.deepEqual(signEntry(sent), UNKNOWN);
  assert.equal(signEntry({sign: "unknown", label: "Inconnu"}).label, "Inconnu");
});

test("a mark keeps the sign that its words say, and a mark that cannot be read has none", () => {
  assert.deepEqual(markEntry({mark: "admitted", label: "Rejected", sign: "no"}), {mark: "admitted", label: "Rejected", sign: "no"});
  for (const sent of [{mark: "verified", label: "Confirmed", sign: "yes"}, {mark: "admitted", evidence: "stale", label: "Confirmed", sign: "yes"}])
    assert.deepEqual(markEntry(sent), {mark: "unknown", label: "Unknown"});
  // Without its words there is nothing that the sign is of.
  assert.deepEqual(markEntry({mark: "admitted", label: "", sign: "yes"}), {mark: "admitted", label: "Admitted"});
  assert.deepEqual(markEntry({mark: "admitted", label: "Confirmed", sign: "maybe"}), {mark: "admitted", label: "Confirmed"});
});
