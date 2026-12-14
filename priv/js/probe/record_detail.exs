# A list with detail cards, without a chosen record and with one, for Storybook (synthetic data only):
#
#     MIX_ENV=test mix run priv/js/probe/record_detail.exs

alias AshA2ui.Info
alias AshA2ui.Test.{LeaveRequest, LeaveRequestPageUI}

request =
  Ash.create!(LeaveRequest, %{title: "Moving house", filed_at: ~U[2026-03-05 11:00:00Z], days: 1},
    authorize?: false
  )

for {name, chosen} <- [{"none", %{}}, {"chosen", %{"request" => request.id}}] do
  opts = [authorize?: false, catalog: :admin_v1]
  state = Info.context_state_for(LeaveRequestPageUI, chosen, opts)
  messages = Info.build_surface(LeaveRequestPageUI, opts ++ [context_state: state])
  # The same id each time, so that a new recording differs only where the payload does.
  id = "00000000-0000-4000-8000-000000000000"
  json = String.replace(Jason.encode!(%{messages: messages}), request.id, id)
  File.write!("priv/js/probe/fixtures/detail_#{name}_admin_payload.json", json)
end
