# What the recorders (record_*.exs) share, so that a recording differs from the last one only where the payload does:
#
#     Code.require_file("recording.exs", __DIR__)
#
# To record everything, each in a run of its own (their resources live in ETS, and some set the application's
# environment):
#
#     for file in priv/js/probe/record_*.exs; do MIX_ENV=test mix run "$file"; done

defmodule AshA2ui.Probe.Recording do
  @moduledoc false

  @fixtures Path.join(__DIR__, "fixtures")

  # An id of its own for each record, in the order they are made. ETS returns records in the order of their ids, so a
  # list that has no sort is recorded in that order too.
  def next_id do
    number = Process.get(__MODULE__, 0)
    Process.put(__MODULE__, number + 1)
    "00000000-0000-4000-8000-" <> String.pad_leading("#{number}", 12, "0")
  end

  def create!(resource, attrs) do
    resource
    |> Ash.Changeset.for_create(:create, attrs, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:id, next_id())
    |> Ash.create!()
  end

  # The keys of every object in order: that of a map of atoms follows from the order in which the atoms were loaded.
  def write!(name, fixture) do
    json = fixture |> Jason.encode!() |> Jason.decode!() |> sorted() |> Jason.encode!()
    File.write!(Path.join(@fixtures, "#{name}.json"), json)
  end

  defp sorted(%{} = map) do
    Jason.OrderedObject.new(for {key, value} <- Enum.sort(map), do: {key, sorted(value)})
  end

  defp sorted(list) when is_list(list), do: Enum.map(list, &sorted/1)
  defp sorted(value), do: value
end
