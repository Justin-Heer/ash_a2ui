# Records a surface whose names are no identifiers, for Storybook (synthetic data
# only):
#
#     MIX_ENV=test mix run priv/js/probe/record_predicate_names.exs

alias AshA2ui.Info
alias AshA2ui.Test.{CheckRun, CheckRunUI}

Application.delete_env(:ash_a2ui, :catalog)

run =
  Ash.create!(
    CheckRun,
    %{
      name: "Nightly",
      complete: "Every lane",
      complete?: true,
      complete_x3F_: "Third",
      stage?: :done,
      risk?: :high
    },
    authorize?: false
  )

for {name, catalog} <- [{"admin", :admin_v1}, {"basic", :basic}] do
  opts = [authorize?: false, catalog: catalog]
  state = Info.context_state_for(CheckRunUI, %{"run?" => run.id}, opts)
  messages = Info.build_surface(CheckRunUI, opts ++ [context_state: state])

  File.write!(
    "priv/js/probe/fixtures/predicate_names_#{name}_payload.json",
    Jason.encode!(%{messages: messages})
  )
end
