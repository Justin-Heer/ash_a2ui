defmodule AshA2ui.Gauge do
  @moduledoc """
  How far a value was tested, and how far its sources disagree (admin catalog
  3.64, ADR 0033).

      field :income do
        mark {:calc, :income_mark}
        assurance {:calc, :income_assurance}
        disagreement {:calc, :income_disagreement}
      end

  Each reads a public attribute, calculation or aggregate of the same record:

    * `assurance` is a whole number from 0 to 5, the steps that the value has
      passed. What the steps are is the host's. It is drawn as five ticks, as
      many of them filled.
    * `disagreement` is a number from 0.0 (the sources say the same) to 1.0
      (they are as far apart as they can be), an entropy or a share. It is drawn
      as a bar split in the middle, whose two arms grow with it.

  `assurance_steps` names the five steps, and the last one passed is then said in place
  of the word "Assurance", since that is what the number means:

      field :rule do
        assurance {:calc, :rule_assurance}
        assurance_steps ["Read", "Parsed", "Property", "Proved", "Signed"]
      end

  "3 of 5: Property". A value that passed none of them is "Assurance: 0 of 5" as before.

  Neither is a mark (`AshA2ui.Mark`) and neither decides one. A value that
  passed every step is not a fact until somebody admits it.

  ## What is not known

  A field that declares one always says something. A number that is `nil`, out of
  its range or of another kind, that the reader may not see or that was computed
  from a field they may not see, and the number of a value they may not see, is
  **not known**. That is drawn hatched, with those words. It is never 0, which is
  an answer.
  """

  import AshA2ui.Gettext, only: [msg: 1]

  alias AshA2ui.L10n
  alias AshA2ui.Label

  @steps 5

  @type kind :: :assurance | :disagreement

  @doc "The steps of `assurance`."
  @spec steps() :: pos_integer
  def steps, do: @steps

  @doc "The number that a record's value gives, or `nil` when that is not known."
  @spec normalize(kind, term) :: number | nil
  def normalize(:assurance, value) when is_integer(value) and value in 0..@steps, do: value

  def normalize(:disagreement, value) when is_number(value) and value >= 0 and value <= 1,
    do: value

  def normalize(_kind, _value), do: nil

  @doc "A number, or that it is not known, in the reader's words."
  @spec label(kind, number | nil, L10n.t(), [String.t()]) :: String.t()
  def label(kind, value, l10n \\ nil, names \\ [])
  def label(:assurance, nil, l10n, _names), do: L10n.t(l10n, msg("Assurance: not known"))

  def label(:assurance, value, l10n, [_ | _] = names) when value > 0 do
    L10n.t(l10n, msg("%{passed} of %{steps}: %{name}"),
      passed: value,
      steps: @steps,
      name: Label.translate(l10n, Enum.at(names, value - 1))
    )
  end

  def label(:assurance, value, l10n, _names),
    do: L10n.t(l10n, msg("Assurance: %{passed} of %{steps}"), passed: value, steps: @steps)

  def label(:disagreement, nil, l10n, _names), do: L10n.t(l10n, msg("Disagreement: not known"))

  def label(:disagreement, value, l10n, _names),
    do: L10n.t(l10n, msg("Disagreement: %{percent}%"), percent: percent(value))

  # "0%" is only said of none, and "100%" only of all.
  defp percent(value) when value == 0, do: 0
  defp percent(value) when value == 1, do: 100
  defp percent(value), do: value |> Kernel.*(100) |> round() |> max(1) |> min(99)

  @doc false
  @spec wire(kind, number | nil, L10n.t(), [String.t()]) ::
          %{String.t() => number | String.t() | nil}
  def wire(kind, value, l10n, names \\ []),
    do: %{"value" => value, "label" => label(kind, value, l10n, names)}

  @doc false
  # Why these cannot be the names of the steps of an assurance, or `nil`.
  @spec names_problem([String.t()]) :: String.t() | nil
  def names_problem(names) do
    said = Enum.map(names, &String.trim/1)

    if length(said) != @steps or "" in said or Enum.uniq(said) != said do
      "`assurance_steps` are the names of its #{@steps} steps, one for each, got: " <>
        inspect(names)
    end
  end
end
