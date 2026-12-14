# Records the launcher in each state of a lookup, for Storybook (synthetic data only):
#
#     MIX_ENV=test mix run priv/js/probe/record_shell.exs

File.write!(
  "priv/js/probe/fixtures/shell.json",
  AshA2ui.Test.ShellStates.html()
  |> Map.to_list()
  |> Enum.sort()
  |> Jason.OrderedObject.new()
  |> Jason.encode!(pretty: true)
)
