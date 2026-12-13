defmodule AshA2ui.Test.MarkedResult do
  @moduledoc """
  Fixture: what a candidate did with a case. A reader who is no admin does not
  see a `withheld` record, the outcome of a `sealed` one, or any `owner`, and
  `owner_mark` is computed from that.
  """

  use Ash.Resource,
    domain: AshA2ui.Test.Domain,
    data_layer: Ash.DataLayer.Ets,
    authorizers: [Ash.Policy.Authorizer]

  ets do
    private? true
  end

  attributes do
    uuid_primary_key :id
    attribute :rank, :integer, public?: true, default: 0
    attribute :case_name, :string, public?: true
    attribute :candidate, :string, public?: true
    attribute :arm, :atom, public?: true, constraints: [one_of: [:baseline, :shadow]]
    attribute :owner, :string, public?: true
    attribute :outcome, :string, public?: true, constraints: [allow_empty?: true, trim?: false]
    attribute :outcome_mark, :string, public?: true
    attribute :outcome_evidence, :string, public?: true
    attribute :outcome_assurance, :integer, public?: true
    attribute :outcome_disagreement, :float, public?: true
    attribute :outcome_receipt, :string, public?: true
    attribute :withheld, :boolean, public?: true, default: false
    attribute :sealed, :boolean, public?: true, default: false
    attribute :secret, :string
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]
  end

  calculations do
    calculate :owner_mark, :string, expr(if(owner == "ana", do: "admitted", else: "observed")),
      public?: true
  end

  policies do
    policy action_type(:read) do
      authorize_if actor_attribute_equals(:role, :admin)
      authorize_if expr(withheld == false)
    end

    policy action_type([:create, :update, :destroy]) do
      authorize_if always()
    end
  end

  field_policies do
    field_policy :owner do
      authorize_if actor_attribute_equals(:role, :admin)
    end

    field_policy :outcome do
      authorize_if actor_attribute_equals(:role, :admin)
      authorize_if expr(sealed == false)
    end

    field_policy :* do
      authorize_if always()
    end
  end
end

defmodule AshA2ui.Test.MarkedMatrixUI do
  @moduledoc "Fixture surface: a matrix whose cells have everything that a cell can have."

  use AshA2ui.Standalone

  a2ui do
    for_resource AshA2ui.Test.MarkedResult
    surface_id "marked_matrix"

    query :results do
      page_size 20
      default_sort rank: :asc
      search_fields [:case_name]
    end

    context :receipt do
      resource AshA2ui.Receipt.Address
      picker false
    end

    component :table, :results do
      label "Results"
      fields [:case_name, :candidate, :outcome]
      display :matrix
      row_field :case_name
      column_field :candidate
      cell_field :outcome
      cell_mark {:calc, :outcome_mark}
      cell_assurance {:calc, :outcome_assurance}
      cell_disagreement {:calc, :outcome_disagreement}
      cell_receipt {:calc, :outcome_receipt}
      query :results
    end

    component :receipt, :why do
      context :receipt
      source AshA2ui.Test.ValueReceiptSource
    end
  end
end

defmodule AshA2ui.Test.EvidencedMatrixUI do
  @moduledoc """
  Fixture surface: the evidence for each cell, under the arms of a trial, which
  are all there whether or not they have a record.
  """

  use AshA2ui.Standalone

  a2ui do
    for_resource AshA2ui.Test.MarkedResult
    surface_id "evidenced_matrix"

    component :table do
      fields [:case_name, :arm, :outcome]
      display :matrix
      row_field :case_name
      column_field :arm
      cell_field :outcome
      cell_evidence {:calc, :outcome_evidence}
    end
  end
end

defmodule AshA2ui.Test.OwnedMatrixUI do
  @moduledoc """
  Fixture surface: rows that only an admin sees the names of, and marks that
  are computed from those.
  """

  use AshA2ui.Standalone

  a2ui do
    for_resource AshA2ui.Test.MarkedResult
    surface_id "owned_matrix"

    component :table, :by_owner do
      fields [:owner, :candidate, :outcome]
      display :matrix
      row_field :owner
      column_field :candidate
      cell_field :outcome
      cell_mark {:calc, :outcome_mark}
    end

    component :table, :by_case do
      fields [:case_name, :candidate, :outcome]
      display :matrix
      row_field :case_name
      column_field :candidate
      cell_field :outcome
      cell_mark {:calc, :owner_mark}
    end
  end
end
