# 0025. A world is part of the address, and one that cannot be read is refused

- Status: proposed
- Date: 2026-12-12
- Builds on: [0006](0006-the-js-elixir-boundary.md) (the server decides what things mean),
  [0007](0007-authorization-has-no-side-channel.md) (policies decide who may read),
  [0009](0009-untrusted-input-names-things-and-the-server-resolves-them.md) (a value from the browser
  names things and proves nothing)

## Context

Hosts keep records that are not the live ones beside those that are: the rows of a simulation run, a
plan that is not agreed, a rehearsal. People want to look at them on the pages they know. Building a
second set of pages for them doubles the work, and the two drift.

Showing them on the same page has one bad failure: a page that says "plan" and shows a live row, or
a button pressed while looking at a plan that changes the live record. It is worse than a page that
does not open, because nothing on it looks wrong. It can come from one forgotten read, from a
reference that did not parse, or from a lookup that failed and fell back to a default.

`?as_of=` is close, and not the same. There the resource is told an instant, and the surface is
view-only. A world is the host's own idea of a set of rows, and people act in it.

## Decision

1. **A world is named in the address**: `?world=<ref>`, beside `?ctx[...]` and `?as_of=`. The library
   stores nothing and gives the reference no meaning.
2. **The host has one provider** (`AshA2ui.World.Provider`), not one per surface. Which rows are of a
   world is a fact about the host's data, and two answers to it would be a mistake.
3. **There are three answers, not two.** `AshA2ui.World.open/1` returns the live world (`nil`), an
   opened world, or a refused one. Unknown, malformed, raised and "wrong shape" are all refused. A
   refused world is carried as such to the surface, which then has no tables, contexts or components:
   there is nothing left that a later change to the library could read live rows with.
4. **Every read is built in one place** (`AshA2ui.World.for_read/4`, `load/3`, `get/3`), and every
   action's options in another (`action_opts/3`). Tests read the source and fail for a read or an
   action built beside them.
5. **An action is told, and cannot run untold.** `action_context/2` is merged into the `context` of
   every action. An empty map, another shape or an exception refuses the action. Where several
   actions make one save, the context of all of them is settled before the first runs.
6. **Host code that the library calls has to say that it knows worlds**
   (`AshA2ui.World.Source.worlds?/0`). A source written before there were worlds ignores an option it
   has never heard of, and would show live data. It is not asked. The same holds for a `via`
   function, which could write.
7. **The surface says which world it shows**, before anything else, with a way to the live one. The
   words are data, so a refresh that finds that the world can no longer be read says it there.
8. **`world :live` is declared, and says so.** A component or a layout column may show the live
   records in every world, for a baseline. In another world a line over it says what it is. It shows
   and does not act: an action there would change the live record from inside a plan. Where a detail
   shows the live record of a selection, it has a path of its own, `/detail_live/<context>`.
9. **A page's world does not follow its links.** A page opened from a reference link is live unless
   its own address says otherwise.
10. **A world is made by an action of the host, and named by the server.** `action :fork_world` on a
    surface offers its resource's generic action. It gets the reference the server holds for the page,
    so a message from the browser cannot name another, and it answers with the reference of the new
    world, which has to open before anyone is sent to it. A live surface that declares it says that it
    is live. There is no counterpart that makes a world live.

Without a provider the parameter is ignored, and the messages of every surface are what they were.

## Consequences

- A provider that forgets a resource must still answer for it. The documented form returns no rows
  for what it does not know; the library cannot check that a provider does.
- The library prepares the queries it builds. A calculation, an aggregate or a filter over a
  relationship inside one of them reads what the resource tells it to.
- The library tells an action where it runs. Whether the action then leaves the live records alone is
  the action's code.
- Hosts change each source and `via` module once before its part works in a world.
- The search of the shell, the references of a canvas and a LiveView without `worlds: true` read the
  live records. The last shows them under an address with `?world=` in it. The documentation says so.
- The provider is not told who asks when it opens a reference, so a label is visible to everyone who
  can open the page. Rows are not: policies apply as anywhere.

## Alternatives

- **A tenant per world.** It covers hosts whose worlds are tenants, and those can return `:tenant`
  from `read_options/2`. Most keep the rows beside the live ones.
- **Falling back to the live surface with a warning.** It is the failure described above, with a
  sentence over it.
- **View-only worlds, as for an instant.** A plan is made by acting on it.

## Reversal

Removing the provider from the configuration turns all of it off. `world :live` on a component has no
effect on a live surface.
