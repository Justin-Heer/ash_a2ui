defmodule AshA2ui.World do
  @moduledoc """
  Worlds: the same surface over records that are not the live ones, such as a
  simulation's, a plan's or a rehearsal's.

  A world is part of the address, as an instant (`AshA2ui.AsOf`) and a
  selection are: `?world=<ref>`. What a reference means is the host's business
  (`AshA2ui.World.Provider`). The library's is that every read of the page is
  of that world, that every action taken on it says so, and that a person can
  always tell.

      config :ash_a2ui, :world_provider, MyApp.Worlds

      use AshA2ui.LiveRenderer, ui: MyAppWeb.OrdersUI, worlds: true

  Outside a LiveView the opened world is passed as `as_of:` is:

      world = AshA2ui.World.open("sim:" <> run_id)
      AshA2ui.Info.build_surface(MyAppWeb.OrdersUI, actor: user, world: world)

  ## Live, refused, or of that world

  `open/1` answers with one of three things:

    * `nil`: the live world. No reference, no provider, or one the provider
      calls live. Nothing about the surface is different then: the messages are
      the ones it had before there were worlds.
    * an opened world. Every read goes through the provider.
    * a refused one: the reference is unknown or malformed, or the provider
      failed. The surface says so and has no records. It is never the live
      surface under that reference's address.

  ## What a surface in a world shows

  A line at the top says which world it is and that it is not live, with a
  button to the live one. `/world` of the data model has the `ref` and the
  `label`.

  A component, or a column of a `layout`, may declare `world :live`: it reads the
  live records whatever the world, for a baseline beside a plan. It says that it
  does, over the component. It shows and does not act: it takes no actions, no
  form and no editable fields.

  ## Making a world

  A surface that declares `action :fork_world` has a button that makes a new world
  from the one it shows. The resource's generic action of that name does it:

      action :fork_world, :string do
        argument :from, :string   # the reference shown, nil for the live world
        run MyApp.Planning.Fork   # {:ok, "plan:" <> id}
      end

      # on the surface
      action :fork_world do
        label "Plan from here"
      end

  It answers with the reference of the new world, which `AshA2ui.LiveRenderer`
  with `worlds: true` puts in the address. `from` is the reference the server
  holds: the client names none. It runs as the actor, under the resource's
  policies, and in a world that is not live it carries the world's context as
  every action does. A live surface that declares it says that it is live, so the
  button has something to stand beside; every other live surface is unchanged.
  With `allow_nil? false` on `from` the live one offers none. Nothing here makes
  a world's records live: that is an action of the host on the live records.

  ## Reads

  Every read goes through the provider: the rows of tables, boards, calendars
  and dynamic sections, their counts, facets and filter values, the record of a
  context and its options, relationship options, loaded relationships, the
  record an action is taken on, the rows of an export and of a refresh, and the
  values of reports and charts. Sources written by the host are given the world
  (`AshA2ui.World.Source`).

  These are not part of a surface and read the live records: the search of the
  shell (`AshA2ui.Shell.Search`), the references of a canvas document
  (`AshA2ui.Canvas.ObjectResolver`), and a surface another page opens, whose
  address has no `?world=`.
  """

  alias Ash.Error.Query.NotFound
  alias Ash.Resource.Info, as: ResourceInfo
  alias AshA2ui.World.Refused

  require Logger

  @enforce_keys [:ref]
  defstruct [:ref, :provider, :value, :label, :refused]

  @typedoc """
  A world that is not live. `value` is the provider's own term and `label` what
  it calls it. `refused` says why it is not read: the provider's reason, or
  `:malformed` (the reference is not a text), `:failed` (the provider could not
  open it), `:unreadable` (it could not say how to read it) or `:unrunnable` (it
  could not say what an action must carry). `nil` is the live world.
  """
  @type t :: %__MODULE__{
          ref: term,
          provider: module | nil,
          value: term,
          label: String.t() | nil,
          refused: nil | {:reason, String.t()} | :malformed | :failed | :unreadable | :unrunnable
        }

  # --- opening ---------------------------------------------------------------

  @doc """
  The world a `?world=` value names: `nil` for the live one, else an opened or
  a refused world (see the moduledoc). Without a provider it is always `nil`.
  """
  @spec open(term) :: t | nil
  def open(nil), do: nil

  def open(ref) do
    case provider() do
      nil -> nil
      provider -> open(provider, ref)
    end
  end

  @doc false
  def provider, do: Application.get_env(:ash_a2ui, :world_provider)

  defp open(provider, ref) when is_binary(ref) do
    world = %__MODULE__{ref: ref, provider: provider}

    with true <- String.valid?(ref) || :malformed,
         {:ok, value} <- parsed(ask(world, :parse, fn -> provider.parse(ref) end)),
         {:ok, live?} when is_boolean(live?) <-
           ask(world, :live?, fn -> provider.live?(value) end),
         {:ok, label} when is_binary(label) and label != "" <-
           ask(world, :label, fn -> provider.label(value) end) do
      if live?, do: nil, else: %{world | value: value, label: label}
    else
      :malformed -> %{world | refused: :malformed}
      {:reason, reason} -> %{world | refused: {:reason, reason}}
      _failed -> %{world | refused: :failed}
    end
  end

  defp open(provider, ref),
    do: %__MODULE__{ref: ref, provider: provider, refused: :malformed}

  defp parsed({:ok, {:ok, value}}), do: {:ok, value}

  defp parsed({:ok, {:error, reason}}) when is_binary(reason) and reason != "",
    do: {:reason, reason}

  defp parsed(_failed), do: :failed

  @doc "`open/1` for a params map: the world under `\"world\"`."
  @spec from_params(map | term) :: t | nil
  def from_params(%{"world" => ref}), do: open(ref)
  def from_params(_params), do: nil

  @doc """
  A path with its `world` query parameter set to a reference, or removed for
  `nil`. Every other parameter is kept.

      iex> AshA2ui.World.put_param("/app/orders?ctx[order]=1", "sim:7")
      "/app/orders?ctx%5Border%5D=1&world=sim%3A7"

      iex> AshA2ui.World.put_param("/app/orders?world=sim%3A7&q[f][]=a&q[f][]=b", nil)
      "/app/orders?q%5Bf%5D%5B%5D=a&q%5Bf%5D%5B%5D=b"
  """
  @spec put_param(String.t(), String.t() | nil) :: String.t()
  def put_param(path, ref) when is_binary(path) do
    %URI{path: base, query: query} = URI.parse(path)

    # In order, and every value of a repeated one.
    kept =
      (query || "")
      |> URI.query_decoder()
      |> Enum.reject(fn {key, _value} -> key == "world" or String.starts_with?(key, "world[") end)

    case URI.encode_query(if(ref, do: kept ++ [{"world", ref}], else: kept)) do
      "" -> base || "/"
      encoded -> (base || "/") <> "?" <> encoded
    end
  end

  # --- the `world:` option -----------------------------------------------------

  @doc false
  # The world of a set of options: `nil` when they name none. Anything but
  # what open/1 answers is the caller's mistake: a bare reference would
  # otherwise be read as no world at all.
  @spec of(keyword) :: t | nil
  def of(opts) do
    case Keyword.get(opts, :world) do
      nil ->
        nil

      %__MODULE__{} = world ->
        world

      other ->
        raise ArgumentError,
              ":world takes what AshA2ui.World.open/1 returns, got: #{inspect(other)}"
    end
  end

  @doc false
  # The option as it is carried beside `as_of:`, for the functions below.
  @spec read_opt(keyword) :: keyword
  def read_opt(opts) do
    case of(opts) do
      nil -> []
      world -> [world: world]
    end
  end

  @doc false
  @spec refused?(t | keyword | nil) :: boolean
  def refused?(nil), do: false
  def refused?(%__MODULE__{refused: refused}), do: refused != nil
  def refused?(opts) when is_list(opts), do: opts |> of() |> refused?()

  @doc false
  # The options of one component's reads: one that declares `world :live`
  # reads no world. Takes a component, or a map that has one (a table, a
  # detail).
  @spec for_component(keyword, term) :: keyword
  def for_component(opts, %{component: component}), do: for_component(opts, component)

  def for_component(opts, %AshA2ui.Component{world: :live}), do: Keyword.delete(opts, :world)
  def for_component(opts, _component), do: opts

  # --- reads -----------------------------------------------------------------

  @doc false
  # `Ash.Query.for_read/4` in the world of `opts`: the one way a surface's
  # reads are built. Without a world it is that function.
  @spec for_read(module, atom, map, keyword) :: Ash.Query.t()
  def for_read(resource, action, args, opts) do
    world = of(opts)
    opts = Keyword.delete(opts, :world)

    if world do
      resource
      |> Ash.Query.new()
      |> prepare(world)
      |> Ash.Query.for_read(action, args, merge(opts, read_options(world, opts)))
    else
      Ash.Query.for_read(resource, action, args, opts)
    end
  end

  @doc false
  # `Ash.get/3` in the world of `opts`, which have the read `:action` and the
  # `:load`: a record the world does not have is not found, as one the actor
  # may not read is.
  @spec get(module, term, keyword) :: {:ok, Ash.Resource.record()} | {:error, term}
  def get(resource, id, opts) do
    if of(opts) do
      {action, opts} = Keyword.pop(opts, :action)
      {loads, opts} = Keyword.pop(opts, :load, [])

      with {:ok, key} <- Ash.Filter.get_filter(resource, id),
           {:ok, %{} = record} <-
             resource
             |> for_read(action, %{}, opts)
             |> Ash.Query.do_filter(key)
             |> load(loads, opts)
             |> Ash.read_one() do
        {:ok, record}
      else
        {:ok, nil} ->
          {:error, NotFound.exception(primary_key: id, resource: resource)}

        {:error, error} ->
          {:error, error}
      end
    else
      Ash.get(resource, id, Keyword.delete(opts, :world))
    end
  end

  @doc false
  # `Ash.Query.load/2` in the world of `opts`: a loaded relationship is read
  # through the provider as the rows are.
  @spec load(Ash.Query.t(), term, keyword) :: Ash.Query.t()
  def load(query, loads, opts) do
    case of(opts) do
      nil ->
        Ash.Query.load(query, loads)

      world ->
        context = world |> read_options(Keyword.delete(opts, :world)) |> Keyword.get(:context)
        Ash.Query.load(query, world_loads(query.resource, loads, world, context || %{}))
    end
  end

  # The statements of one relationship are read together, once.
  defp world_loads(resource, loads, world, context) do
    {related, own} =
      loads
      |> List.wrap()
      |> Enum.split_with(&(relationship(resource, &1) != nil))

    nested =
      related
      |> Enum.group_by(&load_name/1, &load_nested/1)
      |> Enum.map(fn {name, nested} ->
        destination = ResourceInfo.related(resource, name)

        {name,
         destination
         |> Ash.Query.new()
         |> prepare(world)
         |> Ash.Query.set_context(context)
         |> Ash.Query.load(world_loads(destination, Enum.concat(nested), world, context))}
      end)

    own ++ nested
  end

  defp relationship(resource, load) do
    case load_name(load) do
      name when is_atom(name) -> ResourceInfo.relationship(resource, name)
      _a_calculation_or_aggregate -> nil
    end
  end

  defp load_name({name, _nested}), do: name
  defp load_name(load), do: load

  defp load_nested({_name, nested}), do: List.wrap(nested)
  defp load_nested(_name), do: []

  defp prepare(%{resource: resource} = query, world) do
    open!(world)

    case ask(world, :prepare_query, fn -> world.provider.prepare_query(query, world.value) end) do
      {:ok, %Ash.Query{resource: ^resource} = prepared} -> prepared
      {:ok, _} -> refuse!(world, :prepare_query, "did not return a query of #{inspect(resource)}")
      :failed -> refuse!(world)
    end
  end

  @reader_options [:actor, :authorize?, :domain, :scope]

  defp read_options(world, opts) do
    open!(world)

    case ask(world, :read_options, fn -> world.provider.read_options(world.value, opts) end) do
      {:ok, options} ->
        cond do
          not Keyword.keyword?(options) ->
            refuse!(world, :read_options, "did not return a keyword list")

          Keyword.take(options, @reader_options) != [] ->
            refuse!(world, :read_options, "returned one of #{inspect(@reader_options)}")

          true ->
            options
        end

      :failed ->
        refuse!(world)
    end
  end

  defp merge(opts, world_opts) do
    Keyword.merge(opts, world_opts, fn
      :context, %{} = own, %{} = world -> deep_merge(own, world)
      _option, _own, world -> world
    end)
  end

  # --- sources of the host ------------------------------------------------------

  @doc false
  # What a source of the host (a module, or a module, function and arguments)
  # is told of the world: the provider's own term as `:world`, when it has said
  # that it reads it; nothing in the live world; else why it is not asked.
  @spec source_opt(keyword, module | {module, atom, list}) ::
          {:ok, keyword} | {:error, String.t()}
  def source_opt(opts, {source, _function, _arguments}), do: source_opt(opts, source)

  def source_opt(opts, source) do
    case of(opts) do
      nil ->
        {:ok, []}

      world ->
        open!(world)

        if knows_worlds?(source),
          do: {:ok, [world: world.value]},
          else: {:error, "it does not say that it knows worlds (AshA2ui.World.Source)"}
    end
  end

  defp knows_worlds?(source) do
    Code.ensure_loaded?(source) and function_exported?(source, :worlds?, 0) and
      source.worlds?() == true
  end

  # --- actions --------------------------------------------------------------------

  @doc false
  # The options of an action on `resource`: in a world, with the provider's
  # `action_context/2` in their `context`. The one way a surface's actions get
  # their options.
  @spec action_opts(keyword, module, atom) :: keyword
  def action_opts(opts, resource, action) do
    world = of(opts)
    opts = Keyword.delete(opts, :world)

    if world do
      context = action_context(world, [resource: resource, action: action] ++ opts)
      Keyword.update(opts, :context, context, &deep_merge(&1 || %{}, context))
    else
      opts
    end
  end

  defp action_context(world, opts) do
    open!(world)

    case ask(world, :action_context, fn -> world.provider.action_context(world.value, opts) end) do
      {:ok, %{} = context} when map_size(context) > 0 and not is_struct(context) ->
        context

      {:ok, _} ->
        unrunnable!(
          world,
          "#{inspect(world.provider)}.action_context returned no map with a key in it"
        )

      :failed ->
        raise Refused, world: %{world | refused: :unrunnable}
    end
  end

  @doc false
  # What a host function that runs an action in place of the library (the `via`
  # of an `action` entity) is told: the world and what the action must carry.
  # One that does not say that it knows worlds is not called in one.
  @spec delegate_context(keyword, module, module, atom) :: map
  def delegate_context(opts, delegate, resource, action) do
    case source_opt(opts, delegate) do
      {:ok, []} ->
        %{}

      {:ok, [world: value]} ->
        own = Keyword.delete(opts, :world)

        %{
          world: value,
          action_context: action_context(of(opts), [resource: resource, action: action] ++ own)
        }

      {:error, reason} ->
        unrunnable!(of(opts), "#{inspect(action)} runs #{inspect(delegate)}, and #{reason}")
    end
  end

  @spec unrunnable!(t, String.t()) :: no_return
  defp unrunnable!(world, problem) do
    Logger.error("world #{inspect(world.ref)}: #{problem}; the action was refused")
    raise Refused, world: %{world | refused: :unrunnable}
  end

  # --- refusing --------------------------------------------------------------------

  defp open!(%{refused: nil}), do: :ok
  defp open!(world), do: raise(Refused, world: world)

  @spec refuse!(t) :: no_return
  defp refuse!(world), do: raise(Refused, world: %{world | refused: :unreadable})

  @spec refuse!(t, atom, String.t()) :: no_return
  defp refuse!(world, function, problem) do
    log(world, function, problem)
    refuse!(world)
  end

  # The provider is the host's code: whatever it raises refuses the world. The
  # exception is logged by its name and message, never shown.
  defp ask(world, function, fun) do
    {:ok, fun.()}
  rescue
    error ->
      log(world, function, "raised #{inspect(error.__struct__)}: #{Exception.message(error)}")
      :failed
  catch
    kind, _reason ->
      log(world, function, "ended with #{inspect(kind)}")
      :failed
  end

  defp log(world, function, problem) do
    Logger.error(
      "world #{inspect(world.ref)}: #{inspect(world.provider)}.#{function} #{problem}; refused"
    )
  end

  defp deep_merge(left, right) do
    Map.merge(left, right, fn
      _key, %{} = left, %{} = right when not is_struct(left) and not is_struct(right) ->
        deep_merge(left, right)

      _key, _left, right ->
        right
    end)
  end
end
