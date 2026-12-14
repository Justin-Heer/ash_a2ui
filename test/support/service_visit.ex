defmodule AshA2ui.Test.ServiceVisit do
  @moduledoc """
  Fixture resource for an act that asks for input first (admin catalog 3.86): a
  visit that a manager dismisses while it is planned, with a reason (`:dismiss`'s
  argument) and a note for the next visit (an attribute it accepts).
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

    attribute :name, :string, public?: true, allow_nil?: false

    attribute :state, :atom,
      public?: true,
      default: :planned,
      constraints: [one_of: [:planned, :dismissed]]

    attribute :notes, :string, public?: true
    attribute :dismiss_reason, :string, public?: true
    attribute :dossier_id, :uuid, public?: true
  end

  actions do
    defaults [:read, :destroy, create: :*, update: :*]

    update :dismiss do
      accept [:notes]
      argument :reason, :string, allow_nil?: false, constraints: [min_length: 3]

      change set_attribute(:state, :dismissed)
      change set_attribute(:dismiss_reason, arg(:reason))
    end

    update :close do
      accept [:notes]
    end
  end

  policies do
    policy action(:dismiss) do
      authorize_if actor_attribute_equals(:role, :manager)
    end

    policy action_type([:read, :create, :update, :destroy]) do
      authorize_if always()
    end
  end

  calculations do
    calculate :planned?, :boolean, expr(state == :planned) do
      public? true
    end
  end
end
