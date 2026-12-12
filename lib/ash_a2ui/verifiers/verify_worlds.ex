defmodule AshA2ui.Verifiers.VerifyWorlds do
  @moduledoc """
  Verifies at compile time that a component that declares `world :live`, or
  stands in a layout column that does (see `AshA2ui.World`), shows and does not
  act: it is no `:form`, takes no actions, editable fields or `lead`, and shows
  no field with a `field_action`.

  What it verifies is also stripped from such a component when the surface is
  resolved, so one that gets this far all the same cannot act either.
  """

  use Spark.Dsl.Verifier

  alias AshA2ui.{Component, Field, Layout}
  alias Spark.Dsl.Verifier
  alias Spark.Error.DslError

  @acting ~w(create_action update_action row_actions bulk_actions primary_action editable
             context_record review_summary lead)a

  @impl true
  def verify(dsl_state) do
    entities = Verifier.get_entities(dsl_state, [:a2ui])
    layout = Enum.find(entities, &is_struct(&1, Layout))

    acting =
      for %Field{name: name, field_action: action} when not is_nil(action) <- entities, do: name

    entities
    |> Enum.filter(&is_struct(&1, Component))
    |> Layout.put_worlds(layout)
    |> Enum.filter(&(&1.world == :live))
    |> Enum.find_value(:ok, fn component ->
      if problem = problem(component, acting) do
        {:error,
         DslError.exception(
           module: Verifier.get_persisted(dsl_state, :module),
           path: [:a2ui, :component, Component.key(component), :world],
           message:
             "a component with `world :live` shows the live records and does not act on them: " <>
               problem
         )}
      end
    end)
  end

  defp problem(%{name: :form}, _acting), do: "it cannot be a :form"

  defp problem(component, acting) do
    option = Component.set_option(component, @acting)
    field = Enum.find(component.fields || [], &(&1 in acting))

    cond do
      option -> "it takes no `#{option}`"
      field -> "it cannot show #{inspect(field)}, which declares a `field_action`"
      true -> nil
    end
  end
end
