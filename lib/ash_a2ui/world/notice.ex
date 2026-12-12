defmodule AshA2ui.World.Notice do
  @moduledoc false
  # What a surface says about its world (see `AshA2ui.World`), and the state at
  # `/world` that says it. The encoder draws it, and a refresh writes it again,
  # so a world that can no longer be read says so on the page it is on.

  import AshA2ui.Gettext, only: [msg: 1]

  alias AshA2ui.{L10n, World}

  @doc """
  The state at `/world`: the `ref` and `label` of the world, `refused`, and the
  `text` the line at the top shows.
  """
  @spec state(World.t(), L10n.t()) :: map
  def state(world, l10n) do
    %{
      "ref" => ref(world),
      "label" => world.label || "",
      "refused" => World.refused?(world),
      "text" => text(world, l10n)
    }
  end

  # A reference that is no text has nothing to be opened again by.
  defp ref(%{ref: ref}) when is_binary(ref), do: if(String.valid?(ref), do: ref, else: "")
  defp ref(_world), do: ""

  defp text(%{refused: nil} = world, l10n) do
    L10n.t(l10n, msg("You are looking at %{world}, not at the live records."),
      world: plain(world.label)
    )
  end

  defp text(%{refused: refused} = world, l10n) do
    [refusal(world, l10n), L10n.t(l10n, msg("No records are shown.")) | reason(refused)]
    |> Enum.join(" ")
  end

  defp reason({:reason, reason}), do: [plain(reason)]
  defp reason(_not_the_providers), do: []

  @doc "The sentence a refused read or action answers with."
  @spec refusal(World.t(), L10n.t()) :: String.t()
  def refusal(%{refused: :unreadable}, l10n),
    do: L10n.t(l10n, msg("This world could not be read."))

  def refusal(%{refused: :unrunnable}, l10n),
    do: L10n.t(l10n, msg("This action cannot run in this world. It was not run."))

  def refusal(_world, l10n), do: L10n.t(l10n, msg("This world could not be opened."))

  @doc "What stands over a component that declares `world :live`, in another world."
  @spec baseline(L10n.t()) :: String.t()
  def baseline(l10n), do: L10n.t(l10n, msg("These are the live records."))

  # The provider's words in a Text, which reads Markdown: as they are written.
  defp plain(text) do
    text
    |> String.split()
    |> Enum.join(" ")
    |> String.replace(~r/[\\`*_\[\]<>#~|&!]/, "\\\\\\0")
  end
end
