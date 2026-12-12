defmodule AshA2ui.World.Provider do
  @moduledoc """
  The host's side of worlds (see `AshA2ui.World`): what a `?world=` reference
  names, how its records are read, and what an action taken in it carries.

  A host has one provider:

      config :ash_a2ui, :world_provider, MyApp.Worlds

      defmodule MyApp.Worlds do
        @behaviour AshA2ui.World.Provider

        require Ash.Query

        @worlds [MyApp.Planning.Order, MyApp.Planning.Stock]

        @impl true
        def parse("live"), do: {:ok, :live}

        def parse("sim:" <> id) do
          case Ecto.UUID.cast(id) do
            {:ok, id} -> {:ok, {:sim, id}}
            :error -> {:error, "That is not the id of a simulation run."}
          end
        end

        def parse(_ref), do: {:error, "No such world."}

        @impl true
        def label(:live), do: "Live"
        def label({:sim, id}), do: "Simulation \#{String.slice(id, 0, 8)}"

        @impl true
        def live?(world), do: world == :live

        # Every read of every resource comes through here. A resource that has
        # no rows of this world has no rows here: never its live ones.
        @impl true
        def prepare_query(%{resource: resource} = query, {:sim, id}) when resource in @worlds,
          do: Ash.Query.filter(query, simulation_run_id == ^id)

        def prepare_query(query, _world), do: Ash.Query.filter(query, false)

        @impl true
        def read_options(_world, _opts), do: []

        @impl true
        def action_context({:sim, id}, _opts),
          do: %{shared: %{execution_context: :scenario, simulation_run_id: id}}
      end

  ## What the library does with it

    * **`parse/1`, `label/1` and `live?/1`** open the world, once per page.
      They are called before anything is read and are not told who asks, so
      they should be cheap, and a label should say nothing that only some
      people may know. Who may see a world's records is the resources'
      policies' business: they apply in a world as anywhere.
    * **`prepare_query/2`** is given a fresh `Ash.Query` of each resource that
      is read, before the read action is applied to it, and returns it
      narrowed to the world's rows. Loaded relationships are read through it
      too.
    * **`read_options/2`** returns options for `Ash.Query.for_read/4` (a
      `:tenant`, a `:context`, an `:as_of`), merged over the surface's. It
      cannot return `:actor`, `:authorize?` or `:domain`: a world does not
      change who is reading.
    * **`action_context/2`** returns what is merged into the `context` of
      every action run in the world: a create, an update, a destroy, a
      generic action and so also a report's or a chart's. `opts` holds the
      surface's `:actor` and `:tenant`, the `:resource` and the `:action`. An
      action that is not made for other worlds is refused by raising here.

  A live world (`live?/1` is `true`) is read as if no world were named: none of
  the last three is called.

  ## When it fails

  Nothing is shown in place of a world that cannot be read:

    * a `parse/1` that answers `{:error, reason}`, or a `parse/1`, `label/1` or
      `live?/1` that raises or answers something else, refuses the world. The
      page says so, with the reason when there is one, and reads nothing.
    * a `prepare_query/2` or `read_options/2` that raises, or answers something
      that is not a query of the same resource or a keyword list, refuses the
      read, and with it the page.
    * an `action_context/2` that raises, or answers something that is not a map
      with at least one key, refuses the action. Nothing is run.

  What was raised is logged. People are only ever shown `parse/1`'s reason.

  ## What stays with the host

  The library prepares the queries it builds. Inside one query, a calculation,
  an aggregate and a filter over a relationship read what the resource tells
  them to: give the resource what it needs through `read_options/2` (a
  `context: %{shared: ...}` reaches them). An action writes what its own code
  writes: `action_context/2` tells it where it runs, and it must look.
  """

  @typedoc "Whatever the provider uses for a world. The library only hands it back."
  @type world :: term

  @doc "The world a `?world=` value names, or why it names none, in words for a person."
  @callback parse(ref :: String.t()) :: {:ok, world} | {:error, String.t()}

  @doc "What the world is called on the page."
  @callback label(world) :: String.t()

  @doc "Whether this is the live world."
  @callback live?(world) :: boolean

  @doc "The query, narrowed to the rows of this world."
  @callback prepare_query(query :: Ash.Query.t(), world) :: Ash.Query.t()

  @doc "Options for a read in this world, merged over the surface's own."
  @callback read_options(world, opts :: keyword) :: keyword

  @doc "What every action run in this world carries in its `context`."
  @callback action_context(world, opts :: keyword) :: map
end
