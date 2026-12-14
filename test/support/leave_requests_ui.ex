defmodule AshA2ui.Test.LeaveRequestsUI do
  @moduledoc """
  Standalone UI fixture for a list with bulk actions, dates and a footer: the requests
  of the team of the `:team` context, as plain rows and as cards.
  """

  use AshA2ui.Standalone

  a2ui do
    for_resource AshA2ui.Test.LeaveRequest
    surface_id "leave_requests"

    context :team do
      resource AshA2ui.Test.BulkProject
      picker false
    end

    query :waiting do
      sortable [:title, :filed_at]
      default_sort title: :asc
      page_size 5
      max_page_size 5
    end

    component :table, :requests do
      label "Requests"
      fields [:title, :filed_at, :starts_on, :days, :state]
      query :waiting
      context_filter team_id: :team
      bulk_actions [:approve, :decline, :send_back]
      footer_note :name
      footer_link href: "/requests?all=1", label: "Every *request* [all teams]"
    end

    component :table, :cards do
      label "Requests as cards"
      fields [:filed_at, :title, :starts_on, :state]
      context_filter team_id: :team
      bulk_actions [:approve]

      row_layout do
        title :filed_at
        badge :state
        meta [:title, :starts_on]
      end
    end

    action :approve do
      label "Approve the request"
    end

    action :decline do
      label "Decline the request"
      tone :danger
      prompt_fields [:reason]
      prompt_title "Why are these declined?"
    end

    action :send_back do
      label "Send back for another date"
    end
  end
end
